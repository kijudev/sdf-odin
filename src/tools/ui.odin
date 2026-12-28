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
	show_outliner:   bool,
	show_inspector:  bool,
	show_history:    bool,
	show_settings:   bool,
	show_demo:       bool,
	show_wireframes: bool,
	reset_layout:    bool,
	wireframe_color: [4]f32,
	selected:        Thing,
	gizmo:           Gizmo,
	clipboard:       Maybe(Scratch),
}

ui_init :: proc(device: ^sdl.GPUDevice, window: ^sdl.Window) {
	imgui.CHECKVERSION()
	imgui.CreateContext()
	imgui.GetIO().ConfigFlags += {.DockingEnable}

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
	style.WindowPadding = {16, 14}
	style.FramePadding = {8, 5}
	style.ItemSpacing = {10, 6}
	style.ItemInnerSpacing = {6, 4}
	style.IndentSpacing = 14
	style.ScrollbarSize = 8
	style.GrabMinSize = 8
	style.SelectableTextAlign = {0, 0.5}
	style.SeparatorTextPadding = {0, 10}
	style.WindowMenuButtonPosition = .None

	// Space and type set things apart, not lines and rounded boxes.
	style.ScrollbarRounding = 0
	style.TabRounding = 0
	style.WindowBorderSize = 0
	style.ChildBorderSize = 0
	style.TabBarBorderSize = 0
	style.TabBarOverlineSize = 0
	style.SeparatorTextBorderSize = 0
	style.DockingSeparatorSize = 1

	imgui.Style_ScaleAllSizes(style, scale)
	style.FontScaleDpi = scale

	// Tabs match the panel, so a docked window's title reads as its heading.
	colors := [?]struct {
		col: imgui.Col,
		hex: u32,
	} {
		{.Text, UI_TEXT},
		{.TextDisabled, UI_GREY},
		{.WindowBg, UI_BG},
		{.PopupBg, UI_BG},
		{.MenuBarBg, UI_BG},
		{.TitleBg, UI_BG},
		{.TitleBgActive, UI_BG},
		{.TitleBgCollapsed, UI_BG},
		{.Tab, UI_BG},
		{.TabSelected, UI_BG},
		{.TabDimmed, UI_BG},
		{.TabDimmedSelected, UI_BG},
		{.FrameBg, UI_RAISED},
		{.Button, UI_RAISED},
		{.Header, UI_RAISED},
		{.Separator, UI_RAISED},
		{.TabHovered, UI_RAISED},
		{.FrameBgHovered, UI_HOVER},
		{.ButtonHovered, UI_HOVER},
		{.HeaderHovered, UI_HOVER},
		{.ScrollbarGrab, UI_HOVER},
		{.FrameBgActive, UI_ACTIVE},
		{.ButtonActive, UI_ACTIVE},
		{.HeaderActive, UI_ACTIVE},
		{.ScrollbarGrabHovered, UI_ACTIVE},
		{.TextSelectedBg, UI_ACTIVE},
		{.Border, UI_BORDER},
		{.SliderGrab, UI_BORDER},
		{.SeparatorHovered, UI_BORDER},
		{.ScrollbarGrabActive, UI_GREY},
		{.SeparatorActive, UI_GREY},
		{.CheckMark, UI_TEXT},
		{.SliderGrabActive, UI_ACCENT},
		{.NavCursor, UI_ACCENT},
	}
	for c in colors do style.Colors[int(c.col)] = hex_to_rgb(c.hex)

	clear := [?]imgui.Col {
		.ChildBg,
		.ScrollbarBg,
		.ResizeGrip,
		.ResizeGripHovered,
		.ResizeGripActive,
		.TabSelectedOverline,
		.TabDimmedSelectedOverline,
	}
	for col in clear do style.Colors[int(col)] = {}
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

	ui_menu_bar(stuff, ui)
	ui_dockspace(ui)

	if ui.show_outliner do ui_outliner(stuff, ui)
	if ui.show_inspector do ui_inspector(stuff, ui)
	if ui.show_history do ui_history(stuff, ui)
	if ui.show_settings do ui_settings(stuff, ui)
	if ui.show_demo do imgui.ShowDemoWindow(&ui.show_demo)
}

// >--------------------------------------------------------------------- Layout

@(private = "file")
ui_menu_bar :: proc(stuff: Stuff, ui: ^Ui) {
	imgui.PushStyleVarImVec2(.FramePadding, UI_MENU_PADDING * imgui.GetStyle().FontScaleDpi)
	open := imgui.BeginMainMenuBar()
	imgui.PopStyleVar()
	if !open do return

	if imgui.BeginMenu("Edit") {
		history := ecs.write_stash(stuff, .History, History)
		applied_count := ecs.history_count_undo(history)
		redo_count := ecs.history_count_redo(history)
		editable := can_edit(stuff, ui.selected)

		if imgui.MenuItem("Undo", "Ctrl+Z", false, applied_count > 0) do history_undo(stuff)
		if imgui.MenuItem("Redo", "Ctrl+Y", false, redo_count > 0) do history_redo(stuff)
		imgui.Separator()
		if imgui.MenuItem("New thing", "Ctrl+N") do ui.selected = thing_spawn(stuff)
		if imgui.MenuItem("Duplicate", "Ctrl+D", false, editable) do ui.selected = thing_duplicate(stuff, ui.selected)
		if imgui.MenuItem("Delete", "Del", false, editable) do thing_destroy(stuff, ui.selected)
		imgui.EndMenu()
	}

	if imgui.BeginMenu("View") {
		imgui.MenuItemBoolPtr(UI_OUTLINER, nil, &ui.show_outliner)
		imgui.MenuItemBoolPtr(UI_INSPECTOR, nil, &ui.show_inspector)
		imgui.MenuItemBoolPtr(UI_HISTORY, nil, &ui.show_history)
		imgui.MenuItemBoolPtr(UI_SETTINGS, nil, &ui.show_settings)
		imgui.Separator()
		imgui.MenuItemBoolPtr("Wireframes", nil, &ui.show_wireframes)
		imgui.Separator()
		if imgui.MenuItem("Reset layout") do ui.reset_layout = true
		imgui.MenuItemBoolPtr("ImGui demo", nil, &ui.show_demo)
		imgui.EndMenu()
	}

	if imgui.BeginMenu("Shortcuts") {
		ui_shortcuts()
		imgui.EndMenu()
	}

	imgui.Dummy({imgui.GetStyle().ItemSpacing.x, 0})
	imgui.SameLine()
	ui_gizmo_modes(&ui.gizmo)

	io := imgui.GetIO()
	fps := fmt.ctprintf("%.0f fps", f64(io.Framerate))
	imgui.SameLine(imgui.GetWindowWidth() - imgui.CalcTextSize(fps).x - imgui.GetStyle().WindowPadding.x)
	imgui.TextDisabled("%s", fps)

	imgui.EndMainMenuBar()
}

@(private = "file")
ui_gizmo_modes :: proc(gizmo: ^Gizmo) {
	modes := [Gizmo_Mode][2]cstring {
		.Translate = {"Move", "1"},
		.Rotate    = {"Rotate", "2"},
		.Scale     = {"Scale", "3"},
	}

	for names, mode in modes {
		if imgui.MenuItem(names[0], nil, gizmo.mode == mode) do gizmo.mode, gizmo.active = mode, .None
		imgui.SetItemTooltip("%s", names[1])
	}

	imgui.BeginDisabled(gizmo.mode == .Scale)
	if imgui.MenuItem(gizmo.local || gizmo.mode == .Scale ? "Local" : "World") do gizmo.local = !gizmo.local
	imgui.SetItemTooltip("L")
	imgui.EndDisabled()
}

/*
Panels dock around a see-through center, so the scene stays clickable between them. The layout
is built once and then lives in imgui.ini.
*/
@(private = "file")
ui_dockspace :: proc(ui: ^Ui) {
	viewport := imgui.GetMainViewport()
	id := imgui.GetID("dockspace")

	if ui.reset_layout || imgui.DockBuilderGetNode(id) == nil {
		ui.reset_layout = false
		ui_layout(id, viewport.WorkSize)
	}

	imgui.DockSpaceOverViewport(id, viewport, {.PassthruCentralNode, .NoDockingOverCentralNode})
}

@(private = "file")
ui_layout :: proc(id: imgui.ID, size: imgui.Vec2) {
	// ImGuiDockNodeFlags_DockSpace is private, the bindings leave it out.
	DOCKSPACE :: transmute(imgui.DockNodeFlags)i32(1 << 10)

	imgui.DockBuilderRemoveNode(id)
	imgui.DockBuilderAddNode(id, DOCKSPACE)
	imgui.DockBuilderSetNodeSize(id, size)

	center := id
	left := imgui.DockBuilderSplitNode(center, .Left, 0.2, nil, &center)
	right := imgui.DockBuilderSplitNode(center, .Right, 0.25, nil, &center)
	history := imgui.DockBuilderSplitNode(left, .Down, 0.35, nil, &left)
	settings := imgui.DockBuilderSplitNode(right, .Down, 0.4, nil, &right)

	imgui.DockBuilderDockWindow(UI_OUTLINER, left)
	imgui.DockBuilderDockWindow(UI_HISTORY, history)
	imgui.DockBuilderDockWindow(UI_INSPECTOR, right)
	imgui.DockBuilderDockWindow(UI_SETTINGS, settings)
	imgui.DockBuilderFinish(id)
}

// >--------------------------------------------------------------------- Panels

@(private = "file")
ui_outliner :: proc(stuff: Stuff, ui: ^Ui) {
	defer imgui.End()
	if !imgui.Begin(UI_OUTLINER, &ui.show_outliner) do return

	if ui_text_button("+ New thing") do ui.selected = thing_spawn(stuff)
	imgui.Spacing()

	duplicate, destroy: Thing
	things := ecs.iter_alive(stuff)
	for thing in ecs.iter(&things) {
		label := fmt.ctprintf("%s###%d:%d", thing_label(stuff, thing), thing.idx, thing.gen)
		if imgui.Selectable(label, thing == ui.selected, {.AllowOverlap}, {0, imgui.GetFrameHeight()}) do ui.selected = thing

		if imgui.BeginPopupContextItem() {
			ui.selected = thing
			editable := can_edit(stuff, thing)
			if imgui.MenuItem("Duplicate", "Ctrl+D", false, editable) do duplicate = thing
			if imgui.MenuItem("Delete", "Del", false, editable) do destroy = thing
			imgui.EndPopup()
		}

		if edit, ok := ecs.get_part(stuff, thing, .Edit, game.Edit); ok {
			op := fmt.ctprintf("%v", edit.op)
			imgui.SameLine(imgui.GetWindowWidth() - imgui.CalcTextSize(op).x - imgui.GetStyle().WindowPadding.x)
			imgui.AlignTextToFramePadding()
			imgui.TextDisabled("%s", op)
		}
	}

	if duplicate != {} do ui.selected = thing_duplicate(stuff, duplicate)
	if destroy != {} do thing_destroy(stuff, destroy)
}

@(private = "file")
ui_inspector :: proc(stuff: Stuff, ui: ^Ui) {
	defer imgui.End()
	if !imgui.Begin(UI_INSPECTOR, &ui.show_inspector) do return

	if !ecs.is_alive(stuff, ui.selected) {
		imgui.TextDisabled("Nothing selected")
		return
	}

	imgui.PushFontFloat(nil, UI_FONT_SIZE * UI_HEADING_SCALE)
	imgui.TextUnformatted(thing_label(stuff, ui.selected))
	imgui.PopFont()
	imgui.Spacing()

	ui_inspect_parts(ui, stuff, ui.selected)
}

@(private = "file")
ui_settings :: proc(stuff: Stuff, ui: ^Ui) {
	defer imgui.End()
	if !imgui.Begin(UI_SETTINGS, &ui.show_settings) do return

	imgui.Checkbox("Wireframes", &ui.show_wireframes)
	imgui.SameLine()
	imgui.ColorEdit4("##wireframe_color", &ui.wireframe_color, {.NoInputs, .AlphaBar, .AlphaPreviewHalf})

	settings := ecs.get_stash(stuff, .Settings, game.Settings)
	ui_inspect_section("Sky", &settings.sky, game.SKY_DEFAULT)
	ui_inspect_section("March", &settings.march, game.MARCH_DEFAULT)
	stash_log_if_changed(stuff, .Settings, settings)
}

@(private = "file")
ui_history :: proc(stuff: Stuff, ui: ^Ui) {
	defer imgui.End()
	if !imgui.Begin(UI_HISTORY, &ui.show_history) do return

	history := ecs.write_stash(stuff, .History, History)
	applied_count := ecs.history_count_undo(history)
	total_count := applied_count + ecs.history_count_redo(history)

	imgui.BeginDisabled(applied_count == 0)
	if ui_text_button("Undo") do history_undo(stuff)
	imgui.EndDisabled()

	imgui.SameLine()
	imgui.BeginDisabled(applied_count == total_count)
	if ui_text_button("Redo") do history_redo(stuff)
	imgui.EndDisabled()

	if imgui.BeginChild("history") {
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
ui_shortcuts :: proc() {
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

	return fmt.ctprintf("%s %d", kind, thing.idx)
}

@(private = "file")
ui_inspect_parts :: proc(ui: ^Ui, stuff: Stuff, thing: Thing) {
	ui_inspect_part(stuff, thing, .Transform, game.Transform)
	ui_inspect_part(stuff, thing, .Camera, game.Camera)
	ui_inspect_part(stuff, thing, .Edit, game.Edit, inspect_edit)
	ui_inspect_part(stuff, thing, .Light, game.Light)

	editable := can_edit(stuff, thing)
	missing := schema.PART_KINDS - ecs.get_part_kinds(stuff, thing)

	imgui.Spacing()
	imgui.Spacing()

	imgui.BeginDisabled(missing == {} || !editable)
	if ui_text_button("+ Add part") do imgui.OpenPopup("add_part")
	imgui.EndDisabled()

	if imgui.BeginPopup("add_part") {
		for kind in missing {
			if imgui.Selectable(fmt.ctprintf("%v", kind)) do part_add_default(stuff, thing, kind)
		}

		imgui.EndPopup()
	}

	imgui.BeginDisabled(!editable)
	imgui.SameLine()
	if ui_text_button("Duplicate") do ui.selected = thing_duplicate(stuff, thing)
	imgui.SameLine()
	if ui_text_button("Delete") do thing_destroy(stuff, thing)
	imgui.EndDisabled()
}

// A button that reads as quiet text until hovered.
@(private = "file")
ui_text_button :: proc(label: cstring) -> bool {
	imgui.PushStyleColorImVec4(.Button, {0, 0, 0, 0})
	imgui.PushStyleColorImVec4(.Text, imgui.GetStyleColorVec4(.TextDisabled)^)
	defer imgui.PopStyleColor(2)

	return imgui.Button(label)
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
	if ui_text_button("Reset") do value^ = default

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

	imgui.Spacing()
	x := imgui.GetCursorPosX() + imgui.GetContentRegionAvail().x
	open := imgui.TreeNodeEx(
		fmt.ctprintf("%v", kind),
		{.DefaultOpen, .SpanAvailWidth, .FramePadding, .AllowOverlap},
	)

	editable := can_edit(stuff, thing)
	imgui.SameLine(x - imgui.CalcTextSize("Remove").x - 2 * imgui.GetStyle().FramePadding.x)
	imgui.BeginDisabled(!editable)
	remove := ui_text_button("Remove")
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
	if imgui.BeginCombo(inspect_label("primitive"), PRIMITIVE_NAMES[index]) {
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
