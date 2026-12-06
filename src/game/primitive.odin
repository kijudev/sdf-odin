package game

import "../../libs/ecs"
import "core:math/linalg"

Sphere :: struct {
	radius: f32 `min:"0"`,
}

Box :: struct {
	half_extents: Vec3 `min:"0"`,
}

Torus :: struct {
	major_radius: f32 `min:"0"`,
	minor_radius: f32 `min:"0"`,
}

// Vertical.
Capsule :: struct {
	half_height: f32 `min:"0"`,
	radius:      f32 `min:"0"`,
}

// Vertical.
Cylinder :: struct {
	half_height: f32 `min:"0"`,
	radius:      f32 `min:"0"`,
}

Shape :: union #no_nil {
	Sphere,
	Box,
	Torus,
	Capsule,
	Cylinder,
}

Primitive :: struct {
	shape: Shape,
	color: Color,
}

PRIMITIVE_DEFAULT :: Primitive {
	shape = Sphere{radius = 0.5},
	color = {0.8, 0.8, 0.8},
}

// Must match the KIND_* constants in the shader.
Shape_Kind_Gpu :: enum u32 {
	Sphere,
	Box,
	Torus,
	Capsule,
	Cylinder,
}

// Params per kind are listed next to the shader's Primitive_Gpu.
Primitive_Gpu :: struct {
	pos:    Vec3,
	kind:   Shape_Kind_Gpu,
	params: Vec4,
	rot:    Quat,
	color:  Color,
	_pad:   f32,
}

#assert(size_of(Primitive_Gpu) == 64)

primitive_gpu :: proc(transform: Transform, primitive: Primitive) -> Primitive_Gpu {
	gpu := Primitive_Gpu {
		pos   = transform.pos,
		rot   = quat_normalize_or_identity(transform.rot),
		color = primitive.color,
	}

	switch s in primitive.shape {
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

shape_bound_radius :: proc(shape: Shape) -> f32 {
	switch s in shape {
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
	}

	return 0
}

primitive_spawn :: proc(stuff: Stuff, pos: Vec3, primitive: Primitive) -> Thing {
	thing := ecs.spawn(stuff)
	ecs.set_now(stuff, thing, .Transform, Transform{pos = pos, rot = QUAT_IDENTITY})
	ecs.set_now(stuff, thing, .Primitive, primitive)
	return thing
}
