package game

import "../../libs/ecs"
import "core:math"
import "core:math/linalg"

Sphere :: struct {
	radius: f32 `ui:"0"`,
}

Box :: struct {
	half_extents: Vec3 `ui:"0"`,
}

Torus :: struct {
	major_radius: f32 `ui:"0"`,
	minor_radius: f32 `ui:"0"`,
}

Capsule :: struct {
	half_height: f32 `ui:"0"`,
	radius:      f32 `ui:"0"`,
}

Cylinder :: struct {
	half_height: f32 `ui:"0"`,
	radius:      f32 `ui:"0"`,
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
	Height,
	Volume,
}

Displacement :: struct {
	kind:    Displacement_Kind,
	amount:  f32 `ui:"0"`,
	scale:   f32 `ui:"0.001"`,
	gain:    f32 `ui:"0,1"`,
	octaves: i32 `ui:"1,16"`,
	falloff: f32 `ui:"0"`,
	step:    f32 `ui:"0.05,1"`,
}

DISPLACEMENT_DEFAULT :: Displacement {
	amount  = 0.2,
	scale   = 2,
	gain    = 0.5,
	octaves = 4,
	step    = 0.5,
}

Repeat :: struct {
	count:   [3]i32 `ui:"1,64"`,
	spacing: Vec3 `ui:"0"`,
	jitter:  f32 `ui:"0,0.9"`,
	thin:    f32 `ui:"0,1"`,
	offset:  f32 `ui:"0,1"`,
	clump:   f32 `ui:"0"`,
}

Noise_Space :: enum u32 {
	Copy,
	Edit,
	World,
}

Edit_Op :: enum u32 {
	Add,
	Subtract,
	Intersect,
	Paint,
}

// Angles in degrees from flat. `bump` is how much of the bumps under the paint stay.
Paint :: struct {
	slope:         f32 `ui:"0,90"`,
	softness:      f32 `ui:"0,45"`,
	steep:         bool,
	breakup:       f32 `ui:"0,1"`,
	breakup_scale: f32 `ui:"0"`,
	bump:          f32 `ui:"0,1"`,
}

PAINT_DEFAULT :: Paint {
	slope         = 35,
	softness      = 5,
	breakup       = 0.15,
	breakup_scale = 1,
	bump          = 0.3,
}

Edit :: struct {
	primitive:          Primitive `ui:"-"`,
	op:                 Edit_Op,
	k:                  f32 `ui:"0,1"`,
	order:              i32,
	color:              Color,
	color_blend:        f32 `ui:"0,1"`,
	color_noise:        f32 `ui:"0,1"`,
	color_noise_scale:  f32 `ui:"0"`,
	color_hue:          f32 `ui:"0,1"`,
	normal_noise:       f32 `ui:"0"`,
	normal_noise_scale: f32 `ui:"0"`,
	noise_space:        Noise_Space,
	seed:               u32,
	displacement:       Displacement,
	repeat:             Repeat,
	paint:              Paint `ui:"-"`,
}

EDIT_DEFAULT :: Edit {
	primitive = Sphere{radius = 0.5},
	k = 0.1,
	color = {0.8, 0.8, 0.8},
	color_blend = 1,
	color_noise_scale = 4,
	normal_noise_scale = 4,
	displacement = DISPLACEMENT_DEFAULT,
	repeat = {count = 1},
	paint = PAINT_DEFAULT,
}

Primitive_Kind_Gpu :: enum u32 {
	Sphere,
	Box,
	Torus,
	Capsule,
	Cylinder,
}

Edit_Gpu :: struct {
	pos:                 Vec3,
	kind:                Primitive_Kind_Gpu,
	params:              Vec4,
	rot:                 Quat,
	color:               Color,
	op:                  Edit_Op,
	bound_half:          Vec3,
	k:                   f32,
	color_blend:         f32,
	color_noise:         f32,
	color_noise_scale:   f32,
	color_hue:           f32,
	normal_noise:        f32,
	normal_noise_scale:  f32,
	noise_space:         Noise_Space,
	seed:                u32,
	disp_kind:           Displacement_Kind,
	disp_amount:         f32,
	disp_scale:          f32,
	disp_gain:           f32,
	disp_octaves:        i32,
	disp_falloff:        f32,
	disp_step:           f32,
	rep_jitter:          f32,
	rep_count:           [3]i32,
	rep_density:         f32,
	rep_spacing:         Vec3,
	rep_offset:          f32,
	rep_clump:           f32,
	paint_lo:            f32,
	paint_hi:            f32,
	paint_breakup:       f32,
	paint_breakup_scale: f32,
	paint_bump:          f32,
	paint_steep:         b32,
	_pad:                f32,
}

#assert(size_of(Edit_Gpu) == 208)

edit_gpu_make :: proc(transform: Transform, edit: Edit) -> Edit_Gpu {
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
	gpu.paint_lo, gpu.paint_hi = paint_slope_range(edit.paint)
	gpu.paint_breakup = max(edit.paint.breakup, 0)
	gpu.paint_breakup_scale = max(edit.paint.breakup_scale, 0)
	gpu.paint_bump = clamp(edit.paint.bump, 0, 1)
	gpu.paint_steep = b32(edit.paint.steep)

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

// The normal's y is the cosine of the angle from flat, so the fade runs from the steeper
// angle's cosine to the flatter one's.
paint_slope_range :: proc(paint: Paint) -> (lo, hi: f32) {
	softness := max(paint.softness, 0)
	lo = math.cos(math.to_radians(clamp(paint.slope + softness, 0, 180)))
	hi = math.cos(math.to_radians(clamp(paint.slope - softness, 0, 180)))
	return lo, max(hi, lo + 1e-4)
}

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

repeat_grid :: proc(edit: Edit) -> (count: [3]i32, spacing: Vec3) {
	count = linalg.max(edit.repeat.count, 1)
	spacing = linalg.max(edit.repeat.spacing, 2 * edit_bounds(edit) * (1 + repeat_jitter(edit)))
	return
}

repeat_jitter :: proc(edit: Edit) -> f32 {
	return clamp(edit.repeat.jitter, 0, 0.9)
}

edit_repeat_bounds :: proc(edit: Edit) -> Vec3 {
	half_extents := edit_bounds(edit) * (1 + repeat_jitter(edit))
	count, spacing := repeat_grid(edit)
	for i in 0 ..< 3 do half_extents[i] += spacing[i] * f32(count[i] - 1) * 0.5
	return half_extents
}

edit_spawn :: proc(stuff: Stuff, pos: Vec3, edit: Edit) -> Thing {
	thing := ecs.spawn(stuff)
	ecs.set_part(stuff, thing, .Transform, Transform{pos = pos, rot = QUAT_IDENTITY})
	ecs.set_part(stuff, thing, .Edit, edit)
	return thing
}

primitive_scale :: proc(primitive: Primitive, axis: int, factor: f32) -> Primitive {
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
