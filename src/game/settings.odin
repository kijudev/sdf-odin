package game

// Everything the scene window edits. Only the renderer reads it.
Settings :: struct {
	sky:   Sky,
	march: March,
}

SETTINGS_DEFAULT :: Settings {
	sky   = SKY_DEFAULT,
	march = MARCH_DEFAULT,
}
