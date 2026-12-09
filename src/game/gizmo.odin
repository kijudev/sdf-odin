package game

import "../../libs/ecs"
import imgui "../../libs/imgui"
import "core:math"
import "core:math/linalg"
import sdl "vendor:sdl3"

GIZMO_SIZE :: 90
GIZMO_GRAB :: 8
GIZMO_THICKNESS :: 2
GIZMO_HANDLE :: 5
GIZMO_RING_SEGMENTS :: 64

GIZMO_X :: 0xD06A6A
GIZMO_Y :: 0x7FB06F
GIZMO_Z :: 0x6A8ED0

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

	// Captured when a drag starts, every frame of the drag rebuilds from these.
	start_transform: Transform,
	start_shape:     Shape,
	start_patch:     Terrain_Patch,
	start_mouse:     Vec2,
	start_hit:       Vec3,
	axis:            Vec3,

	// Rotate only, the screen direction that turns the ring forward.
	tangent:         Vec2,
}

gizmo_system :: proc(stuff: Stuff) {
	ui := ecs.write_stash(stuff, .Ui, Ui)
	platform := ecs.write_stash(stuff, .Platform, Platform)
	g := &ui.gizmo

	for ev in platform.events {
		if ev.type != .KEY_DOWN || ev.key.repeat do continue

		#partial switch ev.key.scancode {
		case ._1:
			g.mode, g.active = .Translate, .None
		case ._2:
			g.mode, g.active = .Rotate, .None
		case ._3:
			g.mode, g.active = .Scale, .None
		case .L:
			g.local = !g.local
		}
	}

	thing := ui.selected
	if thing == {} || !ecs.is_alive(stuff, thing) || ecs.has(stuff, thing, .Camera) {
		g.hot, g.active = .None, .None
		return
	}

	transform, has_transform := ecs.get_part(stuff, thing, .Transform, Transform)
	primitive, has_primitive := ecs.get_part(stuff, thing, .Primitive, Primitive)
	patch, has_patch := ecs.get_part(stuff, thing, .Terrain_Patch, Terrain_Patch)
	if !has_transform || (g.mode == .Scale && !has_primitive && !has_patch) do return

	camera_query := ecs.query_make(stuff, {.Camera, .Transform}, {})
	if _, ok := ecs.query_iter(&camera_query); !ok do return
	camera := ecs.get_part(&camera_query, .Camera, Camera)

	width, height: i32
	sdl.GetWindowSize(platform.window, &width, &height)

	view := View {
		camera     = camera,
		pos        = ecs.get_part(&camera_query, .Transform, Transform).pos,
		resolution = {f32(width), f32(height)},
		dpi        = imgui.GetStyle().FontScaleDpi,
	}

	if g.active != .None && !imgui.IsMouseDown(.Left) do g.active = .None

	if g.active == .None {
		layout, visible := gizmo_layout(view, g^, transform)
		if !visible do return

		g.hot = .None
		if !imgui.GetIO().WantCaptureMouse && !camera.looking {
			g.hot, _ = gizmo_hit(view, g^, layout, imgui.GetMousePos())
		}

		for ev, i in platform.events {
			if ev.type != .MOUSE_BUTTON_DOWN || ev.button.button != sdl.BUTTON_LEFT do continue

			mouse := Vec2{ev.button.x, ev.button.y}
			handle, ring_point := gizmo_hit(view, g^, layout, mouse)
			if handle == .None do continue

			gizmo_begin(g, view, layout, handle, mouse, ring_point, transform, primitive.shape, patch)

			// So the click doesn't also select whatever is behind the handle.
			ordered_remove(&platform.events, i)
			break
		}
	} else {
		gizmo_drag(g, view, stuff, thing, imgui.GetMousePos())
		transform, _ = ecs.get_part(stuff, thing, .Transform, Transform)
	}

	if layout, visible := gizmo_layout(view, g^, transform); visible {
		gizmo_draw(view, g^, layout)
	}
}

// >------------------------------------------------------------------ Internals

@(private = "file")
View :: struct {
	camera:     Camera,
	pos:        Vec3,
	resolution: Vec2,
	dpi:        f32,
}

@(private = "file")
Layout :: struct {
	pos:     Vec3,
	center:  Vec2,

	// World length of an axis, so the gizmo keeps its size on screen.
	length:  f32,
	axes:    [3]Vec3,
	tips:    [3]Vec2,
	visible: [3]bool,
}

@(private = "file")
gizmo_layout :: proc(view: View, g: Gizmo, transform: Transform) -> (layout: Layout, ok: bool) {
	layout.pos = transform.pos
	layout.center = to_screen(view, transform.pos) or_return

	depth := linalg.dot(transform.pos - view.pos, camera_forward(view.camera))
	layout.length =
		GIZMO_SIZE * view.dpi * 2 * depth / (view.camera.focal_length * view.resolution.y)

	// Scale edits the shape, which only has local axes.
	local := g.local || g.mode == .Scale
	rot := quat_normalize_or_identity(transform.rot)

	for i in 0 ..< 3 {
		axis: Vec3
		axis[i] = 1
		layout.axes[i] = local ? linalg.quaternion128_mul_vector3(rot, axis) : axis

		tip, on_screen := to_screen(view, layout.pos + layout.axes[i] * layout.length)

		// An axis pointing at the camera is a dot, too small to aim at.
		short := linalg.length(tip - layout.center) < GIZMO_SIZE * view.dpi * 0.15
		layout.tips[i] = tip
		layout.visible[i] = on_screen && !short
	}

	return layout, true
}

@(private = "file")
gizmo_hit :: proc(
	view: View,
	g: Gizmo,
	layout: Layout,
	mouse: Vec2,
) -> (
	handle: Gizmo_Handle,
	ring_point: Vec3,
) {
	grab := GIZMO_GRAB * view.dpi
	best := grab

	if g.mode == .Rotate {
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
	g: ^Gizmo,
	view: View,
	layout: Layout,
	handle: Gizmo_Handle,
	mouse: Vec2,
	ring_point: Vec3,
	transform: Transform,
	shape: Shape,
	patch: Terrain_Patch,
) {
	g.active = handle
	g.start_transform = transform
	g.start_shape = shape
	g.start_patch = patch
	g.start_mouse = mouse
	if handle != .Center do g.axis = layout.axes[axis_index(handle)]

	ro, rd := mouse_ray(view, mouse)

	switch g.mode {
	case .Translate:
		if handle == .Center {
			g.start_hit, _ = ray_plane(ro, rd, layout.pos, camera_forward(view.camera))
		} else {
			g.start_hit, _ = closest_on_axis(layout.pos, g.axis, ro, rd)
		}

	case .Scale:
		if handle != .Center do g.start_hit, _ = closest_on_axis(layout.pos, g.axis, ro, rd)

	case .Rotate:
		radial := linalg.normalize(ring_point - layout.pos)
		ahead := ring_point + linalg.cross(g.axis, radial) * layout.length * 0.1

		a, _ := to_screen(view, ring_point)
		b, _ := to_screen(view, ahead)
		g.tangent = linalg.length(b - a) > 1e-3 ? linalg.normalize(b - a) : {1, 0}
	}
}

@(private = "file")
gizmo_drag :: proc(g: ^Gizmo, view: View, stuff: Stuff, thing: Thing, mouse: Vec2) {
	start := g.start_transform
	ro, rd := mouse_ray(view, mouse)

	switch g.mode {
	case .Translate:
		hit: Vec3
		ok: bool

		if g.active == .Center {
			hit, ok = ray_plane(ro, rd, start.pos, camera_forward(view.camera))
		} else {
			hit, ok = closest_on_axis(start.pos, g.axis, ro, rd)
		}

		if ok do ecs.write_part(stuff, thing, .Transform, Transform).pos = start.pos + hit - g.start_hit

	case .Rotate:
		angle := linalg.dot(mouse - g.start_mouse, g.tangent) / (GIZMO_SIZE * view.dpi)
		turn := linalg.quaternion_angle_axis(angle, g.axis)
		ecs.write_part(stuff, thing, .Transform, Transform).rot = turn * start.rot

	case .Scale:
		factor: f32 = 1
		axis := -1

		if g.active == .Center {
			center, ok := to_screen(view, start.pos)
			if !ok do return
			factor = linalg.length(mouse - center) / max(linalg.length(g.start_mouse - center), 1)
		} else {
			axis = axis_index(g.active)
			hit, ok := closest_on_axis(start.pos, g.axis, ro, rd)
			grabbed := linalg.dot(g.start_hit - start.pos, g.axis)
			if !ok || abs(grabbed) < 1e-4 do return
			factor = linalg.dot(hit - start.pos, g.axis) / grabbed
		}

		factor = max(factor, 0.01)

		if primitive := ecs.write_part(stuff, thing, .Primitive, Primitive); primitive != nil {
			primitive.shape = shape_scaled(g.start_shape, axis, factor)
		}

		if patch := ecs.write_part(stuff, thing, .Terrain_Patch, Terrain_Patch); patch != nil {
			patch^ = terrain_patch_scaled(g.start_patch, axis, factor)
		}
	}
}

@(private = "file")
gizmo_draw :: proc(view: View, g: Gizmo, layout: Layout) {
	list := imgui.GetBackgroundDrawList()
	thickness := GIZMO_THICKNESS * view.dpi
	handle := GIZMO_HANDLE * view.dpi

	if g.mode == .Rotate {
		for i in 0 ..< 3 {
			lit := g.active == axis_handle(i) || (g.active == .None && g.hot == axis_handle(i))
			front := color(lit ? UI_TEXT : axis_color(i))
			back := color(axis_color(i), 0.25)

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

		lit := g.active == axis_handle(i) || (g.active == .None && g.hot == axis_handle(i))
		col := color(lit ? UI_TEXT : axis_color(i))
		tip := layout.tips[i]
		imgui.DrawList_AddLine(list, layout.center, tip, col, thickness)

		if g.mode == .Translate {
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

	lit := g.active == .Center || (g.active == .None && g.hot == .Center)
	imgui.DrawList_AddRectFilled(
		list,
		layout.center - handle,
		layout.center + handle,
		color(lit ? UI_TEXT : UI_ACCENT),
	)
}

@(private = "file")
ring_point_at :: proc(layout: Layout, axis, k: int) -> Vec3 {
	angle := f32(k) / GIZMO_RING_SEGMENTS * math.TAU
	u := layout.axes[(axis + 1) % 3]
	v := layout.axes[(axis + 2) % 3]
	return layout.pos + (u * math.cos(angle) + v * math.sin(angle)) * layout.length
}

// The half of a ring facing the camera, the back half is drawn faint and can't be grabbed.
@(private = "file")
is_front :: proc(view: View, layout: Layout, p: Vec3) -> bool {
	return linalg.dot(p - layout.pos, view.pos - layout.pos) >= 0
}

@(private = "file")
to_screen :: proc(view: View, p: Vec3) -> (Vec2, bool) {
	return camera_world_to_screen(view.camera, view.pos, p, view.resolution)
}

@(private = "file")
mouse_ray :: proc(view: View, mouse: Vec2) -> (ro, rd: Vec3) {
	return camera_screen_ray(view.camera, view.pos, mouse, view.resolution)
}

// The point on the line through `origin` along `axis` closest to the ray.
@(private = "file")
closest_on_axis :: proc(origin, axis, ro, rd: Vec3) -> (Vec3, bool) {
	b := linalg.dot(axis, rd)
	denom := 1 - b * b
	if denom < 1e-4 do return {}, false

	w := origin - ro
	s := (b * linalg.dot(rd, w) - linalg.dot(axis, w)) / denom
	return origin + axis * s, true
}

@(private = "file")
ray_plane :: proc(ro, rd, origin, normal: Vec3) -> (Vec3, bool) {
	denom := linalg.dot(rd, normal)
	if abs(denom) < 1e-4 do return {}, false

	t := linalg.dot(origin - ro, normal) / denom
	if t <= 0 do return {}, false
	return ro + rd * t, true
}

@(private = "file")
segment_distance :: proc(p, a, b: Vec2) -> f32 {
	ab := b - a
	t := clamp(linalg.dot(p - a, ab) / max(linalg.dot(ab, ab), 1e-6), 0, 1)
	return linalg.length(p - (a + ab * t))
}

@(private = "file")
axis_handle :: proc(i: int) -> Gizmo_Handle {
	return Gizmo_Handle(int(Gizmo_Handle.X) + i)
}

@(private = "file")
axis_index :: proc(h: Gizmo_Handle) -> int {
	return int(h) - int(Gizmo_Handle.X)
}

@(private = "file")
axis_color :: proc(i: int) -> u32 {
	colors := [3]u32{GIZMO_X, GIZMO_Y, GIZMO_Z}
	return colors[i]
}

@(private = "file")
color :: proc(hex: u32, alpha: f32 = 1) -> u32 {
	c := rgb(hex)
	c.w = alpha
	return imgui.ColorConvertFloat4ToU32(c)
}
