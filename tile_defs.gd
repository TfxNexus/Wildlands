class_name TileDefs
extends RefCounted
## Tile properties from data/tiles.json. Ids are stored in save files: never renumber them.

const PATH := "res://data/tiles.json"

static var _by_id := {}
static var _ids := {}  # name -> id


static func _load() -> void:
	if not _by_id.is_empty():
		return
	for def: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(PATH)):
		_by_id[int(def["id"])] = def
		_ids[String(def["name"])] = int(def["id"])


static func exists(type: int) -> bool:
	_load()
	return _by_id.has(type)


static func has_name(tile_name: String) -> bool:
	_load()
	return _ids.has(tile_name)


static func id_of(tile_name: String) -> int:
	_load()
	assert(_ids.has(tile_name), "Unknown tile: " + tile_name)
	return _ids[tile_name]


## Every tile, in the order of their ids.
static func names() -> Array[String]:
	_load()
	var out: Array[String] = []
	out.assign(_ids.keys())
	return out


static func get_def(type: int) -> Dictionary:
	_load()
	return _by_id.get(type, _by_id[0])


static func is_walkable(type: int) -> bool:
	return get_def(type)["walkable"]


## Walls, windows, doors, fences, gates and some furniture: their picture goes by what is beside them.
static func joins_up(def: Dictionary) -> bool:
	return def.get("connects", false) or def.get("fence", false) or def.has("joins") or def.has("turns")


## A door or gate of any material: open to the player, closed to creatures.
static func is_door(type: int) -> bool:
	return get_def(type).get("door", false)


## What pressing E does to this tile (see data/tiles.json), or {} if nothing.
static func harvest(type: int) -> Dictionary:
	return get_def(type).get("harvest", {})
