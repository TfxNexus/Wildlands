class_name Crafting
extends RefCounted
## Data-driven crafting. Recipes live in res://data/recipes.json, for example:
##   {"id": "axe", "inputs": {"wood": 3, "stone": 3}, "output": {"axe": 1}}
## Add a recipe by adding an entry there. No code change is needed.

const DATA_PATH := "res://data/recipes.json"

static var _recipes: Array[Dictionary] = []
static var _loaded := false


static func recipes() -> Array[Dictionary]:
	if not _loaded:
		_loaded = true
		var parsed: Variant = ItemDefs.load_json(DATA_PATH)
		if typeof(parsed) == TYPE_DICTIONARY:
			for entry in parsed.get("recipes", []):
				if _is_valid(entry):
					_recipes.append(entry)
				else:
					push_warning("Skipping bad recipe in " + DATA_PATH)
	return _recipes


static func _is_valid(entry: Variant) -> bool:
	if typeof(entry) != TYPE_DICTIONARY:
		return false
	if typeof(entry.get("inputs")) != TYPE_DICTIONARY or typeof(entry.get("output")) != TYPE_DICTIONARY:
		return false
	return not entry["output"].is_empty()


## Tab names, in the order they first appear.
static func tabs() -> Array:
	var out: Array = []
	for r in recipes():
		if not out.has(r.get("tab", "")):
			out.append(r.get("tab", ""))
	return out


## What the recipe makes from what you carry now. A recipe with "cooks" makes the cooked
## version of the meat or fish it takes: the one in your hand, or else the first you have.
static func result(recipe: Dictionary, inventory: Inventory) -> Dictionary:
	var raw := raw_for(recipe, inventory)
	return recipe["output"] if raw == "" else {ItemDefs.cooked(raw): 1}


## The raw meat or fish a cooking recipe takes next, or "" if you have none.
static func raw_for(recipe: Dictionary, inventory: Inventory) -> String:
	if not recipe.get("cooks", false):
		return ""
	var kinds := members(String(recipe["inputs"].keys()[0]))
	if inventory.held() in kinds:
		return inventory.held()
	for id: String in kinds:
		if inventory.count(id) > 0:
			return id
	return ""


## Id of the first item the recipe produces.
static func output_id(recipe: Dictionary, inventory: Inventory = null) -> String:
	var out: Dictionary = recipe["output"] if inventory == null else result(recipe, inventory)
	return String(out.keys()[0])


static func display_name(recipe: Dictionary, inventory: Inventory = null) -> String:
	return ItemDefs.display_name(output_id(recipe, inventory))


## True if crafting would push a limited item (e.g. a tool) over its carry limit.
static func is_capped(recipe: Dictionary, inventory: Inventory) -> bool:
	var out: Dictionary = recipe["output"]
	for id in out:
		var limit := ItemDefs.max_stack(String(id))
		if limit > 0 and inventory.count(String(id)) + int(out[id]) > limit:
			return true
	return false


## How many of an ingredient you carry. An item's "group" counts too, so any fish can
## go where a recipe asks for fish.
static func have(id: String, inventory: Inventory) -> int:
	var total := 0
	for each: String in members(id):
		total += inventory.count(each)
	return total


static func members(id: String) -> Array:
	return [id] + ItemDefs.order().filter(func(other: String) -> bool:
		return ItemDefs.group(other) == id and other != id)


## Creative mode: recipes cost nothing.
static var costless := false


static func can_craft(recipe: Dictionary, inventory: Inventory) -> bool:
	if costless:
		return not is_capped(recipe, inventory)
	var inputs: Dictionary = recipe["inputs"]
	for id in inputs:
		if have(String(id), inventory) < int(inputs[id]):
			return false
	return not is_capped(recipe, inventory)


## Consumes the inputs and adds the outputs. Returns false (and changes nothing) if it can't.
static func craft(recipe: Dictionary, inventory: Inventory) -> bool:
	if not can_craft(recipe, inventory):
		return false
	var inputs: Dictionary = recipe["inputs"]
	var out := result(recipe, inventory)
	if not costless and recipe.get("cooks", false):
		inventory.remove(raw_for(recipe, inventory), 1)
	elif not costless:
		for id in inputs:
			var left := int(inputs[id])
			for each: String in members(String(id)):
				var take := mini(left, inventory.count(each))
				if take > 0:
					inventory.remove(each, take)
					left -= take
	for id in out:
		inventory.add(String(id), int(out[id]))
	return true
