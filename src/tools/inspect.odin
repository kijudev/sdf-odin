package tools

import imgui "../../libs/imgui"
import "../game"
import "base:runtime"
import "core:fmt"
import "core:math"
import "core:math/linalg"
import "core:mem"
import "core:reflect"
import "core:strconv"
import "core:strings"

/*
Draws a widget for every field of the struct in `v`, picked by the field's type. The `ui` tag
sets the range: "lo,hi" makes a slider, "lo" a drag with a minimum, an optional third part is
the format, and "-" hides the field. Nested structs get their own section.
*/
inspect_any :: proc(v: any) {
	for field in reflect.struct_fields_zipped(v.id) {
		tag := reflect.struct_tag_get(field.tag, "ui")
		if tag == "-" do continue

		ptr := rawptr(uintptr(v.data) + field.offset)
		inspect_field(fmt.ctprintf("%s", field.name), ptr, field.type, string(tag))
	}
}

/*
Draws `label` in the left column and sizes the next widget to fill the right one, so labels
line up across nested sections. Returns the hidden label to give the widget.
*/
inspect_label :: proc(label: cstring) -> cstring {
	column := imgui.GetWindowWidth() * INSPECT_LABEL_RATIO
	pos := imgui.GetCursorScreenPos()
	right := imgui.GetWindowPos().x + column - imgui.GetStyle().ItemSpacing.x
	spaced, _ := strings.replace_all(string(label), "_", " ", context.temp_allocator)
	text := strings.clone_to_cstring(spaced, context.temp_allocator)

	imgui.AlignTextToFramePadding()
	imgui.PushClipRect(pos, {right, pos.y + imgui.GetFrameHeight()}, true)
	imgui.TextDisabled("%s", text)
	imgui.PopClipRect()
	if imgui.CalcTextSize(text).x > right - pos.x do imgui.SetItemTooltip("%s", text)

	imgui.SameLine(column)
	imgui.SetNextItemWidth(-math.F32_MIN)
	return fmt.ctprintf("##%s", label)
}

@(private = "file")
Range :: struct {
	lo, hi: f32,
	slider: bool,
	format: cstring,
}

// ImGui drags take `lo == hi` as no bounds, so that is the default.
@(private = "file")
range_parse :: proc(tag: string, format: cstring) -> (r: Range) {
	r.format = format
	if tag == "" do return

	parts := strings.split(tag, ",", context.temp_allocator)
	r.lo, _ = strconv.parse_f32(parts[0])
	r.hi = 1e9

	if len(parts) > 1 {
		r.hi, _ = strconv.parse_f32(parts[1])
		r.slider = true
	}
	if len(parts) > 2 do r.format = strings.clone_to_cstring(parts[2], context.temp_allocator)

	return
}

@(private = "file")
inspect_field :: proc(name: cstring, ptr: rawptr, type: ^runtime.Type_Info, tag: string) {
	if reflect.is_struct(reflect.type_info_base(type)) {
		imgui.SeparatorText(name)
		imgui.PushID(name)
		inspect_any(any{ptr, type.id})
		imgui.PopID()
		return
	}

	label := inspect_label(name)

	switch type.id {
	case f32:
		r := range_parse(tag, "%.3f")
		v := (^f32)(ptr)
		if r.slider do imgui.SliderFloat(label, v, r.lo, r.hi, r.format, {.ClampOnInput})
		else do imgui.DragFloat(label, v, DRAG_SPEED, r.lo, r.hi, r.format, {.ClampOnInput})
		return
	case i32:
		r := range_parse(tag, "%d")
		v := (^i32)(ptr)
		if r.slider do imgui.SliderInt(label, v, i32(r.lo), i32(r.hi), r.format, {.ClampOnInput})
		else do imgui.DragInt(label, v, 0.1, i32(r.lo), i32(r.hi), r.format, {.ClampOnInput})
		return
	case [3]i32:
		r := range_parse(tag, "%d")
		imgui.DragInt3(label, (^[3]i32)(ptr), 0.05, i32(r.lo), i32(r.hi), r.format, {.ClampOnInput})
		return
	case u32:
		imgui.DragScalar(label, .U32, ptr, 0.2)
		return
	case bool:
		imgui.Checkbox(label, (^bool)(ptr))
		return
	case Vec3:
		r := range_parse(tag, "%.3f")
		imgui.DragFloat3(label, (^Vec3)(ptr), DRAG_SPEED, r.lo, r.hi, r.format, {.ClampOnInput})
		return
	case game.Color:
		imgui.ColorEdit3(label, (^[3]f32)(ptr), {.Float})
		return
	case Quat:
		quat(label, (^Quat)(ptr))
		return
	}

	#partial switch info in reflect.type_info_base(type).variant {
	case runtime.Type_Info_Enum:
		enum_combo(label, ptr, type)
	case:
		imgui.TextDisabled("%v", type.id)
	}
}

@(private = "file")
enum_combo :: proc(label: cstring, ptr: rawptr, type: ^runtime.Type_Info) {
	current, _ := reflect.as_i64(any{ptr, type.id})
	names := reflect.enum_field_names(type.id)
	values := reflect.enum_field_values(type.id)

	preview := fmt.ctprintf("%v", any{ptr, type.id})
	if !imgui.BeginCombo(label, preview) do return

	for name, i in names {
		value := i64(values[i])
		if imgui.Selectable(fmt.ctprintf("%s", name), value == current) {
			mem.copy(ptr, &value, type.size)
		}
	}

	imgui.EndCombo()
}

@(private = "file")
quat :: proc(label: cstring, q: ^Quat) {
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
