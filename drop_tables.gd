class_name DropTables
extends RefCounted
## What creatures, slimes and chests give, from data/drops.json. A table is a list of
## {"item", "min", "max", "chance", "rarity"}. The rarity decides how good found gear is.

const PATH := "res://data/drops.json"

static var _data: Dictionary = {}


static func _load() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = ItemDefs.load_json(PATH)
		if typeof(parsed) == TYPE_DICTIONARY:
			_data = parsed
	return _data


static func tables() -> Dictionary:
	return _load().get("tables", {})


static func rarity(id: String) -> Dictionary:
	return _load().get("rarities", {}).get(id, {})


## The colour of a quality level (0 is ordinary).
static func quality_color(quality: int) -> Color:
	var id := "epic" if quality >= 2 else ("rare" if quality == 1 else "common")
	return Color(String(rarity(id).get("color", "f4efe6")))


## Rolls a table. Returns drops in the form Gathering.give() takes.
static func roll(table: String) -> Array:
	var out: Array = []
	for entry: Dictionary in tables().get(table, []):
		if randf() >= float(entry.get("chance", 1.0)):
			continue
		var drop := entry.duplicate()
		drop.erase("chance")  # already rolled
		drop["quality"] = int(rarity(String(entry.get("rarity", "common"))).get("quality", 0))
		out.append(drop)
	return out
