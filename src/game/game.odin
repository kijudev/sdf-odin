package game

import "../../libs/ecs"
import sdl "vendor:sdl3"

init :: proc(world: ^World, window: ^sdl.Window) {
	ecs.world_init(world)

	ecs.world_register_part(world, .Camera, Camera)
	ecs.world_register_part(world, .Transform, Transform)
	ecs.world_register_part(world, .Edit, Edit)
	ecs.world_register_part(world, .Light, Light)

	ecs.world_register_stash(world, .Platform, Platform, proc(stash: rawptr) {
		delete((^Platform)(stash).events)
	})

	ecs.world_register_stash(world, .Renderer, Renderer, proc(stash: rawptr) {
		renderer_destroy((^Renderer)(stash))
	})

	ecs.world_register_stash(world, .Ui, Ui)

	ecs.world_register_stash(world, .Settings, Settings)

	ecs.write_stash(world, .Platform, Platform).window = window
	renderer_init(ecs.write_stash(world, .Renderer, Renderer), window)

	ecs.write_stash(world, .Settings, Settings)^ = SETTINGS_DEFAULT

	ecs.world_schedule_exclusive(world, time_system, "time")
	ecs.world_schedule_exclusive(world, ui_begin_system, "ui_begin")
	ecs.world_schedule_exclusive(world, camera_look_system, "camera_look")
	ecs.world_schedule_exclusive(world, gizmo_system, "gizmo")
	ecs.world_schedule_exclusive(world, camera_pick_system, "camera_pick")
	ecs.world_schedule_exclusive(world, camera_move_system, "camera_move")
	ecs.world_schedule_exclusive(world, ui_system, "ui")
	ecs.world_schedule_exclusive(world, render_system, "render")

	spawn_initial_scene(ecs.stuff_make_unrestricted(world))
}

frame :: proc(world: ^World, events: []sdl.Event) {
	list := &ecs.write_stash(world, .Platform, Platform).events
	clear(list)
	append(list, ..events)

	ecs.world_run_sync(world)
	ecs.world_apply(world)
}

destroy :: proc(world: ^World) {
	ecs.world_destroy(world)
}

spawn_initial_scene :: proc(stuff: Stuff) {
	camera_spawn(stuff, {0, 6, 5}, {0, 0.5, 0})

	// Grassy hills, rock on the steep sides and a little snow on the highest tops. Sunk by
	// half its height, so the average ground is near y = 0.
	hills := TERRAIN_PATCH_DEFAULT
	hills.height = 10
	hills.falloff = 4
	hills.scale = 0.04
	hills.gain = 0.5
	hills.grass = {0.22, 0.4, 0.12}
	hills.rock = {0.34, 0.3, 0.26}
	hills.rock_slope = 0.75
	hills.snow = {0.93, 0.95, 0.98}
	hills.snow_height = 6.5

	edit_spawn(
		stuff,
		{0, -5, 0},
		{
			primitive = hills,
			k = 0.1,
			color_blend = 1,
			color_noise = 0.35,
			color_noise_scale = 0.5,
			color_hue = 0.08,
		},
	)

	edit_spawn(stuff, {-0.6, 0.5, 0}, {primitive = Sphere{0.5}, k = 0.1, color = {0.9, 0.3, 0.3}, color_blend = 1})
	edit_spawn(stuff, {0.6, 0.5, 0}, {primitive = Sphere{0.5}, k = 0.1, color = {0.3, 0.5, 0.9}, color_blend = 1})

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
}
