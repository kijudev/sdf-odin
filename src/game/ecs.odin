package game

import "../../libs/ecs"

Kind :: enum {
	// parts
	Camera,
	Transform,
	Shape,
	Light,

	// stashes
	Window,
	Time,
	Events,
	Renderer,
	Ui,
	Terrain,
	Sky,
	Blend,
	March,
}

PART_KINDS :: bit_set[Kind]{.Camera, .Transform, .Shape, .Light}

World :: ecs.World(Kind)
Stuff :: ecs.Stuff(Kind)
Query :: ecs.Query(Kind)
Thing :: ecs.Thing
