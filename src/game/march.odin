package game

March :: struct {
	max_steps:      i32 `ui:"1,1024"`,
	max_dist:       f32 `ui:"1,500"`,
	surf_eps:       f32 `ui:"0.0001,0.01,%.4f"`,
	shadow_steps:   i32 `ui:"1,4096"`,
	shadow_k:       f32 `ui:"1,64"`,
	shadow_lod:     f32 `ui:"1,16"`,
	normal_eps:     f32 `ui:"0.0001,0.01,%.4f"`,
	lod_pixels:     f32 `ui:"0.25,8"`,
	normal_octaves: i32 `ui:"0,16"`,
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

march_gpu_make :: proc(m: March) -> March_Gpu {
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
