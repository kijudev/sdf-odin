package tools

import "../../libs/ecs"
import imgui "../../libs/imgui"
import "../game"
import "core:math"
import "core:math/linalg"
import sdl "vendor:sdl3"

Gizmo_Mode :: enum {
	Translate,
	Rotate,
	Scale,
}

Gizmo_Handle :: enum {
	None,
	X,
	Y,
	Z,
	Center,
}

Gizmo :: struct {
	mode:            Gizmo_Mode,
	local:           bool,
	hot:             Gizmo_Handle,
	active:          Gizmo_Handle,
	start_transform: game.Transform,
	start_primitive: game.Primitive,
	start_mouse:     Vec2,
	start_hit:       Vec3,
	axis:            Vec3,
	tangent:         Vec2,
}

system_gizmo :: proc(stuff: Stuff) {
	ui := ecs.write_stash(stuff, .Ui, Ui)
	platform := ecs.write_stash(stuff, .Platform, game.Platform)
	gizmo := &ui.gizmo

	for ev in platform.events {
		if ev.type != .KEY_DOWN || ev.key.repeat do continue

		#partial switch ev.key.scancode {
		case ._1:
			gizmo.mode, gizmo.active = .Translate, .None
		case ._2:
			gizmo.mode, gizmo.active = .Rotate, .None
		case ._3:
			gizmo.mode, gizmo.active = .Scale, .None
		case .L:
			gizmo.local = !gizmo.local
		}
	}

	thing := ui.selected
	if !ecs.is_alive(stuff, thing) || ecs.has_part(stuff, thing, .Camera) {
		gizmo.hot, gizmo.active = .None, .None
		return
	}

	transform, has_transform := ecs.get_part(stuff, thing, .Transform, game.Transform)
	edit, has_edit := ecs.get_part(stuff, thing, .Edit, game.Edit)
	if !has_transform || (gizmo.mode == .Scale && !has_edit) do return

	camera, camera_pos, has_camera := game.camera_first(stuff)
	if !has_camera do return

	width, height: i32
	sdl.GetWindowSize(platform.window, &width, &height)

	view := View {
		camera     = camera,
		pos        = camera_pos,
		resolution = {f32(width), f32(height)},
		dpi        = imgui.GetStyle().FontScaleDpi,
	}

	if gizmo.active != .None && !imgui.IsMouseDown(.Left) do gizmo.active = .None

	if gizmo.active == .None {
		layout, visible := gizmo_layout(view, gizmo^, transform)
		if !visible do return

		gizmo.hot = .None
		if !imgui.GetIO().WantCaptureMouse && !camera.looking {
			gizmo.hot, _ = gizmo_hit(view, gizmo^, layout, imgui.GetMousePos())
		}

		for ev, i in platform.events {
			if ev.type != .MOUSE_BUTTON_DOWN || ev.button.button != sdl.BUTTON_LEFT do continue

			mouse := Vec2{ev.button.x, ev.button.y}
			handle, ring_point := gizmo_hit(view, gizmo^, layout, mouse)
			if handle == .None do continue

			gizmo_begin(gizmo, view, layout, handle, mouse, ring_point, transform, edit.primitive)

			ordered_remove(&platform.events, i)
			break
		}
	} else {
		gizmo_drag(gizmo, view, stuff, thing, imgui.GetMousePos())
		transform, _ = ecs.get_part(stuff, thing, .Transform, game.Transform)
	}

	if layout, visible := gizmo_layout(view, gizmo^, transform); visible {
		gizmo_draw(view, gizmo^, layout)
	}
}

// >------------------------------------------------------------------ Internals

@(private = "file")
View :: struct {
	camera:     game.Camera,
	pos:        Vec3,
	resolution: Vec2,
	dpi:        f32,
}

@(private = "file")
Layout :: struct {
	pos:     Vec3,
	center:  Vec2,
	length:  f32,
	axes:    [3]Vec3,
	tips:    [3]Vec2,
	visible: [3]bool,
}

@(private = "file")
gizmo_layout :: proc(
	view: View,
	gizmo: Gizmo,
	transform: game.Transform,
) -> (
	layout: Layout,
	ok: bool,
) {
	layout.pos = transform.pos
	layout.center = to_screen(view, transform.pos) or_return

	depth := linalg.dot(transform.pos - view.pos, game.camera_forward(view.camera))
	layout.length =
		GIZMO_SIZE * view.dpi * 2 * depth / (view.camera.focal_length * view.resolution.y)

	local := gizmo.local || gizmo.mode == .Scale
	rot := game.quat_normalize_or_identity(transform.rot)

	for i in 0 ..< 3 {
		axis: Vec3
		axis[i] = 1
		layout.axes[i] = local ? linalg.quaternion128_mul_vector3(rot, axis) : axis

		tip, on_screen := to_screen(view, layout.pos + layout.axes[i] * layout.length)

		short := linalg.length(tip - layout.center) < GIZMO_SIZE * view.dpi * 0.15
		layout.tips[i] = tip
		layout.visible[i] = on_screen && !short
	}

	return layout, true
}

@(private = "file")
gizmo_hit :: proc(
	view: View,
	gizmo: Gizmo,
	layout: Layout,
	mouse: Vec2,
) -> (
	handle: Gizmo_Handle,
	ring_point: Vec3,
) {
	grab := GIZMO_GRAB * view.dpi
	best := grab

	if gizmo.mode == .Rotate {
		for i in 0 ..< 3 {
			prev, prev_ok := Vec3{}, false

			for k in 0 ..= GIZMO_RING_SEGMENTS {
				p := ring_point_at(layout, i, k)
				front := is_front(view, layout, p)
				if front && prev_ok {
					a, a_ok := to_screen(view, prev)
					b, b_ok := to_screen(view, p)
					if a_ok && b_ok {
						d := segment_distance(mouse, a, b)
						if d < best {
							best, handle, ring_point = d, axis_handle(i), p
						}
					}
				}
				prev, prev_ok = p, front
			}
		}

		return
	}

	center := linalg.abs(mouse - layout.center)
	if max(center.x, center.y) < GIZMO_HANDLE * view.dpi + grab * 0.5 do return .Center, {}

	for i in 0 ..< 3 {
		if !layout.visible[i] do continue

		d := segment_distance(mouse, layout.center, layout.tips[i])
		if d < best do best, handle = d, axis_handle(i)
	}

	return
}

@(private = "file")
gizmo_begin :: proc(
	gizmo: ^Gizmo,
	view: View,
	layout: Layout,
	handle: Gizmo_Handle,
	mouse: Vec2,
	ring_point: Vec3,
	transform: game.Transform,
	primitive: game.Primitive,
) {
	gizmo.active = handle
	gizmo.start_transform = transform
	gizmo.start_primitive = primitive
	gizmo.start_mouse = mouse
	if handle != .Center do gizmo.axis = layout.axes[axis_index(handle)]

	ro, rd := mouse_ray(view, mouse)

	switch gizmo.mode {
	case .Translate:
		if handle == .Center {
			gizmo.start_hit, _ = ray_plane(ro, rd, layout.pos, game.camera_forward(view.camera))
		} else {
			gizmo.start_hit, _ = closest_on_axis(layout.pos, gizmo.axis, ro, rd)
		}

	case .Scale:
		if handle != .Center do gizmo.start_hit, _ = closest_on_axis(layout.pos, gizmo.axis, ro, rd)

	case .Rotate:
		radial := linalg.normalize(ring_point - layout.pos)
		ahead := ring_point + linalg.cross(gizmo.axis, radial) * layout.length * 0.1

		a, _ := to_screen(view, ring_point)
		b, _ := to_screen(view, ahead)
		gizmo.tangent = linalg.length(b - a) > 1e-3 ? linalg.normalize(b - a) : {1, 0}
	}
}

@(private = "file")
gizmo_drag :: proc(gizmo: ^Gizmo, view: View, stuff: Stuff, thing: Thing, mouse: Vec2) {
	start := gizmo.start_transform
	transform, _ := ecs.get_part(stuff, thing, .Transform, game.Transform)
	ro, rd := mouse_ray(view, mouse)

	switch gizmo.mode {
	case .Translate:
		hit: Vec3
		ok: bool

		if gizmo.active == .Center {
			hit, ok = ray_plane(ro, rd, start.pos, game.camera_forward(view.camera))
		} else {
			hit, ok = closest_on_axis(start.pos, gizmo.axis, ro, rd)
		}

		if !ok do return
		transform.pos = start.pos + hit - gizmo.start_hit
		part_log_if_changed(stuff, thing, .Transform, transform)

	case .Rotate:
		angle := linalg.dot(mouse - gizmo.start_mouse, gizmo.tangent) / (GIZMO_SIZE * view.dpi)
		turn := linalg.quaternion_angle_axis(angle, gizmo.axis)
		transform.rot = turn * start.rot
		part_log_if_changed(stuff, thing, .Transform, transform)

	case .Scale:
		factor: f32 = 1
		axis := -1

		if gizmo.active == .Center {
			center, ok := to_screen(view, start.pos)
			if !ok do return
			factor =
				linalg.length(mouse - center) / max(linalg.length(gizmo.start_mouse - center), 1)
		} else {
			axis = axis_index(gizmo.active)
			hit, ok := closest_on_axis(start.pos, gizmo.axis, ro, rd)
			grabbed := linalg.dot(gizmo.start_hit - start.pos, gizmo.axis)
			if !ok || abs(grabbed) < 1e-4 do return
			factor = linalg.dot(hit - start.pos, gizmo.axis) / grabbed
		}

		edit, _ := ecs.get_part(stuff, thing, .Edit, game.Edit)
		edit.primitive = game.primitive_scale(gizmo.start_primitive, axis, max(factor, 0.01))
		part_log_if_changed(stuff, thing, .Edit, edit)
	}
}

@(private = "file")
gizmo_draw :: proc(view: View, gizmo: Gizmo, layout: Layout) {
	list := imgui.GetBackgroundDrawList()
	thickness := GIZMO_THICKNESS * view.dpi
	handle := GIZMO_HANDLE * view.dpi

	if gizmo.mode == .Rotate {
		for i in 0 ..< 3 {
			lit :=
				gizmo.active == axis_handle(i) ||
				(gizmo.active == .None && gizmo.hot == axis_handle(i))
			front := hex_to_u32(lit ? UI_TEXT : axis_color(i))
			back := hex_to_u32(axis_color(i), 0.25)

			prev := ring_point_at(layout, i, 0)
			for k in 1 ..= GIZMO_RING_SEGMENTS {
				p := ring_point_at(layout, i, k)
				a, a_ok := to_screen(view, prev)
				b, b_ok := to_screen(view, p)

				if a_ok && b_ok {
					col := is_front(view, layout, (prev + p) * 0.5) ? front : back
					imgui.DrawList_AddLine(list, a, b, col, thickness)
				}
				prev = p
			}
		}

		return
	}

	for i in 0 ..< 3 {
		if !layout.visible[i] do continue

		lit :=
			gizmo.active == axis_handle(i) ||
			(gizmo.active == .None && gizmo.hot == axis_handle(i))
		col := hex_to_u32(lit ? UI_TEXT : axis_color(i))
		tip := layout.tips[i]
		imgui.DrawList_AddLine(list, layout.center, tip, col, thickness)

		if gizmo.mode == .Translate {
			dir := linalg.normalize(tip - layout.center)
			side := Vec2{-dir.y, dir.x} * handle
			imgui.DrawList_AddTriangleFilled(
				list,
				tip + dir * handle * 2.5,
				tip + side,
				tip - side,
				col,
			)
		} else {
			imgui.DrawList_AddRectFilled(list, tip - handle, tip + handle, col)
		}
	}

	lit := gizmo.active == .Center || (gizmo.active == .None && gizmo.hot == .Center)
	imgui.DrawList_AddRectFilled(
		list,
		layout.center - handle,
		layout.center + handle,
		hex_to_u32(lit ? UI_TEXT : UI_ACCENT),
	)
}

@(private = "file")
ring_point_at :: proc(layout: Layout, axis, k: int) -> Vec3 {
	angle := f32(k) / GIZMO_RING_SEGMENTS * math.TAU
	u := layout.axes[(axis + 1) % 3]
	v := layout.axes[(axis + 2) % 3]
	return layout.pos + (u * math.cos(angle) + v * math.sin(angle)) * layout.length
}

@(private = "file")
is_front :: proc(view: View, layout: Layout, p: Vec3) -> bool {
	return linalg.dot(p - layout.pos, view.pos - layout.pos) >= 0
}

@(private = "file")
to_screen :: proc(view: View, p: Vec3) -> (Vec2, bool) {
	return game.camera_world_to_screen(view.camera, view.pos, p, view.resolution)
}

@(private = "file")
mouse_ray :: proc(view: View, mouse: Vec2) -> (ro, rd: Vec3) {
	return game.camera_screen_ray(view.camera, view.pos, mouse, view.resolution)
}

@(private = "file")
axis_handle :: proc(i: int) -> Gizmo_Handle {
	return Gizmo_Handle(int(Gizmo_Handle.X) + i)
}

@(private = "file")
axis_index :: proc(handle: Gizmo_Handle) -> int {
	return int(handle) - int(Gizmo_Handle.X)
}

@(private = "file")
axis_color :: proc(i: int) -> u32 {
	colors := [3]u32{GIZMO_X, GIZMO_Y, GIZMO_Z}
	return colors[i]
}
