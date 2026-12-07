package game

Terrain :: struct {
	ground_height:  f32,
	height:         f32 `min:"0" max:"50"`,

	// How many noise cells fit in one world unit. Smaller = wider hills.
	scale:          f32 `min:"0.001" max:"0.5"`,
	octaves:        i32 `min:"1" max:"16"`,

	// World size of the first sphere octave's grid cell.
	detail_size:    f32 `min:"0.1" max:"20"`,
	detail_octaves: i32 `min:"0" max:"16"`,

	// How softly each octave melds into the surface, relative to its size.
	detail_blend:   f32 `min:"0.001" max:"1"`,

	// How far above the surface an octave may still add spheres, relative to its size.
	detail_inflate: f32 `min:"0" max:"1"`,
	grass:          Color,
	rock:           Color,

	// Ground with a normal less upright than this is rock.
	rock_slope:     f32 `min:"0" max:"1"`,
}

TERRAIN_DEFAULT :: Terrain {
	ground_height  = 0,
	height         = 10,
	scale          = 0.05,
	octaves        = 3,
	detail_size    = 4,
	detail_octaves = 6,
	detail_blend   = 0.08,
	detail_inflate = 0.1,
	grass          = {0.4, 0.4, 0.4},
	rock           = {0.2, 0.17, 0.14},
	rock_slope     = 0.7,
}

Terrain_Gpu :: struct {
	height:         f32,
	scale:          f32,
	octaves:        i32,
	ground_height:  f32,
	grass:          Color,
	rock_slope:     f32,
	rock:           Color,
	detail_size:    f32,
	detail_octaves: i32,
	detail_blend:   f32,
	detail_inflate: f32,
	_pad:           f32,
}

#assert(size_of(Terrain_Gpu) == 64)

terrain_gpu :: proc(t: Terrain) -> Terrain_Gpu {
	return {
		height = t.height,
		scale = t.scale,
		octaves = t.octaves,
		ground_height = t.ground_height,
		grass = t.grass,
		rock_slope = t.rock_slope,
		rock = t.rock,
		detail_size = t.detail_size,
		detail_octaves = t.detail_octaves,
		detail_blend = t.detail_blend,
		detail_inflate = t.detail_inflate,
	}
}
