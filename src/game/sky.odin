package game

import "../../libs/ecs"

Sky :: struct {
	horizon:        Color,
	zenith:         Color,
	ambient:        f32 `min:"0" max:"2"`,
	fog_distance:   f32 `min:"1" max:"500"`,
	sun_sharpness:  f32 `min:"10" max:"5000"`,
	glow_strength:  f32 `min:"0" max:"1"`,
	glow_sharpness: f32 `min:"1" max:"64"`,
}

SKY_DEFAULT :: Sky {
	horizon        = {0.75, 0.85, 0.95},
	zenith         = {0.20, 0.40, 0.85},
	ambient        = 0.3,
	fog_distance   = 70.7,
	sun_sharpness  = 800,
	glow_strength  = 0.15,
	glow_sharpness = 6,
}

Gpu_Sky :: struct {
	horizon:        Color,
	ambient:        f32,
	zenith:         Color,
	fog_distance:   f32,
	sun_sharpness:  f32,
	glow_strength:  f32,
	glow_sharpness: f32,
	_pad:           f32,
}

#assert(size_of(Gpu_Sky) == 48)

sky_to_gpu :: proc(s: Sky) -> Gpu_Sky {
	return {
		horizon = s.horizon,
		ambient = s.ambient,
		zenith = s.zenith,
		fog_distance = s.fog_distance,
		sun_sharpness = s.sun_sharpness,
		glow_strength = s.glow_strength,
		glow_sharpness = s.glow_sharpness,
	}
}

get_sky :: proc(stuff: Stuff) -> Sky {
	return ecs.get_stash(stuff, .Sky, Sky)
}
