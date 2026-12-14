package main

import "core:log"
import "game"
import "schema"
import "tools"
import sdl "vendor:sdl3"

main :: proc() {
	context.logger = log.create_console_logger()

	window := sdl_init()
	defer sdl_destroy(window)

	world: schema.World
	game.init(&world, window)
	defer game.destroy(&world)

	tools.init(&world)
	defer tools.destroy(&world)

	schedule(&world)

	events := make([dynamic]sdl.Event)
	defer delete(events)

	for sdl_poll(&events) {
		game.frame(&world, events[:])
		free_all(context.temp_allocator)
	}
}
