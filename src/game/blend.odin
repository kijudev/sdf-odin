package game

Blend :: struct {
	// How far apart shapes start to merge. Zero would divide by zero.
	smooth_k: f32 `min:"0.001" max:"1"`,
}

BLEND_DEFAULT :: Blend {
	smooth_k = 0.1,
}
