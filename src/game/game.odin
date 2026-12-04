package game

import "../../libs/ecs"
import sdl "vendor:sdl3"

init :: proc(world: ^World, window: ^sdl.Window) {
	ecs.world_init(world)

	ecs.register_part(world, .Camera, Camera)
	ecs.register_part(world, .Transform, Transform)
	ecs.register_part(world, .Shape, Shape)
	ecs.register_part(world, .Light, Light)

	ecs.register_stash(world, .Window, Window)
	ecs.register_stash(world, .Time, Time)
	ecs.register_stash(world, .Events, Events, proc(stash: rawptr) {
		delete((^Events)(stash).list)
	})

	ecs.register_stash(world, .Renderer, Renderer, proc(stash: rawptr) {
		renderer_destroy((^Renderer)(stash))
	})

	ecs.register_stash(world, .Ui, Ui, proc(stash: rawptr) {
		imgui_inspector_destroy(&(^Ui)(stash).inspector)
	})

	ecs.register_stash(world, .Terrain, Terrain)
	ecs.register_stash(world, .Sky, Sky)
	ecs.register_stash(world, .Blend, Blend)
	ecs.register_stash(world, .March, March)

	ecs.write_stash(world, .Window, Window).handle = window
	renderer_init(ecs.write_stash(world, .Renderer, Renderer), window)
	imgui_inspector_init(&ecs.write_stash(world, .Ui, Ui).inspector)

	ecs.write_stash(world, .Terrain, Terrain)^ = TERRAIN_DEFAULT
	ecs.write_stash(world, .Sky, Sky)^ = SKY_DEFAULT
	ecs.write_stash(world, .Blend, Blend)^ = BLEND_DEFAULT
	ecs.write_stash(world, .March, March)^ = MARCH_DEFAULT

	ecs.world_schedule_exclusive(world, time_system, "time")
	ecs.world_schedule_exclusive(world, ui_begin_system, "ui_begin")
	ecs.world_schedule_exclusive(world, camera_look_system, "camera_look")
	ecs.world_schedule_exclusive(world, camera_pick_system, "camera_pick")
	ecs.world_schedule_exclusive(world, camera_move_system, "camera_move")
	ecs.world_schedule_exclusive(world, ui_system, "ui")
	ecs.world_schedule_exclusive(world, shader_reload_system, "shader_reload")
	ecs.world_schedule_exclusive(world, render_system, "render")

	spawn_initial_scene(ecs.stuff_make_unrestricted(world))
}

frame :: proc(world: ^World, events: []sdl.Event) {
	list := &ecs.write_stash(world, .Events, Events).list
	clear(list)
	append(list, ..events)

	ecs.world_run_sync(world)
	ecs.world_apply(world)
}

destroy :: proc(world: ^World) {
	ecs.world_destroy(world)
}

spawn_initial_scene :: proc(stuff: Stuff) {
	camera_spawn(stuff, {0, 1.5, 5}, {0, 0.5, 0})

	shape_spawn(stuff, {-0.6, 0.5, 0}, shape_sphere(0.5, {0.9, 0.3, 0.3}))
	shape_spawn(stuff, {0.6, 0.5, 0}, shape_sphere(0.5, {0.3, 0.5, 0.9}))

	light_spawn(
		stuff,
		{},
		Light {
			kind = .Directional,
			dir = {0.6, 0.8, 0.4},
			color = {1.0, 0.95, 0.85},
			intensity = 0.8,
		},
	)

	light_spawn(
		stuff,
		{0, 0.1, 1.2},
		Light{kind = .Point, color = {1.0, 0.5, 0.2}, intensity = 2.0},
	)
}
