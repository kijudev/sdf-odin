package game

import "../../libs/ecs"

Light_Kind :: enum u32 {
	Directional,
	Point,
}

Light :: struct {
	kind:      Light_Kind,
	dir:       Vec3,
	color:     Color,
	intensity: f32 `ui:"0,10"`,
}

LIGHT_DEFAULT :: Light {
	kind      = .Point,
	color     = {1, 1, 1},
	intensity = 1,
}

light_spawn :: proc(stuff: Stuff, pos: Vec3, light: Light) -> Thing {
	thing := ecs.spawn(stuff)

	ecs.set_part(stuff, thing, .Transform, Transform{pos = pos, rot = QUAT_IDENTITY})
	ecs.set_part(stuff, thing, .Light, light)

	return thing
}
