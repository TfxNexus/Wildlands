class_name GameSettings
extends RefCounted
## Everything in the settings menu, plus map, creative and key choices, remembered in
## user://settings.cfg (separate from the save game). To add one: a variable, a line in SAVED,
## and a row in SettingsPanel.PAGES with a picture in tools/draw_menu_icons.py.

const STEPS := 100    # what goes from nothing to everything is a percentage
const VERSION := 2    # 1: volume and shake went from 0 to 10
const NO_LIMIT := 241 # max_fps
const COLOUR_MODES: Array[String] = ["Off", "Red (protan)", "Green (deutan)", "Blue (tritan)"]
const RAIDS: Array[String] = ["Off", "Normal", "Hard"]
const BACKDROPS: Array[String] = ["Blur", "Dark", "Clear"]
## name: [section in the file, default, least, most]. Without numbers it is on or off.
const SAVED := {
	"master": ["audio", 100, 0, STEPS], "music": ["audio", 100, 0, STEPS], "effects": ["audio", 100, 0, STEPS],
	"mute_away": ["audio", false],
	"fullscreen": ["display", false], "vsync": ["display", true], "max_fps": ["display", NO_LIMIT, 30, NO_LIMIT],
	"view": ["display", 1, 0, 2], "interface_size": ["display", 1, 0, 2], "backdrop": ["display", 0, 0, 2],
	"show_fps": ["display", false], "shake": ["display", 50, 0, STEPS], "lean": ["display", true],
	"sway": ["display", true], "coordinates": ["display", true], "minimap_zoom": ["display", 1, 0, 2],
	"minimap": ["display", true], "places": ["display", true], "hint": ["display", true], "vignette": ["display", true],
	"brightness": ["colour", 100, 50, 150], "contrast": ["colour", 100, 50, 150],
	"saturation": ["colour", 100, 0, 200], "colour_mode": ["colour", 0, 0, 3],
	"colour_help": ["colour", 100, 0, STEPS], "flashes": ["colour", false],
	"aim_help": ["input", 1, 0, 2], "run_toggle": ["input", false], "pause_away": ["input", false],
	"break_walls": ["game", true], "food_spoils": ["game", false], "raids": ["game", 1, 0, 2],
	"seasons": ["game", true],
	"events": ["game", true], "craft_pictures": ["menus", false],
}

static var path := "user://settings.cfg"  # a variable so the tests can use their own
static var master := 100
static var music := 100
static var effects := 100
static var mute_away := false   # silent while another window is in front
static var fullscreen := false
static var vsync := true
static var max_fps := NO_LIMIT
static var view := 1            # zoom step in ViewZoom.NAMES
static var interface_size := 1  # step in ViewZoom.INTERFACE_NAMES
static var backdrop := 0        # behind the menus, in BACKDROPS
static var show_fps := false
static var shake := 50          # screen shake
static var lean := true         # the camera leans towards the pointer
static var sway := true         # plants move in the wind
static var coordinates := true  # shown under the corner map
static var minimap_zoom := 1    # step in Minimap.SMALL_ZOOMS
static var minimap := true
static var places := true       # icons of found places on both maps
static var hint := true         # "F1 Controls" in the corner
static var vignette := true     # the darker edge of the screen
static var brightness := 100
static var contrast := 100
static var saturation := 100
static var colour_mode := 0     # in COLOUR_MODES
static var colour_help := 100   # how strongly colours are shifted for it
static var flashes := false     # true: fewer flashes
static var aim_help := 1        # step in Aim.HELP_NAMES
static var run_toggle := false  # press to run instead of holding the key
static var pause_away := false  # pause when another window comes to the front
static var break_walls := true  # slimes gnaw through wood, see siege.gd
static var food_spoils := false # fresh food goes bad, see kitchen.gd
static var raids := 1           # in RAIDS, see raids.gd
static var events := true       # falling stars, herds and so on, see world_events.gd
static var seasons := true      # off: always summer, see seasons.gd
static var craft_pictures := false   # the crafting window without names, see craft_menu.gd
static var favourites := []     # what is starred in the creative panel: "item:wood", "tile:WALL"
static var keys := {}  # action -> physical keycode, only the rebound ones (see keybinds.gd)
static var _loaded := false


static func read(named: String) -> Variant:
	return _me().get(named)


## Sets one by name, kept between its least and most.
static func change(named: String, value: Variant) -> void:
	var rule: Array = SAVED[named]
	_me().set(named, clampi(int(value), rule[2], rule[3]) if rule.size() > 2 else bool(value))


static func _me() -> GDScript:
	return load("res://game_settings.gd")


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return  # first run: keep the defaults
	var old := int(file.get_value("general", "version", 1)) < 2
	for named: String in SAVED:
		var rule: Array = SAVED[named]
		var value: Variant = file.get_value(rule[0], named, null)
		if value == null:
			value = rule[1]
		elif old and named in ["music", "effects", "shake"]:
			value = int(value) * 10
		change(named, value)
	favourites = file.get_value("creative", "favourites", [])
	keys = file.get_value("input", "keys", {})
	if int(file.get_value("input", "version", 1)) < Keybinds.VERSION:
		keys = Keybinds.upgrade(keys)


static func save() -> void:
	var file := ConfigFile.new()
	file.set_value("general", "version", VERSION)
	for named: String in SAVED:
		file.set_value(SAVED[named][0], named, read(named))
	file.set_value("creative", "favourites", favourites)
	file.set_value("input", "keys", keys)
	file.set_value("input", "version", Keybinds.VERSION)
	file.save(path)


static func apply_audio() -> void:
	_set_bus("Master", master)
	_set_bus("Music", music)
	_set_bus("Effects", effects)


static func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var is_full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if fullscreen != is_full:
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	var wanted := DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != wanted:
		DisplayServer.window_set_vsync_mode(wanted)
	Engine.max_fps = 0 if max_fps >= NO_LIMIT else max_fps


## Creates the audio bus if needed and sets its volume.
static func _set_bus(bus_name: String, percent: int) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_mute(index, percent == 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(float(percent) / STEPS, 0.001)))
