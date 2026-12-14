package main

import "core:log"
import sdl "vendor:sdl3"

sdl_init :: proc() -> ^sdl.Window {
	if !sdl.Init({.VIDEO}) do log.panicf("SDL_Init failed: %s", sdl.GetError())

	window := sdl.CreateWindow("sdf-odin", 1280, 720, {.RESIZABLE, .HIGH_PIXEL_DENSITY})
	if window == nil do log.panicf("SDL_CreateWindow failed: %s", sdl.GetError())

	return window
}

sdl_destroy :: proc(window: ^sdl.Window) {
	sdl.DestroyWindow(window)
	sdl.Quit()
}

sdl_poll :: proc(events: ^[dynamic]sdl.Event) -> bool {
	clear(events)

	ev: sdl.Event
	for sdl.PollEvent(&ev) {
		#partial switch ev.type {
		case .QUIT:
			return false
		case .KEY_DOWN:
			if ev.key.key == sdl.K_ESCAPE do return false
		}

		append(events, ev)
	}

	return true
}
