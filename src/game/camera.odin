package game

import "../../libs/ecs"
import "core:math"
import "core:math/linalg"
import sdl "vendor:sdl3"

// >---------------------------------------------------------------- Camera Part

CAMERA_DEFAULT_MOVE_SPEED :: 3.0
CAMERA_DEFAULT_FAST_MULT :: 4.0
CAMERA_DEFAULT_SENSITIVITY :: 0.003
CAMERA_DEFAULT_FOCAL_LENGTH :: 1.0
CAMERA_MAX_PITCH :: 1.55

Camera :: struct {
	yaw:          f32,
	pitch:        f32 `min:"-1.55" max:"1.55"`,
	focal_length: f32 `min:"0.1" max:"5"`,
	move_speed:   f32 `min:"0"`,
	fast_mult:    f32 `min:"1"`,
	sensitivity:  f32 `min:"0" max:"0.02"`,
	looking:      bool,
}

Camera_Gpu :: struct {
	pos:          Vec3,
	focal_length: f32,
	forward:      Vec3,
	_pad0:        f32,
	right:        Vec3,
	_pad1:        f32,
	up:           Vec3,
	_pad2:        f32,
}

#assert(size_of(Camera_Gpu) == 64)

CAMERA_DEFAULT :: Camera {
	focal_length = CAMERA_DEFAULT_FOCAL_LENGTH,
	move_speed   = CAMERA_DEFAULT_MOVE_SPEED,
	fast_mult    = CAMERA_DEFAULT_FAST_MULT,
	sensitivity  = CAMERA_DEFAULT_SENSITIVITY,
}

camera_spawn :: proc(stuff: Stuff, pos, target: Vec3) -> Thing {
	camera := CAMERA_DEFAULT
	camera_look_at(&camera, pos, target)

	thing := ecs.spawn(stuff)
	ecs.set_now(stuff, thing, .Transform, Transform{pos = pos, rot = QUAT_IDENTITY})
	ecs.set_now(stuff, thing, .Camera, camera)
	return thing
}

camera_forward :: proc(camera: Camera) -> Vec3 {
	cp := math.cos(camera.pitch)
	return {math.sin(camera.yaw) * cp, math.sin(camera.pitch), -math.cos(camera.yaw) * cp}
}

camera_right :: proc(camera: Camera) -> Vec3 {
	return {math.cos(camera.yaw), 0, math.sin(camera.yaw)}
}

camera_up :: proc(camera: Camera) -> Vec3 {
	return linalg.cross(camera_right(camera), camera_forward(camera))
}

camera_look_at :: proc(camera: ^Camera, pos, target: Vec3) {
	if pos == target do return

	dir := linalg.normalize(target - pos)
	camera.yaw = math.atan2(dir.x, -dir.z)
	camera.pitch = clamp(math.asin(dir.y), -CAMERA_MAX_PITCH, CAMERA_MAX_PITCH)
}

camera_screen_ray :: proc(
	camera: Camera,
	pos: Vec3,
	pixel, resolution: Vec2,
) -> (
	origin, dir: Vec3,
) {
	uv := (2 * pixel - resolution) / resolution.y
	uv.y = -uv.y

	dir = linalg.normalize(
		uv.x * camera_right(camera) +
		uv.y * camera_up(camera) +
		camera.focal_length * camera_forward(camera),
	)

	return pos, dir
}

// Returns false when `point` is behind the camera.
camera_world_to_screen :: proc(
	camera: Camera,
	pos, point: Vec3,
	resolution: Vec2,
) -> (
	Vec2,
	bool,
) {
	rel := point - pos
	z := linalg.dot(rel, camera_forward(camera))
	if z <= 0 do return {}, false

	uv :=
		Vec2{linalg.dot(rel, camera_right(camera)), linalg.dot(rel, camera_up(camera))} *
		camera.focal_length /
		z
	uv.y = -uv.y
	return (uv * resolution.y + resolution) * 0.5, true
}

// >-------------------------------------------------------------------- Systems

camera_look_system :: proc(stuff: Stuff) {
	platform := ecs.get_stash(stuff, .Platform, Platform)
	window := platform.window
	events := platform.events

	query := ecs.query_make(stuff, {.Camera}, {})
	for _ in ecs.query_iter(&query) {
		camera := ecs.write_part(&query, .Camera, Camera)

		for ev in events {
			#partial switch ev.type {
			case .MOUSE_BUTTON_DOWN:
				if ev.button.button == sdl.BUTTON_RIGHT {
					camera.looking = true
					_ = sdl.SetWindowRelativeMouseMode(window, true)
				}
			case .MOUSE_BUTTON_UP:
				if ev.button.button == sdl.BUTTON_RIGHT {
					camera.looking = false
					_ = sdl.SetWindowRelativeMouseMode(window, false)
				}
			case .MOUSE_MOTION:
				if camera.looking {
					camera.yaw += ev.motion.xrel * camera.sensitivity
					camera.pitch -= ev.motion.yrel * camera.sensitivity
					camera.pitch = clamp(camera.pitch, -CAMERA_MAX_PITCH, CAMERA_MAX_PITCH)
				}
			}
		}
	}
}

camera_move_system :: proc(stuff: Stuff) {
	if ecs.get_stash(stuff, .Ui, Ui).wants_keyboard do return

	dt := ecs.get_stash(stuff, .Platform, Platform).dt
	keys := sdl.GetKeyboardState(nil)

	query := ecs.query_make(stuff, {.Camera, .Transform}, {})
	for _ in ecs.query_iter(&query) {
		camera := ecs.get_part(&query, .Camera, Camera)
		transform := ecs.write_part(&query, .Transform, Transform)

		forward := camera_forward(camera)
		right := camera_right(camera)

		move: Vec3
		if keys[sdl.Scancode.W] do move += forward
		if keys[sdl.Scancode.S] do move -= forward
		if keys[sdl.Scancode.D] do move += right
		if keys[sdl.Scancode.A] do move -= right
		if keys[sdl.Scancode.SPACE] do move += VEC3_UP
		if keys[sdl.Scancode.LCTRL] do move -= VEC3_UP

		if linalg.length(move) > 0 {
			speed := camera.move_speed
			if keys[sdl.Scancode.LSHIFT] do speed *= camera.fast_mult
			transform.pos += linalg.normalize(move) * speed * dt
		}
	}
}

camera_pick_system :: proc(stuff: Stuff) {
	ui := ecs.write_stash(stuff, .Ui, Ui)
	platform := ecs.get_stash(stuff, .Platform, Platform)

	width, height: i32
	sdl.GetWindowSize(platform.window, &width, &height)

	for event in platform.events {
		if event.type != .MOUSE_BUTTON_DOWN do continue
		if event.button.button != sdl.BUTTON_LEFT do continue

		query := ecs.query_make(stuff, {.Camera, .Transform}, {})
		for _ in ecs.query_iter(&query) {
			camera := ecs.get_part(&query, .Camera, Camera)
			pos := ecs.get_part(&query, .Transform, Transform).pos

			ro, rd := camera_screen_ray(
				camera,
				pos,
				{event.button.x, event.button.y},
				{f32(width), f32(height)},
			)

			thing, _ := pick(stuff, ro, rd)
			ui.selected = thing
		}
	}
}

// The nearest primitive whose bounding sphere the ray hits, else the nearest terrain patch
// whose bounding box it hits. Patch boxes reach up to the highest possible peak, so they
// would cover primitives standing in a valley. Nil when it hits nothing.
@(private = "file")
pick :: proc(stuff: Stuff, ro, rd: Vec3) -> (thing: Thing, hit: Vec3) {
	best_t := max(f32)
	query := ecs.query_make(stuff, {.Transform, .Primitive}, {})

	for candidate in ecs.query_iter(&query) {
		center := ecs.get_part(&query, .Transform, Transform).pos
		radius := shape_bound_radius(ecs.get_part(&query, .Primitive, Primitive).shape)

		oc := ro - center
		b := linalg.dot(oc, rd)
		disc := b * b - linalg.dot(oc, oc) + radius * radius
		if disc < 0 do continue

		t := -b - math.sqrt(disc)
		if t > 0 && t < best_t {
			best_t = t
			thing = candidate
		}
	}

	if thing == {} {
		patch_query := ecs.query_make(stuff, {.Transform, .Terrain_Patch}, {})

		for candidate in ecs.query_iter(&patch_query) {
			transform := ecs.get_part(&patch_query, .Transform, Transform)
			center, half_extents := terrain_patch_bounds(
				ecs.get_part(&patch_query, .Terrain_Patch, Terrain_Patch),
			)

			inv := linalg.quaternion_inverse(quat_normalize_or_identity(transform.rot))
			local_ro := linalg.quaternion128_mul_vector3(inv, ro - transform.pos) - center
			local_rd := linalg.quaternion128_mul_vector3(inv, rd)

			t, ok := ray_box(local_ro, local_rd, half_extents)
			if ok && t < best_t {
				best_t = t
				thing = candidate
			}
		}
	}

	if thing != {} do hit = ro + rd * best_t
	return
}

// Slab test against a box centered on the origin. The distance to the entry point, or to
// the exit point when the ray starts inside.
@(private = "file")
ray_box :: proc(ro, rd, half_extents: Vec3) -> (t: f32, ok: bool) {
	inv := 1 / rd
	a := (-half_extents - ro) * inv
	b := (half_extents - ro) * inv

	near := linalg.max(linalg.min(a, b))
	far := linalg.min(linalg.max(a, b))
	if far < 0 || near > far do return 0, false

	return near > 0 ? near : far, true
}
