package game

import "../../libs/ecs"
import "core:math/linalg"
import sdl "vendor:sdl3"

Clipboard :: struct {
	transform: Maybe(Transform),
	edit:      Maybe(Edit),
	light:     Maybe(Light),
}

system_shortcuts :: proc(stuff: Stuff) {
	ui := ecs.write_stash(stuff, .Ui, Ui)
	platform := ecs.get_stash(stuff, .Platform, Platform)

	for ev in platform.events {
		if ev.type != .KEY_DOWN || ev.key.repeat do continue

		if ev.key.scancode == .DELETE || ev.key.scancode == .BACKSPACE {
			ecs.kill(stuff, ui.selected)
			continue
		}

		if ev.key.mod & sdl.KMOD_CTRL == {} do continue

		#partial switch ev.key.scancode {
		case .N:
			ui.selected = thing_spawn(stuff)
		case .C:
			if can_copy(stuff, ui.selected) do ui.clipboard = clipboard_copy(stuff, ui.selected)
		case .V:
			if clipboard, ok := ui.clipboard.?; ok do ui.selected = thing_paste(stuff, clipboard)
		case .D:
			if can_copy(stuff, ui.selected) do ui.selected = thing_duplicate(stuff, ui.selected)
		}
	}
}

can_copy :: proc(stuff: Stuff, thing: Thing) -> bool {
	return ecs.is_alive(stuff, thing) && !ecs.has_part(stuff, thing, .Camera)
}

clipboard_copy :: proc(stuff: Stuff, thing: Thing) -> (clipboard: Clipboard) {
	if t, ok := ecs.get_part(stuff, thing, .Transform, Transform); ok do clipboard.transform = t
	if e, ok := ecs.get_part(stuff, thing, .Edit, Edit); ok do clipboard.edit = e
	if l, ok := ecs.get_part(stuff, thing, .Light, Light); ok do clipboard.light = l

	return
}

clipboard_paste :: proc(stuff: Stuff, clipboard: Clipboard) -> Thing {
	thing := ecs.spawn(stuff)

	if t, ok := clipboard.transform.?; ok do ecs.set_part(stuff, thing, .Transform, t)
	if e, ok := clipboard.edit.?; ok do ecs.set_part(stuff, thing, .Edit, e)
	if l, ok := clipboard.light.?; ok do ecs.set_part(stuff, thing, .Light, l)

	return thing
}

thing_spawn :: proc(stuff: Stuff) -> Thing {
	thing := ecs.spawn(stuff)
	ecs.set_part(stuff, thing, .Transform, Transform{pos = spawn_pos(stuff), rot = QUAT_IDENTITY})
	return thing
}

thing_duplicate :: proc(stuff: Stuff, thing: Thing) -> Thing {
	return clipboard_paste(stuff, clipboard_copy(stuff, thing))
}

thing_paste :: proc(stuff: Stuff, clipboard: Clipboard) -> Thing {
	clipboard := clipboard
	if t, ok := &clipboard.transform.?; ok do t.pos = spawn_pos(stuff)

	return clipboard_paste(stuff, clipboard)
}

// Fraction of the distance to the camera per second, so things cross the screen at the same speed.
NUDGE_SPEED :: 0.5

system_nudge :: proc(stuff: Stuff) {
	ui := ecs.get_stash(stuff, .Ui, Ui)
	if ui.wants_keyboard do return
	if sdl.GetModState() & sdl.KMOD_CTRL != {} do return
	if ecs.has_part(stuff, ui.selected, .Camera) do return

	camera, camera_pos, ok := camera_first(stuff)
	if !ok do return

	transform := ecs.write_part(stuff, ui.selected, .Transform, Transform)
	if transform == nil do return

	keys := sdl.GetKeyboardState(nil)

	move: Vec3
	if keys[sdl.Scancode.RIGHT] do move += camera_right(camera)
	if keys[sdl.Scancode.LEFT] do move -= camera_right(camera)
	if keys[sdl.Scancode.UP] do move += camera_up(camera)
	if keys[sdl.Scancode.DOWN] do move -= camera_up(camera)
	if move == {} do return

	speed := NUDGE_SPEED * max(linalg.distance(camera_pos, transform.pos), 1)
	if keys[sdl.Scancode.LALT] do speed *= camera.fast_mult

	dt := ecs.get_stash(stuff, .Platform, Platform).dt
	transform.pos += linalg.normalize(move) * speed * dt
}
