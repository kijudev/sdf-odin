package tools

import "../../libs/ecs"
import "../game"
import "core:math/linalg"
import sdl "vendor:sdl3"

Scratch :: struct {
	transform: Maybe(game.Transform),
	edit:      Maybe(game.Edit),
	light:     Maybe(game.Light),
}

system_shortcuts :: proc(stuff: Stuff) {
	ui := ecs.write_stash(stuff, .Ui, Ui)
	platform := ecs.get_stash(stuff, .Platform, game.Platform)

	for ev in platform.events {
		if ev.type != .KEY_DOWN || ev.key.repeat do continue

		if ev.key.scancode == .DELETE || ev.key.scancode == .BACKSPACE {
			if can_edit(stuff, ui.selected) do thing_destroy(stuff, ui.selected)
			continue
		}

		if ev.key.mod & sdl.KMOD_CTRL == {} do continue

		#partial switch ev.key.scancode {
		case .Z:
			if ev.key.mod & sdl.KMOD_SHIFT != {} do history_redo(stuff)
			else do history_undo(stuff)
		case .Y:
			history_redo(stuff)
		case .N:
			ui.selected = thing_spawn(stuff)
		case .C:
			if can_edit(stuff, ui.selected) do ui.clipboard = clipboard_copy(stuff, ui.selected)
		case .V:
			if clipboard, ok := ui.clipboard.?; ok do ui.selected = thing_paste(stuff, clipboard)
		case .D:
			if can_edit(stuff, ui.selected) do ui.selected = thing_duplicate(stuff, ui.selected)
		}
	}
}

can_edit :: proc(stuff: Stuff, thing: Thing) -> bool {
	return ecs.is_alive(stuff, thing) && !ecs.has_part(stuff, thing, .Camera)
}

clipboard_copy :: proc(stuff: Stuff, thing: Thing) -> (clipboard: Scratch) {
	if t, ok := ecs.get_part(stuff, thing, .Transform, game.Transform); ok do clipboard.transform = t
	if e, ok := ecs.get_part(stuff, thing, .Edit, game.Edit); ok do clipboard.edit = e
	if l, ok := ecs.get_part(stuff, thing, .Light, game.Light); ok do clipboard.light = l

	return
}

clipboard_paste :: proc(stuff: Stuff, clipboard: Scratch) -> Thing {
	history := ecs.write_stash(stuff, .History, History)
	thing := ecs.spawn(stuff, history)

	if t, ok := clipboard.transform.?; ok do ecs.set_part(stuff, thing, .Transform, t, history)
	if e, ok := clipboard.edit.?; ok do ecs.set_part(stuff, thing, .Edit, e, history)
	if l, ok := clipboard.light.?; ok do ecs.set_part(stuff, thing, .Light, l, history)

	return thing
}

system_nudge :: proc(stuff: Stuff) {
	ui := ecs.get_stash(stuff, .Ui, Ui)
	if ecs.get_stash(stuff, .Platform, game.Platform).keyboard_captured do return
	if sdl.GetModState() & sdl.KMOD_CTRL != {} do return
	if ecs.has_part(stuff, ui.selected, .Camera) do return

	camera, camera_pos, ok := game.camera_first(stuff)
	if !ok do return

	transform, has_transform := ecs.get_part(stuff, ui.selected, .Transform, game.Transform)
	if !has_transform do return

	keys := sdl.GetKeyboardState(nil)

	move: Vec3
	if keys[sdl.Scancode.RIGHT] do move += game.camera_right(camera)
	if keys[sdl.Scancode.LEFT] do move -= game.camera_right(camera)
	if keys[sdl.Scancode.UP] do move += game.camera_up(camera)
	if keys[sdl.Scancode.DOWN] do move -= game.camera_up(camera)
	if move == {} do return

	speed := NUDGE_SPEED * max(linalg.distance(camera_pos, transform.pos), 1)
	if keys[sdl.Scancode.LALT] do speed *= camera.fast_mult

	dt := ecs.get_stash(stuff, .Platform, game.Platform).dt
	transform.pos += linalg.normalize(move) * speed * dt
	part_log_if_changed(stuff, ui.selected, .Transform, transform)
}
