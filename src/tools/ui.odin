package tools

import "../../libs/ecs"
import imgui "../../libs/imgui"
import imgui_sdl "../../libs/imgui/imgui_impl_sdl3"
import imgui_gpu "../../libs/imgui/imgui_impl_sdlgpu3"
import "../game"
import "../schema"
import "core:fmt"
import "core:reflect"
import sdl "vendor:sdl3"

// >------------------------------------------------------------------- Ui Stash

Ui :: struct {
	show_demo:       bool,
	show_wireframes: bool,
	wireframe_color: [4]f32,
	selected:        Thing,
	gizmo:           Gizmo,
	clipboard:       Maybe(Scratch),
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

	ui_color(style, .Text, hex_to_rgb(UI_TEXT))
	ui_color(style, .TextDisabled, hex_to_rgb(UI_GREY))
	ui_color(style, .WindowBg, hex_to_rgb(UI_BG))
	ui_color(style, .ChildBg, {0, 0, 0, 0})
	ui_color(style, .PopupBg, hex_to_rgb(UI_BG))
	ui_color(style, .Border, hex_to_rgb(UI_BORDER))
	ui_color(style, .BorderShadow, {0, 0, 0, 0})

	ui_color(style, .FrameBg, hex_to_rgb(UI_RAISED))
	ui_color(style, .FrameBgHovered, hex_to_rgb(UI_HOVER))
	ui_color(style, .FrameBgActive, hex_to_rgb(UI_HOVER))

	ui_color(style, .TitleBg, hex_to_rgb(UI_RAISED))
	ui_color(style, .TitleBgActive, hex_to_rgb(UI_ACTIVE))
	ui_color(style, .TitleBgCollapsed, hex_to_rgb(UI_RAISED))
	ui_color(style, .MenuBarBg, hex_to_rgb(UI_RAISED))

	ui_color(style, .ScrollbarBg, hex_to_rgb(UI_BG))
	ui_color(style, .ScrollbarGrab, hex_to_rgb(UI_BORDER))
	ui_color(style, .ScrollbarGrabHovered, hex_to_rgb(UI_ACCENT))
	ui_color(style, .ScrollbarGrabActive, hex_to_rgb(UI_GREY))

	ui_color(style, .CheckMark, hex_to_rgb(UI_ACCENT))
	ui_color(style, .SliderGrab, hex_to_rgb(UI_ACCENT))
	ui_color(style, .SliderGrabActive, hex_to_rgb(UI_GREY))

	ui_color(style, .Button, hex_to_rgb(UI_RAISED))
	ui_color(style, .ButtonHovered, hex_to_rgb(UI_HOVER))
	ui_color(style, .ButtonActive, hex_to_rgb(UI_ACTIVE))

	ui_color(style, .Header, hex_to_rgb(UI_RAISED))
	ui_color(style, .HeaderHovered, hex_to_rgb(UI_HOVER))
	ui_color(style, .HeaderActive, hex_to_rgb(UI_ACTIVE))

	ui_color(style, .Separator, hex_to_rgb(UI_BORDER))
	ui_color(style, .SeparatorHovered, hex_to_rgb(UI_ACCENT))
	ui_color(style, .SeparatorActive, hex_to_rgb(UI_GREY))

	ui_color(style, .ResizeGrip, hex_to_rgb(UI_BORDER))
	ui_color(style, .ResizeGripHovered, hex_to_rgb(UI_ACCENT))
	ui_color(style, .ResizeGripActive, hex_to_rgb(UI_GREY))

	ui_color(style, .Tab, hex_to_rgb(UI_RAISED))
	ui_color(style, .TabHovered, hex_to_rgb(UI_HOVER))
	ui_color(style, .TabSelected, hex_to_rgb(UI_BG))
	ui_color(style, .TabSelectedOverline, hex_to_rgb(UI_ACCENT))
	ui_color(style, .TabDimmed, hex_to_rgb(UI_RAISED))
	ui_color(style, .TabDimmedSelected, hex_to_rgb(UI_BG))
	ui_color(style, .TabDimmedSelectedOverline, hex_to_rgb(UI_GREY))

	ui_color(style, .TreeLines, hex_to_rgb(UI_BORDER))
	ui_color(style, .InputTextCursor, hex_to_rgb(UI_TEXT))
	ui_color(style, .TextSelectedBg, hex_to_rgb(UI_ACTIVE))
	ui_color(style, .TextLink, hex_to_rgb(UI_ACCENT))
	ui_color(style, .NavCursor, hex_to_rgb(UI_ACCENT))
	ui_color(style, .PlotLines, hex_to_rgb(UI_ACCENT))
	ui_color(style, .PlotLinesHovered, hex_to_rgb(UI_GREY))
	ui_color(style, .PlotHistogram, hex_to_rgb(UI_ACCENT))
	ui_color(style, .PlotHistogramHovered, hex_to_rgb(UI_GREY))
	ui_color(style, .TableHeaderBg, hex_to_rgb(UI_RAISED))
	ui_color(style, .TableBorderStrong, hex_to_rgb(UI_BORDER))
	ui_color(style, .TableBorderLight, hex_to_rgb(UI_RAISED))
	ui_color(style, .ModalWindowDimBg, {0, 0, 0, 0.5})
}

@(private = "file")
ui_color :: proc(style: ^imgui.Style, col: imgui.Col, color: imgui.Vec4) {
	style.Colors[int(col)] = color
}

// >-------------------------------------------------------------------- Systems

system_ui_begin :: proc(stuff: Stuff) {
	platform := ecs.write_stash(stuff, .Platform, game.Platform)
	list := &platform.events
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

	platform.keyboard_captured = io.WantCaptureKeyboard
}

system_ui :: proc(stuff: Stuff) {
	ui := ecs.write_stash(stuff, .Ui, Ui)

	imgui.SetNextWindowPos({10, 10}, .FirstUseEver)
	if imgui.Begin("Scene") {
		io := imgui.GetIO()
		imgui.Text("%.1f fps (%.2f ms)", f64(io.Framerate), f64(1000 / io.Framerate))
		imgui.Checkbox("Demo window", &ui.show_demo)
		imgui.Checkbox("Wireframes", &ui.show_wireframes)
		imgui.SameLine()
		imgui.ColorEdit4("##wireframe_color", &ui.wireframe_color, {.NoInputs, .AlphaBar, .AlphaPreviewHalf})

		if imgui.TreeNodeEx("Controls", {.SpanAvailWidth, .FramePadding}) {
			ui_controls(ui.gizmo)
			imgui.TreePop()
		}

		imgui.SeparatorText("Settings")
		settings := ecs.get_stash(stuff, .Settings, game.Settings)
		ui_inspect_section("Sky", &settings.sky, game.SKY_DEFAULT)
		ui_inspect_section("March", &settings.march, game.MARCH_DEFAULT)
		stash_log_if_changed(stuff, .Settings, settings)

		imgui.SeparatorText("History")
		ui_history(stuff)

		imgui.SeparatorText("Things")
		if imgui.Button("New thing") do ui.selected = thing_spawn(stuff)

		things := ecs.iter_alive(stuff)
		for thing in ecs.iter(&things) {
			label := fmt.ctprintf("%s###%d:%d", thing_label(stuff, thing), thing.idx, thing.gen)
			if !imgui.TreeNodeEx(label, {.SpanAvailWidth, .FramePadding}) do continue

			imgui.BeginGroup()
			ui_inspect_parts(ui, stuff, thing)
			imgui.EndGroup()
			if imgui.IsItemActive() do ui.selected = thing

			imgui.TreePop()
		}
	}
	imgui.End()

	if ecs.is_alive(stuff, ui.selected) {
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
ui_history :: proc(stuff: Stuff) {
	history := ecs.write_stash(stuff, .History, History)
	applied_count := ecs.history_count_undo(history)
	total_count := applied_count + ecs.history_count_redo(history)

	imgui.BeginDisabled(applied_count == 0)
	if imgui.Button("Undo") do history_undo(stuff)
	imgui.EndDisabled()

	imgui.SameLine()
	imgui.BeginDisabled(applied_count == total_count)
	if imgui.Button("Redo") do history_redo(stuff)
	imgui.EndDisabled()

	if imgui.BeginChild("history", {0, 160}, {.Borders}) {
		if imgui.Selectable("Initial", applied_count == 0) do history_jump(stuff, 0)

		for i in 0 ..< total_count {
			undone := i >= applied_count
			if undone do imgui.PushStyleColorImVec4(.Text, imgui.GetStyleColorVec4(.TextDisabled)^)

			label := fmt.ctprintf("%s##%d", ecs.history_label(history, i), i)
			if imgui.Selectable(label, applied_count == i + 1) do history_jump(stuff, i + 1)

			if undone do imgui.PopStyleColor()
		}
	}

	imgui.EndChild()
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
		{"Space/Shift", "Up, down"},
		{"Alt", "Move faster"},
		{"1", "Translate"},
		{"2", "Rotate"},
		{"3", "Scale"},
		{"L", "Local, world axes"},
		{"Center", "Free move, uniform scale"},
		{"Arrows", "Move selected"},
		{"Ctrl+C/V", "Copy, paste"},
		{"Ctrl+D", "Duplicate"},
		{"Ctrl+N", "New thing"},
		{"Ctrl+Z", "Undo"},
		{"Ctrl+Y", "Redo"},
		{"Delete/Backspace", "Destroy selected"},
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

@(private = "file")
thing_label :: proc(stuff: Stuff, thing: Thing) -> cstring {
	light, is_light := ecs.get_part(stuff, thing, .Light, game.Light)
	edit, is_edit := ecs.get_part(stuff, thing, .Edit, game.Edit)

	kind: cstring = "Thing"
	if ecs.has_part(stuff, thing, .Camera) do kind = "Camera"
	else if is_light do kind = light.kind == .Directional ? "Sun" : "Light"
	else if is_edit do kind = PRIMITIVE_NAMES[primitive_index(edit.primitive)]

	return fmt.ctprintf("%s #%d gen %d", kind, thing.idx, thing.gen)
}

@(private = "file")
ui_inspect_parts :: proc(ui: ^Ui, stuff: Stuff, thing: Thing) {
	ui_inspect_part(stuff, thing, .Transform, game.Transform)
	ui_inspect_part(stuff, thing, .Camera, game.Camera)
	ui_inspect_part(stuff, thing, .Edit, game.Edit, inspect_edit)
	ui_inspect_part(stuff, thing, .Light, game.Light)

	editable := can_edit(stuff, thing)
	missing := schema.PART_KINDS - ecs.get_part_kinds(stuff, thing)

	imgui.BeginDisabled(missing == {} || !editable)
	if imgui.BeginCombo("##add_part", "Add part", {.NoArrowButton}) {
		for kind in missing {
			if imgui.Selectable(fmt.ctprintf("%v", kind)) do part_add_default(stuff, thing, kind)
		}

		imgui.EndCombo()
	}
	imgui.EndDisabled()

	imgui.BeginDisabled(!editable)
	if imgui.Button("Duplicate") do ui.selected = thing_duplicate(stuff, thing)
	imgui.SameLine()

	if imgui.Button("Destroy") do thing_destroy(stuff, thing)
	imgui.EndDisabled()
}

spawn_pos :: proc(stuff: Stuff) -> Vec3 {
	camera, pos, ok := game.camera_first(stuff)
	if !ok do return {}

	return pos + game.camera_forward(camera) * 3
}

@(private = "file")
ui_inspect_section :: proc(label: cstring, value: ^$T, default: T) {
	imgui.PushID(label)
	defer imgui.PopID()

	x := imgui.GetCursorPosX() + imgui.GetContentRegionAvail().x
	open := imgui.TreeNodeEx(label, {.SpanAvailWidth, .FramePadding, .AllowOverlap})

	imgui.SameLine(x - imgui.CalcTextSize("Reset").x - 2 * imgui.GetStyle().FramePadding.x)
	if imgui.Button("Reset") do value^ = default

	if open {
		inspect_any(value^)
		imgui.TreePop()
	}
}

@(private = "file")
ui_inspect_part :: proc(stuff: Stuff, thing: Thing, kind: Kind, $T: typeid, inspect: proc(_: ^T) = nil) {
	part, ok := ecs.get_part(stuff, thing, kind, T)
	if !ok do return

	imgui.PushIDInt(i32(kind))
	defer imgui.PopID()

	x := imgui.GetCursorPosX() + imgui.GetContentRegionAvail().x
	open := imgui.TreeNodeEx(
		fmt.ctprintf("%v", kind),
		{.DefaultOpen, .SpanAvailWidth, .FramePadding, .AllowOverlap},
	)

	editable := can_edit(stuff, thing)
	imgui.SameLine(x - imgui.CalcTextSize("Remove").x - 2 * imgui.GetStyle().FramePadding.x)
	imgui.BeginDisabled(!editable)
	remove := imgui.Button("Remove")
	imgui.EndDisabled()

	if open {
		if inspect != nil do inspect(&part)
		else do inspect_any(part)
		imgui.TreePop()
	}

	if editable do part_log_if_changed(stuff, thing, kind, part)
	else do ecs.set_part(stuff, thing, kind, part)

	if remove do part_remove(stuff, thing, kind)
}

// >----------------------------------------------------------------- Inspectors

@(private = "file")
PRIMITIVE_NAMES := [?]cstring{"Sphere", "Box", "Torus", "Capsule", "Cylinder"}

@(private = "file")
primitive_index :: proc(primitive: game.Primitive) -> int {
	switch _ in primitive {
	case game.Sphere:
		return 0
	case game.Box:
		return 1
	case game.Torus:
		return 2
	case game.Capsule:
		return 3
	case game.Cylinder:
		return 4
	}

	return 0
}

@(private = "file")
inspect_edit :: proc(e: ^game.Edit) {
	defaults := [?]game.Primitive {
		game.Sphere{0.5},
		game.Box{{0.5, 0.5, 0.5}},
		game.Torus{0.5, 0.15},
		game.Capsule{0.5, 0.25},
		game.Cylinder{0.5, 0.25},
	}

	index := primitive_index(e.primitive)
	if imgui.BeginCombo("primitive", PRIMITIVE_NAMES[index]) {
		for name, i in PRIMITIVE_NAMES {
			if imgui.Selectable(name, i == index) && i != index do e.primitive = defaults[i]
		}
		imgui.EndCombo()
	}

	// A union keeps its variant at its start.
	imgui.Indent()
	inspect_any(any{&e.primitive, reflect.union_variant_typeid(e.primitive)})
	imgui.Unindent()

	inspect_any(e^)

	_, spacing := game.repeat_grid(e^)
	if spacing != e.repeat.spacing do imgui.TextDisabled("used: %.3f %.3f %.3f", f64(spacing.x), f64(spacing.y), f64(spacing.z))

	if e.op == .Paint {
		imgui.SeparatorText("paint")
		imgui.PushID("paint")
		inspect_any(e.paint)
		imgui.PopID()
	}
}
