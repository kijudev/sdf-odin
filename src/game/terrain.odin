package game

import "../../libs/ecs"

Terrain :: struct {
	ground_height:    f32,
	height:           f32 `min:"0" max:"50"`,
	scale:            f32 `min:"0.001" max:"0.5"`,
	gain:             f32 `min:"0" max:"1"`,
	octaves_march:    i32 `min:"1" max:"16"`,
	octaves_normal:   i32 `min:"1" max:"16"`,
	clearing_radius:  f32 `min:"0"`,
	clearing_falloff: f32 `min:"0"`,
	snow_height:      f32,
	grass:            Color,
	rock:             Color,
	snow:             Color,
}

TERRAIN_DEFAULT :: Terrain {
	ground_height    = 0,
	height           = 10,
	scale            = 0.05,
	gain             = 0.55,
	octaves_march    = 8,
	octaves_normal   = 10,
	clearing_radius  = 4,
	clearing_falloff = 6,
	snow_height      = -1,
	grass            = {0.4, 0.4, 0.4},
	rock             = {0.2, 0.17, 0.14},
	snow             = {0.9, 0.92, 0.98},
}

Gpu_Terrain :: struct {
	grass:            Color,
	ground_height:    f32,
	rock:             Color,
	height:           f32,
	snow:             Color,
	snow_height:      f32,
	scale:            f32,
	gain:             f32,
	clearing_radius:  f32,
	clearing_falloff: f32,
	octaves_march:    i32,
	octaves_normal:   i32,
	_pad:             [2]f32,
}

#assert(size_of(Gpu_Terrain) == 80)

terrain_to_gpu :: proc(t: Terrain) -> Gpu_Terrain {
	return {
		grass = t.grass,
		ground_height = t.ground_height,
		rock = t.rock,
		height = t.height,
		snow = t.snow,
		snow_height = t.snow_height,
		scale = t.scale,
		gain = t.gain,
		clearing_radius = t.clearing_radius,
		clearing_falloff = t.clearing_falloff,
		octaves_march = t.octaves_march,
		octaves_normal = t.octaves_normal,
	}
}

get_terrain :: proc(stuff: Stuff) -> Terrain {
	return ecs.get_stash(stuff, .Terrain, Terrain)
}
