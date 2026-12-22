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


static func id_of(tile_name: String) -> int:
	_load()
	assert(_ids.has(tile_name), "Unknown tile: " + tile_name)
	return _ids[tile_name]


static func get_def(type: int) -> Dictionary:
	_load()
	return _by_id.get(type, _by_id[0])


static func is_walkable(type: int) -> bool:
	return get_def(type)["walkable"]


## What pressing E does to this tile (see data/tiles.json), or {} if nothing.
static func harvest(type: int) -> Dictionary:
	return get_def(type).get("harvest", {})


## Rows of terrain.png used by ordinary ground tiles.
static func ground_rows() -> Array[int]:
	_load()
	var rows: Array[int] = []
	for def: Dictionary in _by_id.values():
		if typeof(def["ground"]) != TYPE_STRING and not rows.has(int(def["ground"])):
			rows.append(int(def["ground"]))
	return rows
