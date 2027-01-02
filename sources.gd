class_name Sources
extends RefCounted
## Where you get what you can't craft, in a few words for beginners (data/sources.json).

const PATH := "res://data/sources.json"

static var _all := {}
static var _made_by := {}   # item -> recipe


## "Chop trees." for wood. "" if nobody wrote it down.
static func where(id: String) -> String:
	if _all.is_empty():
		_all = ItemDefs.load_json(PATH)["where"]
	return _all.get(id, _all.get(ItemDefs.group(id), ""))


## The recipe that makes an item, {} if there is none.
static func recipe_for(id: String) -> Dictionary:
	if _made_by.is_empty():
		for recipe in Crafting.listed():
			for way in Crafting.ways(recipe):
				for made: String in Crafting.outputs(way):
					if not _made_by.has(made):
						_made_by[made] = recipe
	return _made_by.get(id, {})
