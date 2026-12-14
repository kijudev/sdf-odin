package game

import "../../libs/ecs"

Kind :: enum {
	Camera,
	Transform,
	Edit,
	Light,
	Platform,
	Renderer,
	Ui,
	Settings,
	History,
}

PART_KINDS :: bit_set[Kind]{.Camera, .Transform, .Edit, .Light}

World :: ecs.World(Kind)
Stuff :: ecs.Stuff(Kind)
Query :: ecs.Query(Kind)
Thing :: ecs.Thing
History :: ecs.History(Kind)
