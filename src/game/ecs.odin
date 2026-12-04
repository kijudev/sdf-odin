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
STASH_KINDS :: bit_set[Kind]{.Window, .Time, .Events, .Renderer, .Ui, .Terrain, .Sky, .Blend, .March}

Stage :: enum {
	Input,
	Update,
	Render,
}

World :: ecs.World(Kind, Stage)
Stuff :: ecs.Stuff(Kind, Stage)
Query :: ecs.Query(Kind, Stage)
Thing :: ecs.Thing
