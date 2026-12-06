package game

import "../../libs/ecs"

Kind :: enum {
	// parts
	Camera,
	Transform,
	Primitive,
	Light,

	// stashes
	Platform,
	Renderer,
	Ui,
	Settings,
}

PART_KINDS :: bit_set[Kind]{.Camera, .Transform, .Primitive, .Light}

World :: ecs.World(Kind)
Stuff :: ecs.Stuff(Kind)
Query :: ecs.Query(Kind)
Thing :: ecs.Thing
