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
	Terrain_Patch,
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
	primitive:         Primitive,
	op:                Edit_Op,

	// How far apart the surfaces start to blend, 0 is a hard edge.
	k:                 f32,
	order:             i32,

	// Terrain has its own colors, this one only shows where it cuts.
	color:             Color,

	// Color where the edit meets the surface, 0 is the color of what was there and 1 is
	// `color`.
	color_blend:       f32,

	// How much noise darkens `color`, and how many noise cells fit in one unit.
	color_noise:       f32,
	color_noise_scale: f32,

	// How far noise turns the hue of `color` either way, 1 is half a turn.
	color_hue:         f32,
}

EDIT_DEFAULT :: Edit {
	primitive         = Sphere{radius = 0.5},
	k                 = 0.1,
	color             = {0.8, 0.8, 0.8},
	color_blend       = 1,
	color_noise_scale = 4,
}

// Must match the KIND_* constants in the shader.
Primitive_Kind_Gpu :: enum u32 {
	Sphere,
	Box,
	Torus,
	Capsule,
	Cylinder,
	Terrain_Patch,
}

// Params per kind are listed next to the shader's Edit_Gpu.
Edit_Gpu :: struct {
	pos:               Vec3,
	kind:              Primitive_Kind_Gpu,
	params:            Vec4,
	rot:               Quat,
	color:             Color,

	// Radius of a sphere around `pos` that holds the whole primitive.
	bound:             f32,
	op:                Edit_Op,
	k:                 f32,

	// Index into the terrain patches, terrain only.
	patch:             u32,
	color_blend:       f32,
	color_noise:       f32,
	color_noise_scale: f32,
	color_hue:         f32,
	_pad:              f32,
}

#assert(size_of(Edit_Gpu) == 96)

edit_gpu :: proc(transform: Transform, edit: Edit, patch: u32 = 0) -> Edit_Gpu {
	gpu := Edit_Gpu {
		pos               = transform.pos,
		rot               = quat_normalize_or_identity(transform.rot),
		color             = edit.color,
		bound             = primitive_bound_radius(edit.primitive),
		op                = edit.op,
		k                 = edit.k,
		patch             = patch,
		color_blend       = edit.color_blend,
		color_noise       = edit.color_noise,
		color_noise_scale = edit.color_noise_scale,
		color_hue         = edit.color_hue,
	}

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
	case Terrain_Patch:
		gpu.kind = .Terrain_Patch
	}

	return gpu
}

primitive_bound_radius :: proc(primitive: Primitive) -> f32 {
	switch s in primitive {
	case Sphere:
		return s.radius
	case Box:
		return linalg.length(s.half_extents)
	case Torus:
		return s.major_radius + s.minor_radius
	case Capsule:
		return s.half_height + s.radius
	case Cylinder:
		return linalg.length(Vec2{s.half_height, s.radius})
	case Terrain_Patch:
		center, half_extents := terrain_patch_bounds(s)
		return linalg.length(center) + linalg.length(half_extents)
	}

	return 0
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
	case Terrain_Patch:
		return terrain_patch_scaled(s, axis, factor)
	}

	return primitive
}
