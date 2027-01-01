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


## The colour of a piece by how good a find it is (0 is ordinary).
static func quality_color(make: int) -> Color:
	var quality := Gear.quality(make)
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
		drop["quality"] = Gear.found(String(drop.get("item", "")), int(rarity(String(entry.get("rarity", "common"))).get("quality", 0)))
		if ItemDefs.is_gear(String(drop.get("item", ""))):   # a table may list a piece twice: you get the better one
			var twins := out.filter(func(other: Dictionary) -> bool: return other["item"] == drop["item"])
			if not twins.is_empty():
				if Gear.rank(drop["quality"]) > Gear.rank(twins[0]["quality"]):
					twins[0]["quality"] = drop["quality"]
				continue
		out.append(drop)
	return out
