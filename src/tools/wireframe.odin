package tools

import "../../libs/ecs"
import imgui "../../libs/imgui"
import "../game"
import "core:math/linalg"
import sdl "vendor:sdl3"

system_wireframe :: proc(stuff: Stuff) {
	ui := ecs.get_stash(stuff, .Ui, Ui)
	if !ui.show_wireframes do return

	platform := ecs.get_stash(stuff, .Platform, game.Platform)
	camera, camera_pos, ok := game.camera_first(stuff)
	if !ok do return

	width, height: i32
	sdl.GetWindowSize(platform.window, &width, &height)

	view := Wire_View {
		list       = imgui.GetBackgroundDrawList(),
		camera     = camera,
		pos        = camera_pos,
		resolution = {f32(width), f32(height)},
		thickness  = imgui.GetStyle().FontScaleDpi,
	}

	query := ecs.query_make(stuff, {.Transform, .Edit}, {})
	for thing in ecs.iter(&query) {
		transform := ecs.get_part(&query, .Transform, game.Transform)
		edit := ecs.get_part(&query, .Edit, game.Edit)
		rot := game.quat_normalize_or_identity(transform.rot)
		half_extents := game.edit_repeat_bounds(edit)

		corners: [8]Vec3
		for i in 0 ..< 8 {
			sign := Vec3{i & 1 != 0 ? 1 : -1, i & 2 != 0 ? 1 : -1, i & 4 != 0 ? 1 : -1}
			corners[i] = transform.pos + linalg.quaternion128_mul_vector3(rot, sign * half_extents)
		}

		color := ui.wireframe_color
		if thing == ui.selected do color.a = 1
		col := imgui.ColorConvertFloat4ToU32(color)
		for i in 0 ..< 8 {
			for bit in ([3]int{1, 2, 4}) {
				if i & bit == 0 do draw_line_3d(view, corners[i], corners[i | bit], col)
			}
		}
	}
}

// >------------------------------------------------------------------ Internals

@(private = "file")
Wire_View :: struct {
	list:       ^imgui.DrawList,
	camera:     game.Camera,
	pos:        Vec3,
	resolution: Vec2,
	thickness:  f32,
}

// Clipped against the near plane, otherwise edges crossing the camera vanish.
@(private = "file")
draw_line_3d :: proc(view: Wire_View, a, b: Vec3, col: u32) {
	forward := game.camera_forward(view.camera)
	za := linalg.dot(a - view.pos, forward)
	zb := linalg.dot(b - view.pos, forward)
	if za < WIRE_NEAR && zb < WIRE_NEAR do return

	a, b := a, b
	if za < WIRE_NEAR do a = linalg.lerp(a, b, (WIRE_NEAR - za) / (zb - za))
	if zb < WIRE_NEAR do b = linalg.lerp(b, a, (WIRE_NEAR - zb) / (za - zb))

	sa, _ := game.camera_world_to_screen(view.camera, view.pos, a, view.resolution)
	sb, _ := game.camera_world_to_screen(view.camera, view.pos, b, view.resolution)
	imgui.DrawList_AddLine(view.list, sa, sb, col, view.thickness)
}
