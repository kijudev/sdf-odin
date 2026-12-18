package game

Sky :: struct {
	horizon:        Color,
	zenith:         Color,
	fog_distance:   f32 `ui:"1,500"`,
	ambient:        f32 `ui:"0,2"`,
	sun_sharpness:  f32 `ui:"10,5000"`,
	glow_strength:  f32 `ui:"0,1"`,
	glow_sharpness: f32 `ui:"1,64"`,
}

SKY_DEFAULT :: Sky {
	horizon        = {0.75, 0.85, 0.95},
	zenith         = {0.20, 0.40, 0.85},
	fog_distance   = 70.7,
	ambient        = 0.3,
	sun_sharpness  = 800,
	glow_strength  = 0.15,
	glow_sharpness = 6,
}

Sky_Gpu :: struct {
	horizon:        Color,
	fog_distance:   f32,
	zenith:         Color,
	ambient:        f32,
	sun_sharpness:  f32,
	glow_strength:  f32,
	glow_sharpness: f32,
	_pad:           f32,
}

#assert(size_of(Sky_Gpu) == 48)

sky_gpu_make :: proc(s: Sky) -> Sky_Gpu {
	return {
		horizon = s.horizon,
		fog_distance = s.fog_distance,
		zenith = s.zenith,
		ambient = s.ambient,
		sun_sharpness = s.sun_sharpness,
		glow_strength = s.glow_strength,
		glow_sharpness = s.glow_sharpness,
	}
}
