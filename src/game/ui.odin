package game

import "../../libs/ecs"
import imgui "../../libs/imgui"
import imgui_sdl "../../libs/imgui/imgui_impl_sdl3"
import imgui_gpu "../../libs/imgui/imgui_impl_sdlgpu3"
import "../../libs/shape"
import "core:fmt"
import "core:math"
import "core:math/linalg"
import "core:reflect"
import "core:slice"
import "core:strconv"
import "core:strings"
import "core:unicode/utf8"
import sdl "vendor:sdl3"

// >------------------------------------------------------------------- Ui Stash

Ui :: struct {
	show_demo:      bool,
	wants_keyboard: bool,
	inspector:      Imgui_Inspector,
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
		ui_inspect_section(&ui.inspector, "Sky", &settings.sky, SKY_DEFAULT)
		ui_inspect_section(&ui.inspector, "March", &settings.march, MARCH_DEFAULT)
		ui_inspect_section(&ui.inspector, "Blend", &settings.blend, BLEND_DEFAULT)

		imgui.SeparatorText("Things")
		if imgui.Button("New thing") {
			thing := ecs.spawn(stuff)
			ecs.set_later(stuff, thing, .Transform, TRANSFORM_DEFAULT)
			ui.selected = thing
		}

		for thing in all_things(stuff) {
			label := fmt.ctprintf("%s###%d:%d", thing_label(stuff, thing), thing.idx, thing.gen)
			if !imgui.TreeNodeEx(label, {.SpanAvailWidth, .FramePadding}) do continue

			ui_inspect_parts(&ui.inspector, stuff, thing)
			imgui.TreePop()
		}
	}
	imgui.End()

	if ui.selected != {} && ecs.is_alive(stuff, ui.selected) {
		open := true

		title := fmt.ctprintf("%s###selected", thing_label(stuff, ui.selected))

		imgui.SetNextWindowPos({320, 10}, .FirstUseEver)
		if imgui.Begin(title, &open) do ui_inspect_parts(&ui.inspector, stuff, ui.selected)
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
	imgui.Text("%s, %s", modes[gizmo.mode], gizmo.mode == .Scale || gizmo.local ? "local" : "world")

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

	kind := "Thing"
	if ecs.has(stuff, thing, .Camera) do kind = "Camera"
	else if is_light do kind = light.kind == .Directional ? "Sun" : "Light"
	else if ecs.has(stuff, thing, .Primitive) do kind = "Primitive"
	else if ecs.has(stuff, thing, .Terrain_Patch) do kind = "Terrain patch"

	return fmt.ctprintf("%s #%d gen %d", kind, thing.idx, thing.gen)
}

@(private = "file")
ui_inspect_parts :: proc(inspector: ^Imgui_Inspector, stuff: Stuff, thing: Thing) {
	ui_inspect_part(inspector, stuff, thing, .Transform, Transform)
	ui_inspect_part(inspector, stuff, thing, .Camera, Camera)
	ui_inspect_part(inspector, stuff, thing, .Primitive, Primitive)
	ui_inspect_part(inspector, stuff, thing, .Terrain_Patch, Terrain_Patch)
	ui_inspect_part(inspector, stuff, thing, .Light, Light)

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

	if imgui.Button("Destroy") do ecs.kill_later(stuff, thing)
}

@(private = "file")
part_add_default :: proc(stuff: Stuff, thing: Thing, kind: Kind) {
	#partial switch kind {
	case .Transform:
		ecs.set_later(stuff, thing, .Transform, TRANSFORM_DEFAULT)
	case .Camera:
		ecs.set_later(stuff, thing, .Camera, CAMERA_DEFAULT)
	case .Primitive:
		ecs.set_later(stuff, thing, .Primitive, PRIMITIVE_DEFAULT)
	case .Terrain_Patch:
		ecs.set_later(stuff, thing, .Terrain_Patch, TERRAIN_PATCH_DEFAULT)
	case .Light:
		ecs.set_later(stuff, thing, .Light, LIGHT_DEFAULT)
	}
}

@(private = "file")
ui_inspect_section :: proc(
	inspector: ^Imgui_Inspector,
	label: cstring,
	value: ^$T,
	default: T,
) {
	imgui.PushID(label)
	defer imgui.PopID()

	x := imgui.GetCursorPosX() + imgui.GetContentRegionAvail().x
	open := imgui.TreeNodeEx(label, {.SpanAvailWidth, .FramePadding, .AllowOverlap})

	imgui.SameLine(x - imgui.CalcTextSize("Reset").x - 2 * imgui.GetStyle().FramePadding.x)
	if imgui.Button("Reset") do value^ = default

	if open {
		imgui_inspect(inspector, value)
		imgui.TreePop()
	}
}

@(private = "file")
ui_inspect_part :: proc(
	inspector: ^Imgui_Inspector,
	stuff: Stuff,
	thing: Thing,
	kind: Kind,
	$T: typeid,
) {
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
		imgui_inspect(inspector, part)
		imgui.TreePop()
	}
}

// >-------------------------------------------------- Shape Inspector for IMGui

// Draws an editable widget for any value shape can reflect. Colors get a color picker, small
// float arrays (Vec2..Vec4) a multi-component drag, and Things are shown read-only.
// Strings, runes and map keys are read-only, editing them would need allocations.
//
// Numbers and vectors take `min:"0" max:"10"` tags, both make a slider and one a clamped drag.
// An array's tags apply to its elements.
Imgui_Inspector :: struct {
	float_speed: f32,
	int_speed:   f32,
}

imgui_inspector_init :: proc(inspector: ^Imgui_Inspector) {
	inspector.float_speed = 0.01
	inspector.int_speed = 0.2
}

imgui_inspector_destroy :: proc(inspector: ^Imgui_Inspector) {
	// Nothing to do.
}

imgui_inspector_reset :: proc(inspector: ^Imgui_Inspector) {
	// Nothing to do.
}

imgui_inspect :: proc(inspector: ^Imgui_Inspector, value: ^$T) -> (changed: bool) {
	n := shape.node_of(value)
	if s, ok := n.value.(shape.Struct); ok do return inspect_fields(inspector, s)
	return imgui_inspect_node(inspector, n)
}

imgui_inspect_node :: proc(inspector: ^Imgui_Inspector, n: shape.Node) -> (changed: bool) {
	label := node_label(n)

	switch n.info.id {
	case Color:
		return imgui.ColorEdit3(label, (^[3]f32)(n.data), {.Float})
	case Quat:
		return inspect_quat(label, (^Quat)(n.data))
	case Thing:
		thing := (^Thing)(n.data)^

		if thing == {} {
			imgui.LabelText(label, "nil")
		} else {
			imgui.LabelText(label, "#%d gen %d", i32(thing.idx), i32(thing.gen))
		}

		return false
	}

	switch v in n.value {
	case shape.Struct:
		if imgui.TreeNodeEx(label, {.DefaultOpen, .SpanAvailWidth, .FramePadding}) {
			changed = inspect_fields(inspector, v)
			imgui.TreePop()
		}

	case shape.Array:
		if a, ok := float_vector(v); ok do return inspect_vector(inspector, label, a, n.tag)

		count := shape.array_length(v)
		if imgui.TreeNodeEx(
			fmt.ctprintf("%s (%d)###%s", label, count, label),
			{.SpanAvailWidth, .FramePadding},
		) {
			it: shape.Elem_Iterator

			for e in shape.iterate_elems(v, &it) {
				e := e
				e.tag = n.tag
				changed |= imgui_inspect_node(inspector, e)
			}

			imgui.TreePop()
		}

	case shape.Map:
		count := shape.map_length(v)
		if imgui.TreeNodeEx(
			fmt.ctprintf("%s (%d)###%s", label, count, label),
			{.SpanAvailWidth, .FramePadding},
		) {
			it := 0

			for key, value in shape.iterate_map(v, &it) {
				value := value
				value.name = key_text(key)

				imgui.PushIDInt(i32(key.index))
				changed |= imgui_inspect_node(inspector, value)
				imgui.PopID()
			}

			imgui.TreePop()
		}

	case shape.Bit_Set:
		if imgui.TreeNodeEx(label, {.SpanAvailWidth, .FramePadding}) {
			for i in 0 ..< shape.length(v) {
				changed |= imgui_inspect_node(inspector, shape.member(v, i))
			}

			imgui.TreePop()
		}

	case shape.Union:
		changed = inspect_union(inspector, label, v)

	case shape.String:
		imgui.LabelText(label, "%s", fmt.ctprintf("%s", shape.get_string(v)))

	case shape.Int:
		changed = inspect_int(inspector, label, v, n.tag)

	case shape.Float:
		changed = inspect_float(inspector, label, v, n.tag)

	case shape.Bool:
		b := shape.get_bool(v)
		if imgui.Checkbox(label, &b) {
			shape.set_bool(v, b)
			changed = true
		}

	case shape.Rune:
		bytes, length := utf8.encode_rune(shape.get_rune(v))
		imgui.LabelText(label, "'%s'", fmt.ctprintf("%s", string(bytes[:length])))

	case shape.Enum:
		changed = inspect_enum(label, v)

	case:
		imgui.LabelText(label, "unsupported")
	}

	return
}

// >------------------------------------------------------------------ Internals

@(private = "file")
inspect_fields :: proc(inspector: ^Imgui_Inspector, s: shape.Struct) -> (changed: bool) {
	it := 0
	for f in shape.iterate_fields(s, &it) {
		// Padding for the GPU layout.
		if strings.has_prefix(f.name, "_") do continue
		changed |= imgui_inspect_node(inspector, f)
	}
	return
}

// Edited as XYZ Euler angles in degrees. Near +-90 on Y the other two can jump, the
// rotation itself stays continuous.
@(private = "file")
inspect_quat :: proc(label: cstring, q: ^Quat) -> bool {
	x, y, z := linalg.euler_angles_xyz_from_quaternion(q^)
	degrees := [3]f32{math.to_degrees(x), math.to_degrees(y), math.to_degrees(z)}

	if !imgui.DragFloat3(label, &degrees, 0.5, 0, 0, "%.1f°") do return false

	q^ = linalg.quaternion_from_euler_angles(
		math.to_radians(degrees.x),
		math.to_radians(degrees.y),
		math.to_radians(degrees.z),
		.XYZ,
	)
	return true
}

// A fixed array of 2 to 4 f32, so Vec2, Vec3 and Vec4.
@(private = "file")
float_vector :: proc(a: shape.Array) -> (shape.Array, bool) {
	ok := a.layout == .Fixed && a.count >= 2 && a.count <= 4 && a.elem.id == f32
	return a, ok
}

@(private = "file")
inspect_vector :: proc(
	inspector: ^Imgui_Inspector,
	label: cstring,
	a: shape.Array,
	tag: reflect.Struct_Tag,
) -> bool {
	lo, hi, bounded := tag_range(tag, f64(min(f32)), f64(max(f32)))
	lo32, hi32 := f32(lo), f32(hi)

	return edit_scalars(
		inspector.float_speed,
		label,
		.Float,
		a.data,
		i32(a.count),
		&lo32,
		&hi32,
		bounded,
	)
}

@(private = "file")
inspect_float :: proc(
	inspector: ^Imgui_Inspector,
	label: cstring,
	v: shape.Float,
	tag: reflect.Struct_Tag,
) -> bool {
	limit := v.size == 8 ? max(f64) : f64(max(f32))
	lo, hi, bounded := tag_range(tag, -limit, limit)

	value := shape.get_float(v)
	if !edit_scalars(inspector.float_speed, label, .Double, &value, 1, &lo, &hi, bounded) do return false

	shape.set_float(v, value)
	return true
}

// Edited as an i64, so a u64 past max(i64) can't be reached.
@(private = "file")
inspect_int :: proc(
	inspector: ^Imgui_Inspector,
	label: cstring,
	v: shape.Int,
	tag: reflect.Struct_Tag,
) -> bool {
	bits := v.bits.size != 0 ? u32(v.bits.size) : u32(v.size) * 8
	type_lo, type_hi := i64(0), max(i64)

	if v.signed do type_lo, type_hi = min(i64) >> (64 - bits), max(i64) >> (64 - bits)
	else if bits < 64 do type_hi = i64(1 << bits) - 1

	tag_lo, tag_hi, bounded := tag_range(tag, f64(type_lo), f64(type_hi))
	lo, hi := clamp_to(tag_lo, type_lo, type_hi), clamp_to(tag_hi, type_lo, type_hi)

	value := i64(clamp(shape.get_int(v), i128(type_lo), i128(type_hi)))
	if !edit_scalars(inspector.int_speed, label, .S64, &value, 1, &lo, &hi, bounded) do return false

	return shape.set_int(v, i128(value))
}

// `lo` and `hi` point at values of `type`, a slider when bounded, otherwise a clamped drag.
@(private = "file")
edit_scalars :: proc(
	speed: f32,
	label: cstring,
	type: imgui.DataType,
	data: rawptr,
	count: i32,
	lo, hi: rawptr,
	bounded: bool,
) -> bool {
	flags := imgui.SliderFlags{.ClampOnInput}
	format: cstring = type == .Float || type == .Double ? "%.3f" : nil

	if count > 1 do flags += {.ColorMarkers}
	if bounded do return imgui.SliderScalarN(label, type, data, count, lo, hi, format, flags)

	return imgui.DragScalarN(label, type, data, count, speed, lo, hi, format, flags)
}

// Converting a float past the integer's range is undefined, so it is clamped first.
@(private = "file")
clamp_to :: proc(f: f64, lo, hi: $T) -> T {
	if f <= f64(lo) do return lo
	if f >= f64(hi) do return hi
	return T(f)
}

// The `min` and `max` tags, `lo` and `hi` when missing or not a number. Bounded when both parse.
@(private = "file")
tag_range :: proc(tag: reflect.Struct_Tag, lo, hi: f64) -> (f64, f64, bool) {
	tag_lo, has_lo := tag_float(tag, "min")
	tag_hi, has_hi := tag_float(tag, "max")
	return has_lo ? tag_lo : lo, has_hi ? tag_hi : hi, has_lo && has_hi
}

@(private = "file")
tag_float :: proc(tag: reflect.Struct_Tag, key: string) -> (value: f64, ok: bool) {
	s := reflect.struct_tag_lookup(tag, key) or_return
	return strconv.parse_f64(s)
}

@(private = "file")
inspect_enum :: proc(label: cstring, v: shape.Enum) -> (changed: bool) {
	current := shape.get_enum(v)
	name, named := shape.enum_name(v, current)
	preview := named ? fmt.ctprintf("%s", name) : fmt.ctprintf("%d", current)

	if !imgui.BeginCombo(label, preview) do return false

	for member, i in v.info.names {
		value := i128(v.info.values[i])
		selected := value == current

		if imgui.Selectable(fmt.ctprintf("%s", member), selected) && !selected {
			changed = shape.set_enum(v, value)
		}
		if selected do imgui.SetItemDefaultFocus()
	}

	imgui.EndCombo()
	return
}

// A combo to pick the variant, then the payload's fields below it.
@(private = "file")
inspect_union :: proc(
	inspector: ^Imgui_Inspector,
	label: cstring,
	u: shape.Union,
) -> (
	changed: bool,
) {
	buffer: [128]byte
	index, payload := shape.variant(u)
	preview := index < 0 ? "nil" : fmt.ctprintf("%s", shape.variant_name(u, index, buffer[:]))

	if imgui.BeginCombo(label, preview) {
		if !u.no_nil && imgui.Selectable("nil", index < 0) && index >= 0 {
			_, changed = shape.set_variant(u, -1)
		}

		for i in 0 ..< len(u.variants) {
			name := fmt.ctprintf("%s", shape.variant_name(u, i, buffer[:]))
			if imgui.Selectable(name, i == index) && i != index {
				_, changed = shape.set_variant(u, i)
			}
		}

		imgui.EndCombo()
	}

	if changed do index, payload = shape.variant(u)
	if index < 0 do return

	imgui.PushID(label)
	imgui.Indent()

	if s, ok := payload.value.(shape.Struct); ok {
		changed |= inspect_fields(inspector, s)
	} else {
		changed |= imgui_inspect_node(inspector, payload)
	}

	imgui.Unindent()
	imgui.PopID()
	return
}

// Fields go by their name, elements by their index.
@(private = "file")
node_label :: proc(n: shape.Node) -> cstring {
	if n.name != "" do return fmt.ctprintf("%s", n.name)
	if n.index >= 0 do return fmt.ctprintf("[%d]", n.index)
	return "##value"
}

@(private = "file")
key_text :: proc(key: shape.Node) -> string {
	#partial switch v in key.value {
	case shape.String:
		return fmt.tprintf("%q", shape.get_string(v))
	case shape.Int:
		return fmt.tprintf("%d", shape.get_int(v))
	case shape.Enum:
		value := shape.get_enum(v)
		if name, ok := shape.enum_name(v, value); ok do return name
		return fmt.tprintf("%d", value)
	}

	return fmt.tprintf("#%d", key.index)
}
