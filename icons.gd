class_name Icons
extends RefCounted
## Item and status icons, looked up by name. An item's icon has the item's id.
## The sheet and its list of names are made by tools/build_icons.py.

const PATH := "res://assets/art/pack/icon_grid.png"
const NAMES_PATH := "res://data/icons.json"
const SIZE := 16
const COLUMNS := 16

static var _cells := {}     # name -> place in the grid, counted row by row
static var _textures := {}  # name -> AtlasTexture


static func has(icon: String) -> bool:
	if _cells.is_empty():
		var names: Variant = ItemDefs.load_json(NAMES_PATH)
		if names is Array:
			for i in names.size():
				_cells[String(names[i])] = i
	return _cells.has(icon)


## Where an icon is in the sheet. An unknown name gives the first one.
static func region(icon: String) -> Rect2:
	var at: int = _cells[icon] if has(icon) else 0
	return Rect2(at % COLUMNS * SIZE, at / COLUMNS * SIZE, SIZE, SIZE)


static func texture(icon: String) -> AtlasTexture:
	if not _textures.has(icon):
		var made := AtlasTexture.new()
		made.atlas = load(PATH)
		made.region = region(icon)
		_textures[icon] = made
	return _textures[icon]
