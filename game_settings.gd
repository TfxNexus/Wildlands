class_name GameSettings
extends RefCounted
## Volume and fullscreen, remembered in user://settings.cfg (separate from the save game).

const STEPS := 10  # volume goes from 0 to 10

static var path := "user://settings.cfg"  # a variable so the tests can use their own
static var music := STEPS
static var effects := STEPS
static var fullscreen := false
static var keys := {}  # action -> physical keycode, only the rebound ones (see keybinds.gd)
static var _loaded := false


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return  # first run: keep the defaults
	music = clampi(int(file.get_value("audio", "music", STEPS)), 0, STEPS)
	effects = clampi(int(file.get_value("audio", "effects", STEPS)), 0, STEPS)
	fullscreen = bool(file.get_value("display", "fullscreen", false))
	keys = file.get_value("input", "keys", {})
	if int(file.get_value("input", "version", 1)) < Keybinds.VERSION:
		keys = Keybinds.upgrade(keys)


static func save() -> void:
	var file := ConfigFile.new()
	file.set_value("audio", "music", music)
	file.set_value("audio", "effects", effects)
	file.set_value("display", "fullscreen", fullscreen)
	file.set_value("input", "keys", keys)
	file.set_value("input", "version", Keybinds.VERSION)
	file.save(path)


static func apply_audio() -> void:
	_set_bus("Music", music)
	_set_bus("Effects", effects)


static func apply_display() -> void:
	var is_full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if fullscreen != is_full:
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


## Creates the audio bus if needed and sets its volume.
static func _set_bus(bus_name: String, steps: int) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_mute(index, steps == 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(float(steps) / STEPS, 0.001)))
