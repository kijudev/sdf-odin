package game

import "../../libs/ecs"
import sdl "vendor:sdl3"

init :: proc(world: ^World, window: ^sdl.Window) {
	ecs.world_init(world)

	ecs.world_register_part(world, .Camera, Camera)
	ecs.world_register_part(world, .Transform, Transform)
	ecs.world_register_part(world, .Edit, Edit)
	ecs.world_register_part(world, .Light, Light)

	ecs.world_register_stash(world, .Platform, Platform)
	ecs.world_register_stash(world, .Renderer, Renderer)
	ecs.world_register_stash(world, .Ui, Ui)
	ecs.world_register_stash(world, .Settings, Settings)
	ecs.world_register_stash(world, .History, History)

	ecs.write_stash(world, .Platform, Platform).window = window
	renderer_init(ecs.write_stash(world, .Renderer, Renderer), window)

	ecs.history_init(ecs.write_stash(world, .History, History), HISTORY_MAX_STEPS)

	settings := ecs.write_stash(world, .Settings, Settings)
	settings^ = SETTINGS_DEFAULT

	ecs.world_schedule_exclusive(world, system_time, "time")
	ecs.world_schedule_exclusive(world, system_ui_begin, "ui_begin")
	ecs.world_schedule_exclusive(world, system_shortcuts, "shortcuts")
	ecs.world_schedule_exclusive(world, system_nudge, "nudge")
	ecs.world_schedule_exclusive(world, system_camera_look, "camera_look")
	ecs.world_schedule_exclusive(world, system_gizmo, "gizmo")
	ecs.world_schedule_exclusive(world, system_camera_pick, "camera_pick")
	ecs.world_schedule_exclusive(world, system_camera_move, "camera_move")
	ecs.world_schedule_exclusive(world, system_ui, "ui")
	ecs.world_schedule_exclusive(world, system_history, "history")
	ecs.world_schedule_exclusive(world, system_render, "render")

	spawn_asteroid_scene(ecs.stuff_make_unrestricted(world), settings)
}

frame :: proc(world: ^World, events: []sdl.Event) {
	list := &ecs.write_stash(world, .Platform, Platform).events
	clear(list)
	append(list, ..events)

	ecs.world_run_sync(world)
}

destroy :: proc(world: ^World) {
	ecs.history_destroy(ecs.write_stash(world, .History, History))
	renderer_destroy(ecs.write_stash(world, .Renderer, Renderer))
	delete(ecs.write_stash(world, .Platform, Platform).events)
	ecs.world_destroy(world)
}

spawn_asteroid_scene :: proc(stuff: Stuff, settings: ^Settings) {
	settings.sky = {
		sun_sharpness  = 3000,
		glow_strength  = 0.04,
		glow_sharpness = 48,
		fog_distance   = 140,
	}
	settings.march.max_dist = 200

	camera_spawn(stuff, {0, 5, 40}, {0, 0, 0})

	light_spawn(
		stuff,
		{},
		Light {
			kind = .Directional,
			dir = {0.8, 0.3, 0.5},
			color = {1.0, 0.96, 0.9},
			intensity = 1.6,
		},
	)
}
