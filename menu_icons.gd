class_name MenuIcons
extends RefCounted
## The small pictures of the pause menu and the settings (tools/draw_menu_icons.py).

const CELL := 11

static var _names: Array = []


static func picture(named: String) -> AtlasTexture:
	if _names.is_empty():
		_names = JSON.parse_string(FileAccess.get_file_as_string("res://data/menu_icons.json"))
	var made := AtlasTexture.new()
	made.atlas = load("res://assets/art/menu_icons.png")
	made.region = Rect2(maxi(0, _names.find(named)) * CELL, 0, CELL, CELL)
	return made


static func has(named: String) -> bool:
	picture(named)
	return named in _names
