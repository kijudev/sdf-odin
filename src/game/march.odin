package game

March :: struct {
	max_steps:    i32,
	max_dist:     f32,

	// A hit is closer than this times the distance along the ray.
	surf_eps:     f32,

	// Heightfields overestimate the distance on slopes. Lower = safer but slower.
	terrain_step: f32,
	shadow_steps: i32,

	// Higher = sharper shadow edges.
	shadow_k:     f32,
	normal_eps:   f32,
}

MARCH_DEFAULT :: March {
	max_steps    = 256,
	max_dist     = 150,
	surf_eps     = 0.001,
	terrain_step = 0.5,
	shadow_steps = 128,
	shadow_k     = 16,
	normal_eps   = 0.001,
}

March_Gpu :: struct {
	max_steps:    i32,
	max_dist:     f32,
	surf_eps:     f32,
	terrain_step: f32,
	shadow_steps: i32,
	shadow_k:     f32,
	normal_eps:   f32,
	_pad:         f32,
}

#assert(size_of(March_Gpu) == 32)

march_gpu :: proc(m: March) -> March_Gpu {
	return {
		max_steps = m.max_steps,
		max_dist = m.max_dist,
		surf_eps = m.surf_eps,
		terrain_step = m.terrain_step,
		shadow_steps = m.shadow_steps,
		shadow_k = m.shadow_k,
		normal_eps = m.normal_eps,
	}
}
