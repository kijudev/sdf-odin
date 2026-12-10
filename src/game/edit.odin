package game

import "../../libs/ecs"
import "core:math/linalg"

Sphere :: struct {
	radius: f32,
}

Box :: struct {
	half_extents: Vec3,
}

Torus :: struct {
	major_radius: f32,
	minor_radius: f32,
}

// Vertical.
Capsule :: struct {
	half_height: f32,
	radius:      f32,
}

// Vertical.
Cylinder :: struct {
	half_height: f32,
	radius:      f32,
}

Primitive :: union #no_nil {
	Sphere,
	Box,
	Torus,
	Capsule,
	Cylinder,
}

Displacement_Kind :: enum u32 {
	None,

	// 2D noise over the local XZ plane pushes the surface out, a heightfield on a box top.
	Height,

	// 3D noise pushes the surface in and out anywhere.
	Volume,
}

Displacement :: struct {
	kind:    Displacement_Kind,

	// Height: bumps up to this tall. Volume: this far from the deepest dent to the highest bump.
	amount:  f32,

	// How many noise cells fit in one world unit. Smaller = wider bumps.
	scale:   f32,

	// Each octave's amplitude is multiplied by this. Higher = rougher.
	gain:    f32,
	octaves: i32,

	// Height only. Width of the band along the footprint's edges where the bumps fade out,
	// 0 keeps them up to the edge.
	falloff: f32,

	// Displacement makes the distance overestimate on slopes, so the march steps by this
	// much of it. Lower = safer but slower.
	step:    f32,
}

DISPLACEMENT_DEFAULT :: Displacement {
	amount  = 0.2,
	scale   = 2,
	gain    = 0.5,
	octaves = 4,
	step    = 0.5,
}

// Copies of the edit on a grid in its local space, centered on it.
Repeat :: struct {
	// Copies along each local axis, 1 or less is just the one.
	count:   [3]i32,

	// Distance between copies. Never less than the copy's size, they can't overlap.
	spacing: Vec3,

	// How much each copy's size randomly differs either way, 0.1 is up to 10%.
	jitter:  f32,

	// Share of copies left out at random, 0 keeps all of them.
	thin:    f32,

	// How far each copy wanders from its cell's center, 1 is up to the cell's wall. Needs
	// spacing wider than the copies to have room.
	offset:  f32,

	// Above 0 the left out copies form clearings this many per cell instead of scattering
	// evenly. Smaller = bigger clumps.
	clump:   f32,
}

// Where an edit's noise is sampled. Must match the NOISE_* constants in the shader.
Noise_Space :: enum u32 {
	// Each copy's own space, so every copy has the same pattern. The pattern moves with the
	// edit.
	Copy,

	// The edit's space, so every copy has its own pattern. Same as Copy without repetition.
	Edit,

	// The world, so edits that meet with the same noise settings continue each other's
	// pattern. The pattern stays put while the edit moves.
	World,
}

// How an edit combines with the edits before it.
Edit_Op :: enum u32 {
	Add,
	Subtract,
	Intersect,
}

// One step of the scene. Edits apply one after another, sorted by `order` and then by
// spawn order, so a Subtract only cuts what came before it.
Edit :: struct {
	primitive:          Primitive,
	op:                 Edit_Op,

	// How far apart the surfaces start to blend, 0 is a hard edge.
	k:                  f32,
	order:              i32,

	color:              Color,

	// Color where the edit meets the surface, 0 is the color of what was there and 1 is
	// `color`.
	color_blend:        f32,

	// How much noise darkens `color`, and how many noise cells fit in one unit.
	color_noise:        f32,
	color_noise_scale:  f32,

	// How far noise turns the hue of `color` either way, 1 is half a turn.
	color_hue:          f32,

	// Height of the bumps noise puts on the normal, in world units, and how many noise
	// cells fit in one unit. The shape itself stays smooth.
	normal_noise:       f32,
	normal_noise_scale: f32,

	noise_space:        Noise_Space,

	// Every random thing about the edit, its noise and its copies, comes from this.
	seed:               u32,
	displacement:       Displacement,
	repeat:             Repeat,
}

EDIT_DEFAULT :: Edit {
	primitive          = Sphere{radius = 0.5},
	k                  = 0.1,
	color              = {0.8, 0.8, 0.8},
	color_blend        = 1,
	color_noise_scale  = 4,
	normal_noise_scale = 4,
	displacement       = DISPLACEMENT_DEFAULT,
	repeat             = {count = 1},
}

// Must match the KIND_* constants in the shader.
Primitive_Kind_Gpu :: enum u32 {
	Sphere,
	Box,
	Torus,
	Capsule,
	Cylinder,
}

// Params per kind are listed next to the shader's Edit_Gpu.
Edit_Gpu :: struct {
	pos:                Vec3,
	kind:               Primitive_Kind_Gpu,
	params:             Vec4,
	rot:                Quat,
	color:              Color,
	op:                 Edit_Op,

	// Half extents of a box around the origin in local space that holds one copy,
	// displacement included.
	bound_half:         Vec3,
	k:                  f32,
	color_blend:        f32,
	color_noise:        f32,
	color_noise_scale:  f32,
	color_hue:          f32,
	normal_noise:       f32,
	normal_noise_scale: f32,
	noise_space:        Noise_Space,
	seed:               u32,
	disp_kind:          Displacement_Kind,
	disp_amount:        f32,
	disp_scale:         f32,
	disp_gain:          f32,
	disp_octaves:       i32,
	disp_falloff:       f32,
	disp_step:          f32,
	rep_jitter:         f32,
	rep_count:          [3]i32,
	rep_density:        f32,
	rep_spacing:        Vec3,
	rep_offset:         f32,
	rep_clump:          f32,
	_pad:               [3]f32,
}

#assert(size_of(Edit_Gpu) == 192)

edit_gpu :: proc(transform: Transform, edit: Edit) -> Edit_Gpu {
	d := edit.displacement

	gpu := Edit_Gpu {
		pos                = transform.pos,
		rot                = quat_normalize_or_identity(transform.rot),
		color              = edit.color,
		op                 = edit.op,
		bound_half         = edit_bounds(edit),
		k                  = edit.k,
		color_blend        = edit.color_blend,
		color_noise        = edit.color_noise,
		color_noise_scale  = edit.color_noise_scale,
		color_hue          = edit.color_hue,
		normal_noise       = edit.normal_noise,
		normal_noise_scale = edit.normal_noise_scale,
		noise_space        = edit.noise_space,
		seed               = edit.seed,
		disp_kind          = d.kind,
		disp_amount        = d.amount,
		disp_scale         = d.scale,
		disp_gain          = d.gain,
		disp_octaves       = d.octaves,
		disp_falloff       = d.falloff,
		disp_step          = d.step,
		rep_jitter         = repeat_jitter(edit),
		rep_density        = 1 - clamp(edit.repeat.thin, 0, 1),
		rep_offset         = clamp(edit.repeat.offset, 0, 1),
		rep_clump          = max(edit.repeat.clump, 0),
	}

	gpu.rep_count, gpu.rep_spacing = repeat_grid(edit)

	switch s in edit.primitive {
	case Sphere:
		gpu.kind = .Sphere
		gpu.params = {s.radius, 0, 0, 0}
	case Box:
		gpu.kind = .Box
		gpu.params = {s.half_extents.x, s.half_extents.y, s.half_extents.z, 0}
	case Torus:
		gpu.kind = .Torus
		gpu.params = {s.major_radius, s.minor_radius, 0, 0}
	case Capsule:
		gpu.kind = .Capsule
		gpu.params = {s.half_height, s.radius, 0, 0}
	case Cylinder:
		gpu.kind = .Cylinder
		gpu.params = {s.half_height, s.radius, 0, 0}
	}

	return gpu
}

// Half extents of a box around the origin in local space that holds the whole primitive.
primitive_bounds :: proc(primitive: Primitive) -> Vec3 {
	switch s in primitive {
	case Sphere:
		return s.radius
	case Box:
		return s.half_extents
	case Torus:
		return {s.major_radius + s.minor_radius, s.minor_radius, s.major_radius + s.minor_radius}
	case Capsule:
		return {s.radius, s.half_height + s.radius, s.radius}
	case Cylinder:
		return {s.radius, s.half_height, s.radius}
	}

	return 0
}

// The primitive's box grown by how far the displacement can push the surface out.
edit_bounds :: proc(edit: Edit) -> Vec3 {
	half_extents := primitive_bounds(edit.primitive)

	switch edit.displacement.kind {
	case .None:
	case .Height:
		half_extents += edit.displacement.amount
	case .Volume:
		half_extents += edit.displacement.amount * 0.5
	}

	return half_extents
}

// The count with at least one copy per axis, and the spacing pushed apart so copies stay in
// their cells, which the shader's lookup of the nearest cells relies on.
repeat_grid :: proc(edit: Edit) -> (count: [3]i32, spacing: Vec3) {
	count = linalg.max(edit.repeat.count, 1)
	spacing = linalg.max(edit.repeat.spacing, 2 * edit_bounds(edit) * (1 + repeat_jitter(edit)))
	return
}

// Below 1 so no copy shrinks to nothing.
repeat_jitter :: proc(edit: Edit) -> f32 {
	return clamp(edit.repeat.jitter, 0, 0.9)
}

// The edit's bounds grown to hold every copy at its largest.
edit_repeat_bounds :: proc(edit: Edit) -> Vec3 {
	half_extents := edit_bounds(edit) * (1 + repeat_jitter(edit))
	count, spacing := repeat_grid(edit)
	for i in 0 ..< 3 do half_extents[i] += spacing[i] * f32(count[i] - 1) * 0.5
	return half_extents
}

edit_spawn :: proc(stuff: Stuff, pos: Vec3, edit: Edit) -> Thing {
	thing := ecs.spawn(stuff)
	ecs.set_now(stuff, thing, .Transform, Transform{pos = pos, rot = QUAT_IDENTITY})
	ecs.set_now(stuff, thing, .Edit, edit)
	return thing
}

// `axis` is a local axis 0..2, or -1 for all of them. Resizes the primitive instead of scaling
// space, which would stop the SDF from being exact.
primitive_scaled :: proc(primitive: Primitive, axis: int, factor: f32) -> Primitive {
	vertical := axis == 1 || axis < 0
	horizontal := axis != 1

	switch s in primitive {
	case Sphere:
		return Sphere{s.radius * factor}
	case Box:
		b := s
		if axis < 0 do b.half_extents *= factor
		else do b.half_extents[axis] *= factor
		return b
	case Torus:
		t := s
		if horizontal do t.major_radius *= factor
		if vertical do t.minor_radius *= factor
		return t
	case Capsule:
		c := s
		if horizontal do c.radius *= factor
		if vertical do c.half_height *= factor
		return c
	case Cylinder:
		c := s
		if horizontal do c.radius *= factor
		if vertical do c.half_height *= factor
		return c
	}

	return primitive
}
