package tools

import "../../libs/ecs"
import "../game"
import "core:math/linalg"
import sdl "vendor:sdl3"

system_select :: proc(stuff: Stuff) {
	ui := ecs.write_stash(stuff, .Ui, Ui)
	platform := ecs.get_stash(stuff, .Platform, game.Platform)

	camera, pos, ok := game.camera_first(stuff)
	if !ok do return

	width, height: i32
	sdl.GetWindowSize(platform.window, &width, &height)

	for event in platform.events {
		if event.type != .MOUSE_BUTTON_DOWN || event.button.button != sdl.BUTTON_LEFT do continue

		mouse := Vec2{event.button.x, event.button.y}
		ro, rd := game.camera_screen_ray(camera, pos, mouse, {f32(width), f32(height)})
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
		transform := ecs.get_part(&query, .Transform, game.Transform)
		edit := ecs.get_part(&query, .Edit, game.Edit)
		half_extents := game.edit_repeat_bounds(edit)

		inv := linalg.quaternion_inverse(game.quat_normalize_or_identity(transform.rot))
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
