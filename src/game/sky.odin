package game

Sky :: struct {
	horizon:        Color,
	fog_distance:   f32 `min:"1" max:"500"`,
	zenith:         Color,
	ambient:        f32 `min:"0" max:"2"`,
	sun_sharpness:  f32 `min:"10" max:"5000"`,
	glow_strength:  f32 `min:"0" max:"1"`,
	glow_sharpness: f32 `min:"1" max:"64"`,
	_pad:           f32,
}

#assert(size_of(Sky) == 48)

SKY_DEFAULT :: Sky {
	horizon        = {0.75, 0.85, 0.95},
	fog_distance   = 70.7,
	zenith         = {0.20, 0.40, 0.85},
	ambient        = 0.3,
	sun_sharpness  = 800,
	glow_strength  = 0.15,
	glow_sharpness = 6,
}
