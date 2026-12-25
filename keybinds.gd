class_name Keybinds
extends RefCounted
## Rebindable keys. Changes are kept in GameSettings; Esc and 1-9 are fixed.

# [action, label, default key]
const ACTIONS := [
	["move_up", "Move up", KEY_W], ["move_down", "Move down", KEY_S],
	["move_left", "Move left", KEY_A], ["move_right", "Move right", KEY_D],
	["sprint", "Run", KEY_SHIFT], ["interact", "Use", KEY_E],
	["attack", "Swing", KEY_SPACE], ["place", "Place", KEY_Q],
	["inventory", "Inventory", KEY_I], ["craft", "Craft", KEY_C],
	["map", "Map", KEY_M], ["smart_aim", "Smart aim", KEY_Z],
	["eat", "Eat", KEY_F], ["drink", "Sip", KEY_T],
	["heal", "Heal", KEY_H], ["clothes", "Wear", KEY_G],
	["cycle", "Pick piece", KEY_V], ["pickup", "Take back", KEY_X],
	["stats", "Stats", KEY_TAB], ["help", "Controls", KEY_F1],
	["creative", "Creative", KEY_B], ["restart", "Restart", KEY_R],
]


static func apply() -> void:
	GameSettings.load_once()
	for entry: Array in ACTIONS:
		var action: String = entry[0]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var event := InputEventKey.new()
		event.physical_keycode = key_of(action) as Key
		InputMap.action_add_event(action, event)


static func key_of(action: String) -> int:
	if GameSettings.keys.has(action):
		return int(GameSettings.keys[action])
	for entry: Array in ACTIONS:
		if entry[0] == action:
			return entry[2]
	return KEY_NONE


static func name_of(action: String) -> String:
	return OS.get_keycode_string(key_of(action) as Key)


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
