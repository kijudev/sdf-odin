package game

Terrain :: struct {
	ground_height:    f32,
	height:           f32 `min:"0" max:"50"`,

	// How many noise cells fit in one world unit. Smaller = wider hills.
	scale:            f32 `min:"0.001" max:"0.5"`,

	// Each octave's amplitude is multiplied by this. Higher = rougher terrain.
	gain:             f32 `min:"0" max:"1"`,
	octaves:          i32 `min:"1" max:"16"`,
	clearing_radius:  f32 `min:"0"`,
	clearing_falloff: f32 `min:"0"`,
	grass:            Color,
	rock:             Color,

	// Ground with a normal less upright than this is rock.
	rock_slope:       f32 `min:"0" max:"1"`,
	snow:             Color,
	snow_height:      f32,
}

TERRAIN_DEFAULT :: Terrain {
	ground_height    = 0,
	height           = 10,
	scale            = 0.05,
	gain             = 0.55,
	octaves          = 8,
	clearing_radius  = 4,
	clearing_falloff = 6,
	grass            = {0.4, 0.4, 0.4},
	rock             = {0.2, 0.17, 0.14},
	rock_slope       = 0.7,
	snow             = {0.9, 0.92, 0.98},
	snow_height      = -1,
}

Terrain_Gpu :: struct {
	height:           f32,
	scale:            f32,
	gain:             f32,
	octaves:          i32,
	clearing_radius:  f32,
	clearing_falloff: f32,
	_pad:             [2]f32,
	grass:            Color,
	ground_height:    f32,
	rock:             Color,
	rock_slope:       f32,
	snow:             Color,
	snow_height:      f32,
}

#assert(size_of(Terrain_Gpu) == 80)

terrain_gpu :: proc(t: Terrain) -> Terrain_Gpu {
	return {
		height = t.height,
		scale = t.scale,
		gain = t.gain,
		octaves = t.octaves,
		clearing_radius = t.clearing_radius,
		clearing_falloff = t.clearing_falloff,
		grass = t.grass,
		ground_height = t.ground_height,
		rock = t.rock,
		rock_slope = t.rock_slope,
		snow = t.snow,
		snow_height = t.snow_height,
	}
}
