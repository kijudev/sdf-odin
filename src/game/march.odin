package game

March :: struct {
	max_steps:      i32,
	max_dist:       f32,

	// A hit is closer than this times the distance along the ray.
	surf_eps:       f32,

	shadow_steps:   i32,

	// Higher = sharper shadow edges.
	shadow_k:       f32,

	// Shadow rays see pixels this many times bigger, so displacement drops octaves that soft
	// shadows can't show anyway. Each doubling drops one.
	shadow_lod:     f32,
	normal_eps:     f32,

	// Displacement octaves smaller than this many pixels on screen are skipped. Lower = more
	// detail further away, but slower and more shimmer.
	lod_pixels:     f32,

	// The shading normal uses this many more displacement octaves than the shape, so lighting
	// shows detail the march doesn't have to pay for.
	normal_octaves: i32,
}

MARCH_DEFAULT :: March {
	max_steps      = 256,
	max_dist       = 150,
	surf_eps       = 0.001,
	shadow_steps   = 128,
	shadow_k       = 16,
	shadow_lod     = 4,
	normal_eps     = 0.001,
	lod_pixels     = 1,
	normal_octaves = 4,
}

March_Gpu :: struct {
	max_steps:      i32,
	max_dist:       f32,
	surf_eps:       f32,
	shadow_lod:     f32,
	shadow_steps:   i32,
	shadow_k:       f32,
	normal_eps:     f32,
	lod_pixels:     f32,
	normal_octaves: i32,
	_pad:           [3]f32,
}

#assert(size_of(March_Gpu) == 48)

march_gpu :: proc(m: March) -> March_Gpu {
	return {
		max_steps = m.max_steps,
		max_dist = m.max_dist,
		surf_eps = m.surf_eps,
		shadow_lod = m.shadow_lod,
		shadow_steps = m.shadow_steps,
		shadow_k = m.shadow_k,
		normal_eps = m.normal_eps,
		lod_pixels = m.lod_pixels,
		normal_octaves = m.normal_octaves,
	}
}
