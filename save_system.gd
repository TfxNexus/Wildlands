class_name SaveSystem
extends RefCounted
## Writes and reads the save file (JSON). A missing, damaged or unknown-version file is
## reported as an error message; it never crashes the game.

const VERSION := 2  # bump if the format or world generation changes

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
	var error := _check(json.data)
	return {"error": error, "data": json.data if error == "" else {}}


static func _check(data: Variant) -> String:
	const DAMAGED := "Save file is damaged"
	if typeof(data) != TYPE_DICTIONARY or not _is_number(data.get("version")):
		return DAMAGED
	if int(data["version"]) != VERSION:
		return "Save is from another version"
	for key in ["seed", "day", "time", "health", "hunger"]:
		if not _is_number(data.get(key)):
			return DAMAGED
	if float(data["health"]) <= 0.0:
		return DAMAGED
	if not _is_row(data.get("player"), 2) or not _is_row(data.get("facing"), 2):
		return DAMAGED
	for key in ["play_seconds", "slimes_slain", "rabbits_hunted"]:  # optional
		if not _is_number(data.get(key, 0)):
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
