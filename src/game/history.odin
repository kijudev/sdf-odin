package game

import "../../libs/ecs"
import imgui "../../libs/imgui"
import sdl "vendor:sdl3"

HISTORY_MAX_STEPS :: 200

get_history :: proc(stuff: Stuff) -> ^History {
	return ecs.write_stash(stuff, .History, History)
}

// Drags, nudges and inspector edits write parts through pointers, which the history doesn't see.
// The selected thing's parts are kept in a snapshot, and whatever changed is logged once nothing
// is being edited, so a whole drag becomes one step.
system_history :: proc(stuff: Stuff) {
	ui := ecs.get_stash(stuff, .Ui, Ui)
	if ui.selected == ui.snapshot_thing && is_editing(ui) do return

	history_flush(stuff)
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

// Logs and commits what changed on the snapshot thing, then snapshots the selected thing.
history_flush :: proc(stuff: Stuff) {
	ui := ecs.write_stash(stuff, .Ui, Ui)
	history := get_history(stuff)
	thing := ui.snapshot_thing

	if can_edit(stuff, thing) {
		now := clipboard_copy(stuff, thing)
		transform := log_change(stuff, thing, .Transform, ui.snapshot.transform, now.transform)
		edit := log_change(stuff, thing, .Edit, ui.snapshot.edit, now.edit)
		light := log_change(stuff, thing, .Light, ui.snapshot.light, now.light)

		if transform do ecs.commit(history, stuff.world, "Transform")
		else if edit do ecs.commit(history, stuff.world, "Shape")
		else if light do ecs.commit(history, stuff.world, "Light")
	}

	history_snapshot(stuff)
}

history_snapshot :: proc(stuff: Stuff) {
	ui := ecs.write_stash(stuff, .Ui, Ui)
	ui.snapshot_thing = ui.selected
	ui.snapshot = clipboard_copy(stuff, ui.selected)
}

// Adding and removing parts are logged by their own actions, so only changed values count here.
log_change :: proc(stuff: Stuff, thing: Thing, kind: Kind, before, now: Maybe($T)) -> bool {
	b, had := before.?
	n, has := now.?
	if !had || !has || b == n do return false

	// The log reads the old value from the world, so put it back before setting the new one.
	ecs.write_part(stuff, thing, kind, T)^ = b
	ecs.set_part(stuff, thing, kind, n, get_history(stuff))
	return true
}

history_jump :: proc(stuff: Stuff, count: int) {
	history_flush(stuff)
	ecs.jump(get_history(stuff), stuff.world, count)
	history_snapshot(stuff)
}

history_undo :: proc(stuff: Stuff) {
	applied := ecs.history_count_undo(get_history(stuff))
	if applied > 0 do history_jump(stuff, applied - 1)
}

history_redo :: proc(stuff: Stuff) {
	history := get_history(stuff)
	applied := ecs.history_count_undo(history)
	if ecs.history_count_redo(history) > 0 do history_jump(stuff, applied + 1)
}

// >-------------------------------------------------------------------- Actions

thing_spawn :: proc(stuff: Stuff) -> Thing {
	history_flush(stuff)
	history := get_history(stuff)

	thing := ecs.spawn(stuff, history)
	ecs.set_part(
		stuff,
		thing,
		.Transform,
		Transform{pos = spawn_pos(stuff), rot = QUAT_IDENTITY},
		history,
	)

	ecs.commit(history, stuff.world, "New thing")
	return thing
}

thing_duplicate :: proc(stuff: Stuff, thing: Thing) -> Thing {
	history_flush(stuff)

	dup := clipboard_paste(stuff, clipboard_copy(stuff, thing))

	ecs.commit(get_history(stuff), stuff.world, "Duplicate")
	return dup
}

thing_paste :: proc(stuff: Stuff, clipboard: Clipboard) -> Thing {
	history_flush(stuff)

	clipboard := clipboard
	if t, ok := &clipboard.transform.?; ok do t.pos = spawn_pos(stuff)
	thing := clipboard_paste(stuff, clipboard)

	ecs.commit(get_history(stuff), stuff.world, "Paste")
	return thing
}

thing_destroy :: proc(stuff: Stuff, thing: Thing) {
	history_flush(stuff)

	history := get_history(stuff)
	ecs.kill(stuff, thing, history)
	ecs.commit(history, stuff.world, "Destroy")
}

part_add :: proc(stuff: Stuff, thing: Thing, kind: Kind) {
	history_flush(stuff)
	history := get_history(stuff)

	#partial switch kind {
	case .Transform:
		ecs.set_part(
			stuff,
			thing,
			.Transform,
			Transform{pos = spawn_pos(stuff), rot = QUAT_IDENTITY},
			history,
		)
	case .Camera:
		ecs.set_part(stuff, thing, .Camera, CAMERA_DEFAULT, history)
	case .Edit:
		ecs.set_part(stuff, thing, .Edit, EDIT_DEFAULT, history)
	case .Light:
		ecs.set_part(stuff, thing, .Light, LIGHT_DEFAULT, history)
	}

	ecs.commit(history, stuff.world, "Add part")
}

part_remove :: proc(stuff: Stuff, thing: Thing, kind: Kind) {
	history_flush(stuff)

	history := get_history(stuff)
	ecs.remove_part(stuff, thing, kind, history)
	ecs.commit(history, stuff.world, "Remove part")
}
