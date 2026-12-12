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
	ecs.set_part(stuff, thing, .Transform, Transform{pos = pos, rot = QUAT_IDENTITY})
	ecs.set_part(stuff, thing, .Camera, camera)
	return thing
}

camera_first :: proc(stuff: Stuff) -> (camera: Camera, pos: Vec3, ok: bool) {
	query := ecs.query_make(stuff, {.Camera, .Transform}, {})
	if _, found := ecs.iter(&query); !found do return

	camera = ecs.get_part(&query, .Camera, Camera)
	pos = ecs.get_part(&query, .Transform, Transform).pos
	return camera, pos, true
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

system_camera_look :: proc(stuff: Stuff) {
	platform := ecs.get_stash(stuff, .Platform, Platform)
	window := platform.window
	events := platform.events

	query := ecs.query_make(stuff, {.Camera}, {})
	for _ in ecs.iter(&query) {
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

system_camera_move :: proc(stuff: Stuff) {
	if ecs.get_stash(stuff, .Ui, Ui).wants_keyboard do return
	if sdl.GetModState() & sdl.KMOD_CTRL != {} do return

	dt := ecs.get_stash(stuff, .Platform, Platform).dt
	keys := sdl.GetKeyboardState(nil)

	query := ecs.query_make(stuff, {.Camera, .Transform}, {})
	for _ in ecs.iter(&query) {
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
		if keys[sdl.Scancode.LSHIFT] do move -= VEC3_UP

		if linalg.length(move) > 0 {
			speed := camera.move_speed
			if keys[sdl.Scancode.LALT] do speed *= camera.fast_mult
			transform.pos += linalg.normalize(move) * speed * dt
		}
	}
}

system_camera_pick :: proc(stuff: Stuff) {
	ui := ecs.write_stash(stuff, .Ui, Ui)
	platform := ecs.get_stash(stuff, .Platform, Platform)

	camera, pos, ok := camera_first(stuff)
	if !ok do return

	width, height: i32
	sdl.GetWindowSize(platform.window, &width, &height)

	for event in platform.events {
		if event.type != .MOUSE_BUTTON_DOWN || event.button.button != sdl.BUTTON_LEFT do continue

		mouse := Vec2{event.button.x, event.button.y}
		ro, rd := camera_screen_ray(camera, pos, mouse, {f32(width), f32(height)})
		ui.selected = pick(stuff, ro, rd)
	}
}

// Height displaced boxes reach up to the highest peak, so any other edit in them wins.
@(private = "file")
pick :: proc(stuff: Stuff, ro, rd: Vec3) -> Thing {
	primitive_t, height_t := max(f32), max(f32)
	primitive_thing, height_thing: Thing
	query := ecs.query_make(stuff, {.Transform, .Edit}, {})

	for candidate in ecs.iter(&query) {
		transform := ecs.get_part(&query, .Transform, Transform)
		edit := ecs.get_part(&query, .Edit, Edit)
		half_extents := edit_repeat_bounds(edit)

		inv := linalg.quaternion_inverse(quat_normalize_or_identity(transform.rot))
		local_ro := linalg.quaternion128_mul_vector3(inv, ro - transform.pos)
		local_rd := linalg.quaternion128_mul_vector3(inv, rd)

		t, ok := ray_box(local_ro, local_rd, half_extents)
		if !ok do continue

		if edit.displacement.kind == .Height {
			if t < height_t do height_t, height_thing = t, candidate
		} else {
			if t < primitive_t do primitive_t, primitive_thing = t, candidate
		}
	}

	return primitive_thing != {} ? primitive_thing : height_thing
}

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
