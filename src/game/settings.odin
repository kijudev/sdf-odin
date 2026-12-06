package game

Blend :: struct {
	// How far apart shapes start to merge. Zero would divide by zero.
	smooth_k: f32 `min:"0.001" max:"1"`,
}

BLEND_DEFAULT :: Blend {
	smooth_k = 0.1,
}

// Everything the scene window edits. Only the renderer reads it.
Settings :: struct {
	terrain: Terrain,
	sky:     Sky,
	march:   March,
	blend:   Blend,
}

SETTINGS_DEFAULT :: Settings {
	terrain = TERRAIN_DEFAULT,
	sky     = SKY_DEFAULT,
	march   = MARCH_DEFAULT,
	blend   = BLEND_DEFAULT,
}
