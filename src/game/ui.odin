package game

import "../../libs/ecs"
import imgui "../../libs/imgui"
import imgui_sdl "../../libs/imgui/imgui_impl_sdl3"
import imgui_gpu "../../libs/imgui/imgui_impl_sdlgpu3"
import "core:fmt"
import "core:math"
import "core:math/linalg"
import "core:slice"
import sdl "vendor:sdl3"

// >------------------------------------------------------------------- Ui Stash

Ui :: struct {
	show_demo:      bool,
	wants_keyboard: bool,
	selected:       Thing,
	gizmo:          Gizmo,
}

ui_init :: proc(device: ^sdl.GPUDevice, window: ^sdl.Window) {
	imgui.CHECKVERSION()
	imgui.CreateContext()

	scale := sdl.GetDisplayContentScale(sdl.GetDisplayForWindow(window))
	ui_style(scale > 0 ? scale : 1)

	imgui_sdl.InitForSDLGPU(window)
	init_info := imgui_gpu.InitInfo {
		Device            = device,
		ColorTargetFormat = sdl.GetGPUSwapchainTextureFormat(device, window),
		MSAASamples       = ._1,
	}

	imgui_gpu.Init(&init_info)
}

ui_destroy :: proc() {
	imgui_gpu.Shutdown()
	imgui_sdl.Shutdown()
	imgui.DestroyContext()
}

// >---------------------------------------------------------------------- Style

UI_FONT :: #load("../../assets/fonts/DMMono-Medium.ttf")
UI_FONT_SIZE :: 15

UI_BG :: 0x161616
UI_RAISED :: 0x242424
UI_HOVER :: 0x323232
UI_BORDER :: 0x484848
UI_TEXT :: 0xE4E4E4
UI_GREY :: 0x888888
UI_ACTIVE :: 0x404040
UI_ACCENT :: 0xB4B4B4

ui_style :: proc(scale: f32) {
	font := imgui.MemAlloc(len(UI_FONT))
	copy(([^]byte)(font)[:len(UI_FONT)], UI_FONT)

	imgui.FontAtlas_AddFontFromMemoryTTF(
		imgui.GetIO().Fonts,
		font,
		i32(len(UI_FONT)),
		UI_FONT_SIZE,
	)

	imgui.StyleColorsDark()
	style := imgui.GetStyle()

	style.FontSizeBase = UI_FONT_SIZE
	style.WindowPadding = {12, 12}
	style.FramePadding = {8, 4}
	style.ItemSpacing = {8, 4}
	style.ItemInnerSpacing = {8, 4}
	style.IndentSpacing = 24
	style.ScrollbarSize = 12
	style.GrabMinSize = 12
	style.WindowTitleAlign = {0, 0.5}

	style.WindowRounding = 0
	style.ChildRounding = 0
	style.PopupRounding = 0
	style.FrameRounding = 0
	style.ScrollbarRounding = 0
	style.GrabRounding = 0
	style.TabRounding = 0
	style.TreeLinesRounding = 0

	style.WindowBorderSize = 2
	style.PopupBorderSize = 2
	style.ChildBorderSize = 1
	style.FrameBorderSize = 1
	style.TabBorderSize = 1
	style.SeparatorTextBorderSize = 2
	style.TreeLinesFlags = {.DrawLinesFull}
	style.TreeLinesSize = 1

	imgui.Style_ScaleAllSizes(style, scale)
	style.FontScaleDpi = scale

	ui_color(style, .Text, rgb(UI_TEXT))
	ui_color(style, .TextDisabled, rgb(UI_GREY))
	ui_color(style, .WindowBg, rgb(UI_BG))
	ui_color(style, .ChildBg, {0, 0, 0, 0})
	ui_color(style, .PopupBg, rgb(UI_BG))
	ui_color(style, .Border, rgb(UI_BORDER))
	ui_color(style, .BorderShadow, {0, 0, 0, 0})

	ui_color(style, .FrameBg, rgb(UI_RAISED))
	ui_color(style, .FrameBgHovered, rgb(UI_HOVER))
	ui_color(style, .FrameBgActive, rgb(UI_HOVER))

	ui_color(style, .TitleBg, rgb(UI_RAISED))
	ui_color(style, .TitleBgActive, rgb(UI_ACTIVE))
	ui_color(style, .TitleBgCollapsed, rgb(UI_RAISED))
	ui_color(style, .MenuBarBg, rgb(UI_RAISED))

	ui_color(style, .ScrollbarBg, rgb(UI_BG))
	ui_color(style, .ScrollbarGrab, rgb(UI_BORDER))
	ui_color(style, .ScrollbarGrabHovered, rgb(UI_ACCENT))
	ui_color(style, .ScrollbarGrabActive, rgb(UI_GREY))

	ui_color(style, .CheckMark, rgb(UI_ACCENT))
	ui_color(style, .SliderGrab, rgb(UI_ACCENT))
	ui_color(style, .SliderGrabActive, rgb(UI_GREY))

	ui_color(style, .Button, rgb(UI_RAISED))
	ui_color(style, .ButtonHovered, rgb(UI_HOVER))
	ui_color(style, .ButtonActive, rgb(UI_ACTIVE))

	ui_color(style, .Header, rgb(UI_RAISED))
	ui_color(style, .HeaderHovered, rgb(UI_HOVER))
	ui_color(style, .HeaderActive, rgb(UI_ACTIVE))

	ui_color(style, .Separator, rgb(UI_BORDER))
	ui_color(style, .SeparatorHovered, rgb(UI_ACCENT))
	ui_color(style, .SeparatorActive, rgb(UI_GREY))

	ui_color(style, .ResizeGrip, rgb(UI_BORDER))
	ui_color(style, .ResizeGripHovered, rgb(UI_ACCENT))
	ui_color(style, .ResizeGripActive, rgb(UI_GREY))

	ui_color(style, .Tab, rgb(UI_RAISED))
	ui_color(style, .TabHovered, rgb(UI_HOVER))
	ui_color(style, .TabSelected, rgb(UI_BG))
	ui_color(style, .TabSelectedOverline, rgb(UI_ACCENT))
	ui_color(style, .TabDimmed, rgb(UI_RAISED))
	ui_color(style, .TabDimmedSelected, rgb(UI_BG))
	ui_color(style, .TabDimmedSelectedOverline, rgb(UI_GREY))

	ui_color(style, .TreeLines, rgb(UI_BORDER))
	ui_color(style, .InputTextCursor, rgb(UI_TEXT))
	ui_color(style, .TextSelectedBg, rgb(UI_ACTIVE))
	ui_color(style, .TextLink, rgb(UI_ACCENT))
	ui_color(style, .NavCursor, rgb(UI_ACCENT))
	ui_color(style, .PlotLines, rgb(UI_ACCENT))
	ui_color(style, .PlotLinesHovered, rgb(UI_GREY))
	ui_color(style, .PlotHistogram, rgb(UI_ACCENT))
	ui_color(style, .PlotHistogramHovered, rgb(UI_GREY))
	ui_color(style, .TableHeaderBg, rgb(UI_RAISED))
	ui_color(style, .TableBorderStrong, rgb(UI_BORDER))
	ui_color(style, .TableBorderLight, rgb(UI_RAISED))
	ui_color(style, .ModalWindowDimBg, {0, 0, 0, 0.5})
}

@(private = "file")
ui_color :: proc(style: ^imgui.Style, col: imgui.Col, color: imgui.Vec4) {
	style.Colors[int(col)] = color
}

rgb :: proc(hex: u32) -> imgui.Vec4 {
	return {f32(hex >> 16 & 0xFF) / 255, f32(hex >> 8 & 0xFF) / 255, f32(hex & 0xFF) / 255, 1}
}

// >-------------------------------------------------------------------- Systems

// Feeds events to ImGui and drops the ones it captured.
ui_begin_system :: proc(stuff: Stuff) {
	ui := ecs.write_stash(stuff, .Ui, Ui)
	list := &ecs.write_stash(stuff, .Platform, Platform).events
	io := imgui.GetIO()

	kept := 0
	for &ev in list {
		imgui_sdl.ProcessEvent(&ev)

		#partial switch ev.type {
		case .MOUSE_MOTION, .MOUSE_BUTTON_DOWN, .MOUSE_BUTTON_UP, .MOUSE_WHEEL:
			if io.WantCaptureMouse do continue
		case .KEY_DOWN, .KEY_UP, .TEXT_INPUT:
			if io.WantCaptureKeyboard do continue
		}

		list[kept] = ev
		kept += 1
	}

	resize(list, kept)

	imgui_gpu.NewFrame()
	imgui_sdl.NewFrame()
	imgui.NewFrame()

	ui.wants_keyboard = io.WantCaptureKeyboard
}

ui_system :: proc(stuff: Stuff) {
	ui := ecs.write_stash(stuff, .Ui, Ui)

	imgui.SetNextWindowPos({10, 10}, .FirstUseEver)
	if imgui.Begin("Scene") {
		io := imgui.GetIO()
		imgui.Text("%.1f fps (%.2f ms)", f64(io.Framerate), f64(1000 / io.Framerate))
		imgui.Checkbox("Demo window", &ui.show_demo)

		if imgui.TreeNodeEx("Controls", {.SpanAvailWidth, .FramePadding}) {
			ui_controls(ui.gizmo)
			imgui.TreePop()
		}

		imgui.SeparatorText("Settings")
		settings := ecs.write_stash(stuff, .Settings, Settings)
		ui_inspect_section("Sky", &settings.sky, SKY_DEFAULT, inspect_sky)
		ui_inspect_section("March", &settings.march, MARCH_DEFAULT, inspect_march)

		imgui.SeparatorText("Things")
		if imgui.Button("New thing") {
			thing := ecs.spawn(stuff)
			ecs.set_later(
				stuff,
				thing,
				.Transform,
				Transform{pos = spawn_pos(stuff), rot = QUAT_IDENTITY},
			)
			ui.selected = thing
		}

		for thing in all_things(stuff) {
			label := fmt.ctprintf("%s###%d:%d", thing_label(stuff, thing), thing.idx, thing.gen)
			if !imgui.TreeNodeEx(label, {.SpanAvailWidth, .FramePadding}) do continue

			ui_inspect_parts(ui, stuff, thing)
			imgui.TreePop()
		}
	}
	imgui.End()

	if ui.selected != {} && ecs.is_alive(stuff, ui.selected) {
		open := true

		title := fmt.ctprintf("%s###selected", thing_label(stuff, ui.selected))

		imgui.SetNextWindowPos({320, 10}, .FirstUseEver)
		if imgui.Begin(title, &open) do ui_inspect_parts(ui, stuff, ui.selected)
		imgui.End()

		if !open do ui.selected = {}
	}

	if ui.show_demo do imgui.ShowDemoWindow(&ui.show_demo)
}

@(private = "file")
ui_controls :: proc(gizmo: Gizmo) {
	modes := [Gizmo_Mode]cstring {
		.Translate = "translate",
		.Rotate    = "rotate",
		.Scale     = "scale",
	}

	imgui.TextDisabled("Gizmo")
	imgui.SameLine()
	imgui.Text(
		"%s, %s",
		modes[gizmo.mode],
		gizmo.mode == .Scale || gizmo.local ? "local" : "world",
	)

	rows := [?][2]cstring {
		{"LMB", "Select, drag handle"},
		{"RMB", "Hold to look"},
		{"WASD", "Move"},
		{"Space/Ctrl", "Up, down"},
		{"Shift", "Move faster"},
		{"1", "Translate"},
		{"2", "Rotate"},
		{"3", "Scale"},
		{"L", "Local, world axes"},
		{"Center", "Free move, uniform scale"},
	}

	if !imgui.BeginTable("controls", 2, imgui.TableFlags_SizingFixedFit) do return

	for row in rows {
		imgui.TableNextColumn()
		imgui.TextDisabled("%s", row[0])
		imgui.TableNextColumn()
		imgui.TextUnformatted(row[1])
	}

	imgui.EndTable()
}

// Every thing with at least one part, in spawn order.
@(private = "file")
all_things :: proc(stuff: Stuff) -> []Thing {
	things := make([dynamic]Thing, context.temp_allocator)

	for kind in PART_KINDS {
		for thing in ecs.get_things(stuff, kind) {
			if !slice.contains(things[:], thing) do append(&things, thing)
		}
	}

	slice.sort_by(things[:], proc(a, b: Thing) -> bool {return a.idx < b.idx})
	return things[:]
}

@(private = "file")
thing_label :: proc(stuff: Stuff, thing: Thing) -> cstring {
	light, is_light := ecs.get_part(stuff, thing, .Light, Light)
	edit, is_edit := ecs.get_part(stuff, thing, .Edit, Edit)

	kind: cstring = "Thing"
	if ecs.has(stuff, thing, .Camera) do kind = "Camera"
	else if is_light do kind = light.kind == .Directional ? "Sun" : "Light"
	else if is_edit do kind = PRIMITIVE_NAMES[primitive_index(edit.primitive)]

	return fmt.ctprintf("%s #%d gen %d", kind, thing.idx, thing.gen)
}

@(private = "file")
ui_inspect_parts :: proc(ui: ^Ui, stuff: Stuff, thing: Thing) {
	ui_inspect_part(stuff, thing, .Transform, Transform, inspect_transform)
	ui_inspect_part(stuff, thing, .Camera, Camera, inspect_camera)
	ui_inspect_part(stuff, thing, .Edit, Edit, inspect_edit)
	ui_inspect_part(stuff, thing, .Light, Light, inspect_light)

	missing: bit_set[Kind]
	for kind in PART_KINDS do if !ecs.has(stuff, thing, kind) do missing += {kind}

	imgui.BeginDisabled(missing == {})
	if imgui.BeginCombo("##add_part", "Add part", {.NoArrowButton}) {
		for kind in missing {
			if imgui.Selectable(fmt.ctprintf("%v", kind)) do part_add_default(stuff, thing, kind)
		}

		imgui.EndCombo()
	}
	imgui.EndDisabled()

	// A second camera would never be drawn, only the first one is.
	imgui.BeginDisabled(ecs.has(stuff, thing, .Camera))
	if imgui.Button("Duplicate") do ui.selected = thing_duplicate(stuff, thing)
	imgui.EndDisabled()

	imgui.SameLine()
	if imgui.Button("Destroy") do ecs.kill_later(stuff, thing)
}

// Copies every part, the copy stays in the same place.
@(private = "file")
thing_duplicate :: proc(stuff: Stuff, thing: Thing) -> Thing {
	dup := ecs.spawn(stuff)

	if t, ok := ecs.get_part(stuff, thing, .Transform, Transform); ok do ecs.set_later(stuff, dup, .Transform, t)
	if e, ok := ecs.get_part(stuff, thing, .Edit, Edit); ok do ecs.set_later(stuff, dup, .Edit, e)
	if l, ok := ecs.get_part(stuff, thing, .Light, Light); ok do ecs.set_later(stuff, dup, .Light, l)

	return dup
}

// In front of the first camera, so a new thing is in view instead of around the camera.
@(private = "file")
spawn_pos :: proc(stuff: Stuff) -> Vec3 {
	query := ecs.query_make(stuff, {.Camera, .Transform}, {})
	if _, ok := ecs.query_iter(&query); !ok do return {}

	camera := ecs.get_part(&query, .Camera, Camera)
	return(
		ecs.get_part(&query, .Transform, Transform).pos +
		camera_forward(camera) * SPAWN_DISTANCE \
	)
}

@(private = "file")
SPAWN_DISTANCE :: 3

@(private = "file")
part_add_default :: proc(stuff: Stuff, thing: Thing, kind: Kind) {
	#partial switch kind {
	case .Transform:
		ecs.set_later(
			stuff,
			thing,
			.Transform,
			Transform{pos = spawn_pos(stuff), rot = QUAT_IDENTITY},
		)
	case .Camera:
		ecs.set_later(stuff, thing, .Camera, CAMERA_DEFAULT)
	case .Edit:
		ecs.set_later(stuff, thing, .Edit, EDIT_DEFAULT)
	case .Light:
		ecs.set_later(stuff, thing, .Light, LIGHT_DEFAULT)
	}
}

@(private = "file")
ui_inspect_section :: proc(label: cstring, value: ^$T, default: T, inspect: proc(_: ^T)) {
	imgui.PushID(label)
	defer imgui.PopID()

	x := imgui.GetCursorPosX() + imgui.GetContentRegionAvail().x
	open := imgui.TreeNodeEx(label, {.SpanAvailWidth, .FramePadding, .AllowOverlap})

	imgui.SameLine(x - imgui.CalcTextSize("Reset").x - 2 * imgui.GetStyle().FramePadding.x)
	if imgui.Button("Reset") do value^ = default

	if open {
		inspect(value)
		imgui.TreePop()
	}
}

@(private = "file")
ui_inspect_part :: proc(stuff: Stuff, thing: Thing, kind: Kind, $T: typeid, inspect: proc(_: ^T)) {
	part := ecs.write_part(stuff, thing, kind, T)
	if part == nil do return

	imgui.PushIDInt(i32(kind))
	defer imgui.PopID()

	x := imgui.GetCursorPosX() + imgui.GetContentRegionAvail().x
	open := imgui.TreeNodeEx(
		fmt.ctprintf("%v", kind),
		{.DefaultOpen, .SpanAvailWidth, .FramePadding, .AllowOverlap},
	)

	imgui.SameLine(x - imgui.CalcTextSize("Remove").x - 2 * imgui.GetStyle().FramePadding.x)
	if imgui.Button("Remove") do ecs.remove_later(stuff, thing, kind)

	if open {
		inspect(part)
		imgui.TreePop()
	}
}

// >----------------------------------------------------------------- Inspectors

@(private = "file")
inspect_transform :: proc(t: ^Transform) {
	drag3("pos", &t.pos)
	inspect_quat("rot", &t.rot)
}

@(private = "file")
inspect_camera :: proc(c: ^Camera) {
	drag("yaw", &c.yaw)
	slider("pitch", &c.pitch, -1.55, 1.55)
	slider("focal_length", &c.focal_length, 0.1, 5)
	drag("move_speed", &c.move_speed, 0)
	drag("fast_mult", &c.fast_mult, 1)
	slider("sensitivity", &c.sensitivity, 0, 0.02, "%.4f")
}

@(private = "file")
PRIMITIVE_NAMES := [?]cstring{"Sphere", "Box", "Torus", "Capsule", "Cylinder"}

@(private = "file")
primitive_index :: proc(primitive: Primitive) -> int {
	switch _ in primitive {
	case Sphere:
		return 0
	case Box:
		return 1
	case Torus:
		return 2
	case Capsule:
		return 3
	case Cylinder:
		return 4
	}

	return 0
}

@(private = "file")
inspect_edit :: proc(e: ^Edit) {
	defaults := [len(PRIMITIVE_NAMES)]Primitive {
		Sphere{0.5},
		Box{{0.5, 0.5, 0.5}},
		Torus{0.5, 0.15},
		Capsule{0.5, 0.25},
		Cylinder{0.5, 0.25},
	}

	index := primitive_index(e.primitive)
	if imgui.BeginCombo("primitive", PRIMITIVE_NAMES[index]) {
		for name, i in PRIMITIVE_NAMES {
			if imgui.Selectable(name, i == index) && i != index do e.primitive = defaults[i]
		}
		imgui.EndCombo()
	}

	imgui.Indent()
	switch &s in e.primitive {
	case Sphere:
		drag("radius", &s.radius, 0)
	case Box:
		drag3("half_extents", &s.half_extents, 0)
	case Torus:
		drag("major_radius", &s.major_radius, 0)
		drag("minor_radius", &s.minor_radius, 0)
	case Capsule:
		drag("half_height", &s.half_height, 0)
		drag("radius", &s.radius, 0)
	case Cylinder:
		drag("half_height", &s.half_height, 0)
		drag("radius", &s.radius, 0)
	}
	imgui.Unindent()

	if imgui.BeginCombo("op", fmt.ctprintf("%v", e.op)) {
		for op in Edit_Op {
			if imgui.Selectable(fmt.ctprintf("%v", op), op == e.op) do e.op = op
		}
		imgui.EndCombo()
	}

	slider("k", &e.k, 0, 1)
	imgui.DragInt("order", &e.order, 0.1)
	color("color", &e.color)
	slider("color_blend", &e.color_blend, 0, 1)
	slider("color_noise", &e.color_noise, 0, 1)
	drag("color_noise_scale", &e.color_noise_scale, 0)
	slider("color_hue", &e.color_hue, 0, 1)
	drag("normal_noise", &e.normal_noise, 0)
	drag("normal_noise_scale", &e.normal_noise_scale, 0)
	if imgui.BeginCombo("noise_space", fmt.ctprintf("%v", e.noise_space)) {
		for space in Noise_Space {
			if imgui.Selectable(fmt.ctprintf("%v", space), space == e.noise_space) do e.noise_space = space
		}
		imgui.EndCombo()
	}
	imgui.DragScalar("seed", .U32, &e.seed, 0.2)

	imgui.SeparatorText("Displacement")
	inspect_displacement(&e.displacement)

	imgui.SeparatorText("Repeat")
	inspect_repeat(e)
}

@(private = "file")
inspect_repeat :: proc(e: ^Edit) {
	r := &e.repeat
	imgui.DragInt3("count", &r.count, 0.05, 1, 64, "%d", {.ClampOnInput})
	drag3("spacing", &r.spacing, 0)

	// The spacing is pushed apart so copies don't overlap, show what it ends up as.
	_, spacing := repeat_grid(e^)
	if spacing != r.spacing do imgui.TextDisabled("used: %.3f %.3f %.3f", f64(spacing.x), f64(spacing.y), f64(spacing.z))

	slider("jitter", &r.jitter, 0, 0.9)
	slider("thin", &r.thin, 0, 1)
	slider("offset", &r.offset, 0, 1)
	drag("clump", &r.clump, 0)
}

@(private = "file")
inspect_displacement :: proc(d: ^Displacement) {
	if imgui.BeginCombo("kind", fmt.ctprintf("%v", d.kind)) {
		for kind in Displacement_Kind {
			if imgui.Selectable(fmt.ctprintf("%v", kind), kind == d.kind) do d.kind = kind
		}
		imgui.EndCombo()
	}

	if d.kind == .None do return

	drag("amount", &d.amount, 0)
	drag("scale", &d.scale, 0.001)
	slider("gain", &d.gain, 0, 1)
	imgui.SliderInt("octaves", &d.octaves, 1, 16)
	if d.kind == .Height do drag("falloff", &d.falloff, 0)
	slider("step", &d.step, 0.05, 1)
}

@(private = "file")
inspect_light :: proc(l: ^Light) {
	if imgui.BeginCombo("kind", fmt.ctprintf("%v", l.kind)) {
		for kind in Light_Kind {
			if imgui.Selectable(fmt.ctprintf("%v", kind), kind == l.kind) do l.kind = kind
		}
		imgui.EndCombo()
	}

	if l.kind == .Directional do drag3("dir", &l.dir)
	color("color", &l.color)
	slider("intensity", &l.intensity, 0, 10)
}

@(private = "file")
inspect_sky :: proc(s: ^Sky) {
	color("horizon", &s.horizon)
	color("zenith", &s.zenith)
	slider("fog_distance", &s.fog_distance, 1, 500)
	slider("ambient", &s.ambient, 0, 2)
	slider("sun_sharpness", &s.sun_sharpness, 10, 5000)
	slider("glow_strength", &s.glow_strength, 0, 1)
	slider("glow_sharpness", &s.glow_sharpness, 1, 64)
}

@(private = "file")
inspect_march :: proc(m: ^March) {
	imgui.SliderInt("max_steps", &m.max_steps, 1, 1024)
	slider("max_dist", &m.max_dist, 1, 500)
	slider("surf_eps", &m.surf_eps, 0.0001, 0.01, "%.4f")
	imgui.SliderInt("shadow_steps", &m.shadow_steps, 1, 512)
	slider("shadow_k", &m.shadow_k, 1, 64)
	slider("shadow_lod", &m.shadow_lod, 1, 16)
	slider("normal_eps", &m.normal_eps, 0.0001, 0.01, "%.4f")
	slider("lod_pixels", &m.lod_pixels, 0.25, 8)
	imgui.SliderInt("normal_octaves", &m.normal_octaves, 0, 8)
}

// >------------------------------------------------------------------ Internals

@(private = "file")
DRAG_SPEED :: 0.01

@(private = "file")
slider :: proc(label: cstring, v: ^f32, lo, hi: f32, format: cstring = "%.3f") {
	imgui.SliderFloat(label, v, lo, hi, format, {.ClampOnInput})
}

@(private = "file")
drag :: proc(label: cstring, v: ^f32, lo := min(f32), hi := max(f32)) {
	imgui.DragFloat(label, v, DRAG_SPEED, lo, hi, "%.3f", {.ClampOnInput})
}

@(private = "file")
drag3 :: proc(label: cstring, v: ^Vec3, lo := min(f32), hi := max(f32)) {
	imgui.DragFloat3(label, v, DRAG_SPEED, lo, hi, "%.3f", {.ClampOnInput})
}

@(private = "file")
color :: proc(label: cstring, c: ^Color) {
	imgui.ColorEdit3(label, (^[3]f32)(c), {.Float})
}

// Edited as XYZ Euler angles in degrees. Near +-90 on Y the other two can jump, the
// rotation itself stays continuous.
@(private = "file")
inspect_quat :: proc(label: cstring, q: ^Quat) {
	x, y, z := linalg.euler_angles_xyz_from_quaternion(q^)
	degrees := [3]f32{math.to_degrees(x), math.to_degrees(y), math.to_degrees(z)}

	if !imgui.DragFloat3(label, &degrees, 0.5, 0, 0, "%.1f°") do return

	q^ = linalg.quaternion_from_euler_angles(
		math.to_radians(degrees.x),
		math.to_radians(degrees.y),
		math.to_radians(degrees.z),
		.XYZ,
	)
}
