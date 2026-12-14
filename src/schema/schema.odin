package schema

import "../../libs/ecs"

Kind :: enum {
	// Parts:
	Camera,
	Transform,
	Edit,
	Light,

	// Stashes:
	Platform,
	Renderer,
	Settings,

	// Tool stashes:
	Ui,
	History,
}

PART_KINDS :: bit_set[Kind]{.Camera, .Transform, .Edit, .Light}
STASH_KINDS :: bit_set[Kind]{.Platform, .Renderer, .Settings, .Ui, .History}

World :: ecs.World(Kind)
Stuff :: ecs.Stuff(Kind)
Query :: ecs.Query(Kind)
Thing :: ecs.Thing
