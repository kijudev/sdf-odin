package main

import "../libs/ecs"
import "game"
import "schema"
import "tools"

schedule :: proc(world: ^schema.World) {
	ecs.world_schedule_exclusive(world, game.system_time, "time")
	ecs.world_schedule_exclusive(world, tools.system_ui_begin, "ui_begin")
	ecs.world_schedule_exclusive(world, tools.system_shortcuts, "shortcuts")
	ecs.world_schedule_exclusive(world, tools.system_nudge, "nudge")
	ecs.world_schedule_exclusive(world, game.system_camera_look, "camera_look")
	ecs.world_schedule_exclusive(world, tools.system_wireframe, "wireframe")
	ecs.world_schedule_exclusive(world, tools.system_gizmo, "gizmo")
	ecs.world_schedule_exclusive(world, tools.system_select, "select")
	ecs.world_schedule_exclusive(world, game.system_camera_move, "camera_move")
	ecs.world_schedule_exclusive(world, tools.system_ui, "ui")
	ecs.world_schedule_exclusive(world, tools.system_history, "history")
	ecs.world_schedule_exclusive(world, game.system_render, "render")
}
