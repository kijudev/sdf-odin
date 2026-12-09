package game

import "../../libs/ecs"

// A heightfield in the patch's local XZ footprint. The noise is sampled in local space,
// so the hills move and turn with the Transform.
Terrain_Patch :: struct {
	// Half the footprint, local X and Z.
	half_size:      Vec2 `min:"0.1" max:"200"`,
	height:         f32 `min:"0" max:"50"`,

	// How far the patch reaches below its origin, the edges sink down to it.
	depth:          f32 `min:"0" max:"50"`,

	// Width of the band along the edges where the height fades down to `depth`.
	falloff:        f32 `min:"0.01" max:"100"`,

	// How many noise cells fit in one world unit. Smaller = wider hills.
	scale:          f32 `min:"0.001" max:"0.5"`,

	// Each octave's amplitude is multiplied by this. Higher = rougher terrain.
	gain:           f32 `min:"0" max:"1"`,
	octaves:        i32 `min:"1" max:"16"`,

	// Normals use more octaves than the shape, so lighting shows detail the
	// raymarch doesn't have to pay for.
	normal_octaves: i32 `min:"1" max:"16"`,
	seed:           u32,
	grass:          Color,
	rock:           Color,

	// Ground with a normal less upright than this is rock.
	rock_slope:     f32 `min:"0" max:"1"`,
	snow:           Color,

	// Local, above the patch's origin.
	snow_height:    f32,
}

TERRAIN_PATCH_DEFAULT :: Terrain_Patch {
	half_size      = {50, 50},
	height         = 10,
	depth          = 2,
	falloff        = 15,
	scale          = 0.05,
	gain           = 0.55,
	octaves        = 6,
	normal_octaves = 12,
	grass          = {0.4, 0.4, 0.4},
	rock           = {0.2, 0.17, 0.14},
	rock_slope     = 0.7,
	snow           = {0.9, 0.92, 0.98},
	snow_height    = -1,
}

Terrain_Patch_Gpu :: struct {
	pos:            Vec3,
	scale:          f32,
	rot:            Quat,
	bound_center:   Vec3,
	gain:           f32,
	bound_half:     Vec3,
	falloff:        f32,
	height:         f32,
	depth:          f32,
	octaves:        i32,
	normal_octaves: i32,
	grass:          Color,
	rock_slope:     f32,
	rock:           Color,
	snow_height:    f32,
	snow:           Color,
	seed:           u32,
}

#assert(size_of(Terrain_Patch_Gpu) == 128)

// Local space. The noise is normalized to [0, 1], so nothing pokes out of the top.
terrain_patch_bounds :: proc(t: Terrain_Patch) -> (center, half_extents: Vec3) {
	center = {0, (t.height - t.depth) * 0.5, 0}
	half_extents = {t.half_size.x, (t.height + t.depth) * 0.5, t.half_size.y}
	return
}

terrain_patch_gpu :: proc(transform: Transform, t: Terrain_Patch) -> Terrain_Patch_Gpu {
	center, half_extents := terrain_patch_bounds(t)

	return {
		pos = transform.pos,
		rot = quat_normalize_or_identity(transform.rot),
		bound_center = center,
		bound_half = half_extents,
		height = t.height,
		depth = t.depth,
		falloff = t.falloff,
		scale = t.scale,
		gain = t.gain,
		octaves = t.octaves,
		normal_octaves = t.normal_octaves,
		seed = t.seed,
		grass = t.grass,
		rock = t.rock,
		rock_slope = t.rock_slope,
		snow = t.snow,
		snow_height = t.snow_height,
	}
}

terrain_patch_spawn :: proc(stuff: Stuff, pos: Vec3, patch: Terrain_Patch) -> Thing {
	thing := ecs.spawn(stuff)
	ecs.set_now(stuff, thing, .Transform, Transform{pos = pos, rot = QUAT_IDENTITY})
	ecs.set_now(stuff, thing, .Terrain_Patch, patch)
	return thing
}

// `axis` is a local axis 0..2, or -1 for all of them. An axis resizes the footprint or
// the height, scaling all of them also scales the hills.
terrain_patch_scaled :: proc(patch: Terrain_Patch, axis: int, factor: f32) -> Terrain_Patch {
	t := patch

	switch axis {
	case 0:
		t.half_size.x *= factor
	case 1:
		t.height *= factor
		t.depth *= factor
	case 2:
		t.half_size.y *= factor
	case:
		t.half_size *= factor
		t.height *= factor
		t.depth *= factor
		t.falloff *= factor
		t.scale /= factor
		t.snow_height *= factor
	}

	return t
}
