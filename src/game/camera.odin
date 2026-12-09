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
	pitch:        f32,
	focal_length: f32,
	move_speed:   f32,
	fast_mult:    f32,
	sensitivity:  f32,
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

// The nearest edit whose bounds the ray hits, a sphere for primitives and a box for terrain.
// Primitives win over terrain, because a patch's box reaches up to the highest possible peak
// and would cover primitives standing in a valley. Nil when it hits nothing.
@(private = "file")
pick :: proc(stuff: Stuff, ro, rd: Vec3) -> (thing: Thing, hit: Vec3) {
	primitive_t, terrain_t := max(f32), max(f32)
	primitive_thing, terrain_thing: Thing
	query := ecs.query_make(stuff, {.Transform, .Edit}, {})

	for candidate in ecs.query_iter(&query) {
		transform := ecs.get_part(&query, .Transform, Transform)
		primitive := ecs.get_part(&query, .Edit, Edit).primitive

		if patch, is_terrain := primitive.(Terrain_Patch); is_terrain {
			center, half_extents := terrain_patch_bounds(patch)

			inv := linalg.quaternion_inverse(quat_normalize_or_identity(transform.rot))
			local_ro := linalg.quaternion128_mul_vector3(inv, ro - transform.pos) - center
			local_rd := linalg.quaternion128_mul_vector3(inv, rd)

			t, ok := ray_box(local_ro, local_rd, half_extents)
			if ok && t < terrain_t do terrain_t, terrain_thing = t, candidate
			continue
		}

		radius := primitive_bound_radius(primitive)
		oc := ro - transform.pos
		b := linalg.dot(oc, rd)
		disc := b * b - linalg.dot(oc, oc) + radius * radius
		if disc < 0 do continue

		t := -b - math.sqrt(disc)
		if t > 0 && t < primitive_t do primitive_t, primitive_thing = t, candidate
	}

	if primitive_thing != {} do return primitive_thing, ro + rd * primitive_t
	if terrain_thing != {} do return terrain_thing, ro + rd * terrain_t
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
