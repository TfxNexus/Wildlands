class_name SaveSystem
extends RefCounted
## Writes and reads the save file (JSON). A missing, damaged or unknown-version file is
## reported as an error message; it never crashes the game.

const VERSION := 4      # save format: when it changes, add a step to _migrate()
const OLDEST := 2       # older saves used a different map and can't be converted
const WORLD_GEN := 3    # bump if a seed would produce a different map (1: packed, 2: no moisture)

## A variable so the tests can use their own file and leave your real save alone.
static var path := "user://save.json"


static func has_save() -> bool:
	return FileAccess.file_exists(path)


## Returns true on success. Writes a temporary file first, so a crash can't leave half a save.
static func write(data: Dictionary) -> bool:
	# keep a copy of a file we can't read instead of destroying it
	if has_save() and read()["error"] != "":
		DirAccess.rename_absolute(path, path + ".bak")
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t", true, true))
	var failed := file.get_error() != OK
	file.close()
	if failed:
		return false
	return DirAccess.rename_absolute(tmp, path) == OK


## Returns {"error": String, "data": Dictionary}. "error" is "" when the data is usable.
static func read() -> Dictionary:
	if not has_save():
		return {"error": "No save found", "data": {}}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {"error": "Save file is damaged", "data": {}}
	var data: Variant = _migrate(json.data)
	var error := _check(data)
	return {"error": error, "data": data if error == "" else {}}


## Upgrades an older save one version at a time. The file changes only on the next save.
static func _migrate(data: Variant) -> Variant:
	if typeof(data) != TYPE_DICTIONARY or not _is_number(data.get("version")):
		return data
	var version := int(data["version"])
	if version < OLDEST or version >= VERSION:
		return data
	if version == 2:  # v3 records which world generator made the map
		data["world_gen"] = 1
		version = 3
	if version == 3:  # v4 adds thirst, stamina, warmth, effects, clothing and totals
		data.merge({"thirst": 100.0, "stamina": 100.0, "warmth": 50.0, "poison": 0.0,
			"well_fed": 0.0, "worn": "", "totals": {}})
		version = 4
	data["version"] = version
	return data


static func _check(data: Variant) -> String:
	const DAMAGED := "Save file is damaged"
	if typeof(data) != TYPE_DICTIONARY or not _is_number(data.get("version")):
		return DAMAGED
	if int(data["version"]) != VERSION:
		return "Save is from another version"
	if not _is_number(data.get("world_gen")) or int(data["world_gen"]) < 1 or int(data["world_gen"]) > WORLD_GEN:
		return "Save is from another version" if data.has("world_gen") else DAMAGED
	for key in ["seed", "day", "time", "health", "hunger", "thirst", "stamina", "warmth", "poison", "well_fed"]:
		if not _is_number(data.get(key)):
			return DAMAGED
	if float(data["health"]) <= 0.0:
		return DAMAGED
	if not _is_row(data.get("player"), 2) or not _is_row(data.get("facing"), 2):
		return DAMAGED
	for key in ["play_seconds", "slimes_slain", "rabbits_hunted"]:  # optional
		if not _is_number(data.get(key, 0)):
			return DAMAGED
	if typeof(data.get("explored", "")) != TYPE_STRING:  # optional (M12)
		return DAMAGED
	var chests: Variant = data.get("chests", [])
	if typeof(chests) != TYPE_ARRAY:
		return DAMAGED
	for row in chests:
		if not _is_row(row, 2):
			return DAMAGED
	if typeof(data.get("worn")) != TYPE_STRING or typeof(data.get("totals")) != TYPE_DICTIONARY:
		return DAMAGED
	for value in data["totals"].values():
		if not _is_number(value):
			return DAMAGED
	var inventory: Variant = data.get("inventory")
	if typeof(inventory) != TYPE_DICTIONARY:
		return DAMAGED
	for count in inventory.values():
		if not _is_number(count):
			return DAMAGED
	for key in ["tiles", "regrow", "enemies"]:
		var rows: Variant = data.get(key)
		if typeof(rows) != TYPE_ARRAY:
			return DAMAGED
		for row in rows:
			if not _is_row(row, 3):
				return DAMAGED
	return ""


static func _is_number(value: Variant) -> bool:
	return (typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT) and is_finite(float(value))


## True if value is an array of exactly `size` numbers.
static func _is_row(value: Variant, size: int) -> bool:
	if typeof(value) != TYPE_ARRAY or value.size() != size:
		return false
	for item in value:
		if not _is_number(item):
			return false
	return true
