class_name GameSettings
extends RefCounted
## Volume, fullscreen, map and key settings, remembered in user://settings.cfg (separate from the save game).

const STEPS := 10  # volume goes from 0 to 10

static var path := "user://settings.cfg"  # a variable so the tests can use their own
static var music := STEPS
static var effects := STEPS
static var fullscreen := false
static var shake := 5           # screen shake, 0 (off) to STEPS
static var coordinates := true  # shown under the corner map
static var minimap_zoom := 1    # step in Minimap.SMALL_ZOOMS
static var view := 1            # zoom step in ViewZoom.NAMES
static var interface_size := 1  # step in ViewZoom.INTERFACE_NAMES
static var aim_help := 1        # step in Aim.HELP_NAMES
static var lean := true         # the camera leans towards the pointer
static var favourites := []     # what is starred in the creative panel: "item:wood", "tile:WALL"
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
	shake = clampi(int(file.get_value("display", "shake", 5)), 0, STEPS)
	coordinates = bool(file.get_value("display", "coordinates", true))
	minimap_zoom = clampi(int(file.get_value("display", "minimap_zoom", 1)), 0, 2)
	view = clampi(int(file.get_value("display", "view", 1)), 0, 2)
	interface_size = clampi(int(file.get_value("display", "interface_size", 1)), 0, 2)
	aim_help = clampi(int(file.get_value("input", "aim_help", 1)), 0, 2)
	lean = bool(file.get_value("display", "lean", true))
	favourites = file.get_value("creative", "favourites", [])
	keys = file.get_value("input", "keys", {})
	if int(file.get_value("input", "version", 1)) < Keybinds.VERSION:
		keys = Keybinds.upgrade(keys)


static func save() -> void:
	var file := ConfigFile.new()
	file.set_value("audio", "music", music)
	file.set_value("audio", "effects", effects)
	file.set_value("display", "fullscreen", fullscreen)
	file.set_value("display", "coordinates", coordinates)
	file.set_value("display", "shake", shake)
	file.set_value("display", "minimap_zoom", minimap_zoom)
	file.set_value("display", "view", view)
	file.set_value("display", "interface_size", interface_size)
	file.set_value("display", "lean", lean)
	file.set_value("creative", "favourites", favourites)
	file.set_value("input", "aim_help", aim_help)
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
