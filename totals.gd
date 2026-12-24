class_name Totals
extends RefCounted
## All-time totals across every run, kept in their own file (not in the save).
## The current run's numbers live in GameState.totals.

## A variable so the tests can use their own file.
static var path := "user://totals.json"

static var _all: Dictionary = {}
static var _loaded_from := ""


static func all() -> Dictionary:
	if _loaded_from != path:
		_loaded_from = path
		_all = {}
		if FileAccess.file_exists(path):
			var json := JSON.new()
			if json.parse(FileAccess.get_file_as_string(path)) == OK and typeof(json.data) == TYPE_DICTIONARY:
				for key in json.data:
					if typeof(json.data[key]) == TYPE_FLOAT:
						_all[key] = json.data[key]
	return _all


static func add(key: String, amount: float = 1.0) -> void:
	all()[key] = float(_all.get(key, 0.0)) + amount


## For records such as the most days survived.
static func best(key: String, value: float) -> void:
	all()[key] = maxf(float(_all.get(key, 0.0)), value)


static func save() -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(all(), "\t"))
