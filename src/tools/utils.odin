package tools

import imgui "../../libs/imgui"
import "core:math/linalg"

// >------------------------------------------------------------------- Geometry

ray_box :: proc(ro, rd, half_extents: Vec3) -> (t: f32, ok: bool) {
	inv := 1 / rd
	a := (-half_extents - ro) * inv
	b := (half_extents - ro) * inv

	near := linalg.max(linalg.min(a, b))
	far := linalg.min(linalg.max(a, b))
	if far < 0 || near > far do return 0, false

	return near > 0 ? near : far, true
}

closest_on_axis :: proc(origin, axis, ro, rd: Vec3) -> (Vec3, bool) {
	b := linalg.dot(axis, rd)
	denom := 1 - b * b
	if denom < 1e-4 do return {}, false

	w := origin - ro
	s := (b * linalg.dot(rd, w) - linalg.dot(axis, w)) / denom
	return origin + axis * s, true
}

ray_plane :: proc(ro, rd, origin, normal: Vec3) -> (Vec3, bool) {
	denom := linalg.dot(rd, normal)
	if abs(denom) < 1e-4 do return {}, false

	t := linalg.dot(origin - ro, normal) / denom
	if t <= 0 do return {}, false
	return ro + rd * t, true
}

segment_distance :: proc(p, a, b: Vec2) -> f32 {
	ab := b - a
	t := clamp(linalg.dot(p - a, ab) / max(linalg.dot(ab, ab), 1e-6), 0, 1)
	return linalg.length(p - (a + ab * t))
}

// >---------------------------------------------------------------------- Color

hex_to_rgb :: proc(hex: u32) -> imgui.Vec4 {
	return {f32(hex >> 16 & 0xFF) / 255, f32(hex >> 8 & 0xFF) / 255, f32(hex & 0xFF) / 255, 1}
}

hex_to_u32 :: proc(hex: u32, alpha: f32 = 1) -> u32 {
	c := hex_to_rgb(hex)
	c.w = alpha
	return imgui.ColorConvertFloat4ToU32(c)
}
