class_name Balance
extends RefCounted
## Survival numbers from res://data/balance.json, so they can be tuned without code changes.

const PATH := "res://data/balance.json"

static var _data: Dictionary = {}


static func section(name: String) -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = ItemDefs.load_json(PATH)
		if typeof(parsed) == TYPE_DICTIONARY:
			_data = parsed
	return _data.get(name, {})


static func num(name: String, key: String) -> float:
	var table := section(name)
	if not table.has(key):
		push_error("Missing %s.%s in %s" % [name, key, PATH])
	return float(table.get(key, 0.0))
