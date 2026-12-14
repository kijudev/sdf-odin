package tools

import "../../libs/ecs"
import "../game"
import sdl "vendor:sdl3"

Kind :: game.Kind
World :: game.World
Stuff :: game.Stuff
Thing :: game.Thing
Vec2 :: game.Vec2
Vec3 :: game.Vec3
Quat :: game.Quat
History :: ecs.History(Kind)

init :: proc(world: ^World) {
	ecs.world_register_stash(world, .Ui, Ui)
	ecs.world_register_stash(world, .History, History)

	ecs.history_init(ecs.write_stash(world, .History, History), HISTORY_MAX_STEPS)

	renderer := ecs.get_stash(world, .Renderer, game.Renderer)
	ui_init(renderer.device, renderer.window)
}

destroy :: proc(world: ^World) {
	_ = sdl.WaitForGPUIdle(ecs.get_stash(world, .Renderer, game.Renderer).device)
	ui_destroy()
	ecs.history_destroy(ecs.write_stash(world, .History, History))
}
