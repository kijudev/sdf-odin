package game

Settings :: struct {
	sky:   Sky,
	march: March,
}

SETTINGS_DEFAULT :: Settings {
	sky   = SKY_DEFAULT,
	march = MARCH_DEFAULT,
}
