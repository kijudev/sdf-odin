package game

import "../../libs/ecs"

Kind :: enum {
	// parts
	Camera,
	Transform,
	Edit,
	Light,

	// stashes
	Platform,
	Renderer,
	Ui,
	Settings,
}

PART_KINDS :: bit_set[Kind]{.Camera, .Transform, .Edit, .Light}

World :: ecs.World(Kind)
Stuff :: ecs.Stuff(Kind)
Query :: ecs.Query(Kind)
Thing :: ecs.Thing
