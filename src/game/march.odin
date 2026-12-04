package game

March :: struct {
	max_steps:    i32 `min:"1" max:"1024"`,
	max_dist:     f32 `min:"1" max:"500"`,

	// A hit is closer than this times the distance along the ray.
	surf_eps:     f32 `min:"0.0001" max:"0.01"`,

	// Heightfields overestimate the distance on slopes. Lower = safer but slower.
	terrain_step: f32 `min:"0.05" max:"1"`,
	shadow_steps: i32 `min:"1" max:"512"`,

	// Higher = sharper shadow edges.
	shadow_k:     f32 `min:"1" max:"64"`,
	normal_eps:   f32 `min:"0.0001" max:"0.01"`,
	_pad:         f32,
}

#assert(size_of(March) == 32)

MARCH_DEFAULT :: March {
	max_steps    = 256,
	max_dist     = 150,
	surf_eps     = 0.001,
	terrain_step = 0.5,
	shadow_steps = 128,
	shadow_k     = 16,
	normal_eps   = 0.001,
}
