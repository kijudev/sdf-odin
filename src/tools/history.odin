package tools

import "../../libs/ecs"
import imgui "../../libs/imgui"
import "../game"
import sdl "vendor:sdl3"

system_history :: proc(stuff: Stuff) {
	if !is_editing(ecs.get_stash(stuff, .Ui, Ui)) do history_flush(stuff)
}

is_editing :: proc(ui: Ui) -> bool {
	keys := sdl.GetKeyboardState(nil)
	arrows :=
		keys[sdl.Scancode.LEFT] ||
		keys[sdl.Scancode.RIGHT] ||
		keys[sdl.Scancode.UP] ||
		keys[sdl.Scancode.DOWN]

	return ui.gizmo.active != .None || arrows || imgui.IsAnyItemActive()
}

history_flush :: proc(stuff: Stuff) {
	ecs.commit(ecs.write_stash(stuff, .History, History), stuff.world, "Edit")
}

part_log_if_changed :: proc(stuff: Stuff, thing: Thing, kind: Kind, part: $T) {
	if old, ok := ecs.get_part(stuff, thing, kind, T); ok && old == part do return
	ecs.set_part(stuff, thing, kind, part, ecs.write_stash(stuff, .History, History))
}

stash_log_if_changed :: proc(stuff: Stuff, kind: Kind, stash: $T) {
	if ecs.get_stash(stuff, kind, T) == stash do return
	ecs.set_stash(stuff, kind, stash, ecs.write_stash(stuff, .History, History))
}

history_jump :: proc(stuff: Stuff, count: int) {
	history_flush(stuff)
	ecs.jump(ecs.write_stash(stuff, .History, History), stuff.world, count)
}

history_undo :: proc(stuff: Stuff) {
	applied := ecs.history_count_undo(ecs.write_stash(stuff, .History, History))
	if applied > 0 do history_jump(stuff, applied - 1)
}

history_redo :: proc(stuff: Stuff) {
	history := ecs.write_stash(stuff, .History, History)
	applied := ecs.history_count_undo(history)
	if ecs.history_count_redo(history) > 0 do history_jump(stuff, applied + 1)
}

// >-------------------------------------------------------------------- Actions

thing_spawn :: proc(stuff: Stuff) -> Thing {
	history_flush(stuff)
	history := ecs.write_stash(stuff, .History, History)

	thing := ecs.spawn(stuff, history)
	ecs.set_part(
		stuff,
		thing,
		.Transform,
		game.Transform{pos = spawn_pos(stuff), rot = game.QUAT_IDENTITY},
		history,
	)
	ecs.set_part(stuff, thing, .Edit, game.EDIT_DEFAULT, history)

	ecs.commit(history, stuff.world, "New thing")
	return thing
}

thing_duplicate :: proc(stuff: Stuff, thing: Thing) -> Thing {
	history_flush(stuff)

	dup := clipboard_paste(stuff, clipboard_copy(stuff, thing))

	ecs.commit(ecs.write_stash(stuff, .History, History), stuff.world, "Duplicate")
	return dup
}

thing_paste :: proc(stuff: Stuff, clipboard: Scratch) -> Thing {
	history_flush(stuff)

	clipboard := clipboard
	if t, ok := &clipboard.transform.?; ok do t.pos = spawn_pos(stuff)
	thing := clipboard_paste(stuff, clipboard)

	ecs.commit(ecs.write_stash(stuff, .History, History), stuff.world, "Paste")
	return thing
}

thing_destroy :: proc(stuff: Stuff, thing: Thing) {
	history_flush(stuff)

	history := ecs.write_stash(stuff, .History, History)
	ecs.kill(stuff, thing, history)
	ecs.commit(history, stuff.world, "Destroy")
}

part_add_default :: proc(stuff: Stuff, thing: Thing, kind: Kind) {
	history_flush(stuff)
	history := ecs.write_stash(stuff, .History, History)

	#partial switch kind {
	case .Transform:
		ecs.set_part(
			stuff,
			thing,
			.Transform,
			game.Transform{pos = spawn_pos(stuff), rot = game.QUAT_IDENTITY},
			history,
		)
	case .Camera:
		ecs.set_part(stuff, thing, .Camera, game.CAMERA_DEFAULT, history)
	case .Edit:
		ecs.set_part(stuff, thing, .Edit, game.EDIT_DEFAULT, history)
	case .Light:
		ecs.set_part(stuff, thing, .Light, game.LIGHT_DEFAULT, history)
	}

	ecs.commit(history, stuff.world, "Add part")
}

part_remove :: proc(stuff: Stuff, thing: Thing, kind: Kind) {
	history_flush(stuff)

	history := ecs.write_stash(stuff, .History, History)
	ecs.remove_part(stuff, thing, kind, history)
	ecs.commit(history, stuff.world, "Remove part")
}
