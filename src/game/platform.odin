package game

import "../../libs/ecs"
import sdl "vendor:sdl3"

Platform :: struct {
	window:     ^sdl.Window,
	events:     [dynamic]sdl.Event,
	dt:         f32,
	t:          f32,
	last_ticks: u64,

	// Set when a tool takes the keyboard, so the game ignores held keys.
	keyboard_captured: bool,
}

system_time :: proc(stuff: Stuff) {
	platform := ecs.write_stash(stuff, .Platform, Platform)

	now := sdl.GetTicksNS()
	platform.dt = platform.last_ticks == 0 ? 0 : f32(now - platform.last_ticks) / 1e9
	platform.t = f32(now) / 1e9
	platform.last_ticks = now
}
