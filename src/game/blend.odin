package game

import "../../libs/ecs"

Blend :: struct {
	// How far apart shapes start to merge. Also how far the merged surface bulges
	// past the shapes, so it pads the scene bounds too. Zero would divide by zero.
	smooth_k: f32 `min:"0.001" max:"1"`,
}

BLEND_DEFAULT :: Blend {
	smooth_k = 0.1,
}

get_blend :: proc(stuff: Stuff) -> Blend {
	return ecs.get_stash(stuff, .Blend, Blend)
}
