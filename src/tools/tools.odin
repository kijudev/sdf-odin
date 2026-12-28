package tools

import "../../libs/ecs"
import "../game"
import "../schema"
import sdl "vendor:sdl3"

Kind :: schema.Kind
World :: schema.World
Stuff :: schema.Stuff
Thing :: schema.Thing
Vec2 :: game.Vec2
Vec3 :: game.Vec3
Quat :: game.Quat
History :: ecs.History(Kind)

init :: proc(world: ^World) {
	ecs.world_register_stash(world, .Ui, Ui)
	ecs.world_register_stash(world, .History, History)

	ui := ecs.write_stash(world, .Ui, Ui)
	ui.show_outliner = true
	ui.show_inspector = true
	ui.wireframe_color = hex_to_rgb(UI_GREY)
	ui.wireframe_color.a = WIRE_ALPHA

	ecs.history_init(ecs.write_stash(world, .History, History), HISTORY_MAX_STEPS)

	renderer := ecs.get_stash(world, .Renderer, game.Renderer)
	ui_init(renderer.device, renderer.window)
}

destroy :: proc(world: ^World) {
	_ = sdl.WaitForGPUIdle(ecs.get_stash(world, .Renderer, game.Renderer).device)
	ui_destroy()
	ecs.history_destroy(ecs.write_stash(world, .History, History))
}
