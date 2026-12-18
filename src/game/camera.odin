package game

import "../../libs/ecs"
import "core:math"
import "core:math/linalg"
import sdl "vendor:sdl3"

// >---------------------------------------------------------------- Camera Part

Camera :: struct {
	yaw:          f32,
	pitch:        f32 `ui:"-1.55,1.55"`,
	focal_length: f32 `ui:"0.1,5"`,
	move_speed:   f32 `ui:"0"`,
	fast_mult:    f32 `ui:"1"`,
	sensitivity:  f32 `ui:"0,0.02,%.4f"`,
	looking:      bool `ui:"-"`,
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
	platform := ecs.get_stash(stuff, .Platform, Platform)
	if platform.keyboard_captured do return
	if sdl.GetModState() & sdl.KMOD_CTRL != {} do return

	dt := platform.dt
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
