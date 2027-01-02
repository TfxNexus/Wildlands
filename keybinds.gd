class_name Keybinds
extends RefCounted
## Rebindable keys. Changes are kept in GameSettings; Esc and 1-9 are fixed.
## KEY_NONE means no key by default (right click does it), but one can still be given.

const VERSION := 2  # of the default keys: see upgrade()
## Actions whose default changed in version 2 (D-039).
const CHANGED_IN_2: Array[String] = ["interact", "inventory", "eat", "drink", "heal", "clothes", "place", "cycle", "pickup"]

## Actions added after players may have given their default key to something else.
const ADDED := {"drop": KEY_Q, "map_zoom": KEY_X, "view_in": KEY_EQUAL, "view_out": KEY_MINUS, "build_shape": KEY_T, "build_kind": KEY_G, "build_page": KEY_V, "journal": KEY_J, "collection": KEY_K, "dive": KEY_H}

const NO_KEY := "none"
## Keys that are known by their sign, not by a word.
const SIGNS := {KEY_EQUAL: "+", KEY_MINUS: "-", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/", KEY_BACKSLASH: "\\",
	KEY_SEMICOLON: ";", KEY_APOSTROPHE: "'", KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_QUOTELEFT: "`",
	KEY_KP_ADD: "Num +", KEY_KP_SUBTRACT: "Num -", KEY_KP_MULTIPLY: "Num *", KEY_KP_DIVIDE: "Num /", KEY_KP_PERIOD: "Num ."}

# [action, label, default key]
const ACTIONS := [
	["move_up", "Move up", KEY_W], ["move_down", "Move down", KEY_S],
	["move_left", "Move left", KEY_A], ["move_right", "Move right", KEY_D],
	["sprint", "Run", KEY_SHIFT], ["interact", "Use", KEY_F],
	["attack", "Swing", KEY_SPACE], ["drop", "Drop", KEY_Q], ["place", "Place", KEY_NONE],
	["inventory", "Inventory", KEY_E], ["craft", "Craft", KEY_C],
	["map", "Map", KEY_M], ["map_zoom", "Map zoom", KEY_X], ["journal", "Journal", KEY_J], ["collection", "Collection", KEY_K],
	["view_in", "Zoom in", KEY_EQUAL], ["view_out", "Zoom out", KEY_MINUS],
	["smart_aim", "Aim help", KEY_Z], ["dive", "Dive / ride", KEY_H],
	["eat", "Eat", KEY_NONE], ["drink", "Sip", KEY_NONE],
	["heal", "Heal", KEY_NONE], ["clothes", "Wear", KEY_NONE],
	["cycle", "Pick piece", KEY_NONE],
	["build_shape", "Hammer: next shape", KEY_T], ["build_kind", "Hammer: next material", KEY_G],
	["build_page", "Hammer: house / furniture", KEY_V],
	["stats", "Stats", KEY_TAB], ["help", "Controls", KEY_F1],
	["creative", "Creative", KEY_B], ["restart", "Turn piece / restart", KEY_R],
]


static func apply() -> void:
	GameSettings.load_once()
	for entry: Array in ACTIONS:
		var action: String = entry[0]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		if key_of(action) == KEY_NONE:
			continue
		var event := InputEventKey.new()
		event.physical_keycode = key_of(action) as Key
		InputMap.action_add_event(action, event)


static func key_of(action: String) -> int:
	if GameSettings.keys.has(action):
		return int(GameSettings.keys[action])
	# someone who already gave Q or X to something else keeps it there
	if ADDED.has(action) and ADDED[action] in GameSettings.keys.values():
		return KEY_NONE
	for entry: Array in ACTIONS:
		if entry[0] == action:
			return entry[2]
	return KEY_NONE


static func name_of(action: String) -> String:
	var key := key_of(action)
	if key == KEY_NONE:
		return NO_KEY
	return SIGNS[key] if SIGNS.has(key) else OS.get_keycode_string(key as Key)


## Converts keys saved before version 2. Own choices are kept, except where the default
## changed or the key is now E or F. If that would leave two actions on one key, all
## keys go back to default.
static func upgrade(saved: Dictionary) -> Dictionary:
	var kept := {}
	for action: String in saved:
		if not CHANGED_IN_2.has(action) and not int(saved[action]) in [KEY_E, KEY_F]:
			kept[action] = saved[action]
	var used := {}
	for entry: Array in ACTIONS:
		var key := int(kept.get(entry[0], entry[2]))
		if ADDED.has(entry[0]) and not kept.has(entry[0]) and ADDED[entry[0]] in kept.values():
			continue
		if key != KEY_NONE and used.has(key):
			return {}
		used[key] = true
	return kept


static func reserved(key: int) -> bool:
	return key == KEY_ESCAPE or (key >= KEY_1 and key <= KEY_9)


## Gives `action` a key. Whoever had that key takes the old one, so nothing clashes.
static func bind(action: String, key: int) -> void:
	if reserved(key):
		return
	var old := key_of(action)
	for entry: Array in ACTIONS:
		if entry[0] != action and key_of(entry[0]) == key:
			GameSettings.keys[entry[0]] = old
	GameSettings.keys[action] = key
	GameSettings.save()
	apply()


static func reset() -> void:
	GameSettings.keys = {}
	GameSettings.save()
	apply()
