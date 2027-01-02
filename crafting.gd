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


## Recipes the menu lists. Another way to make the same thing ("way_of") is not listed twice.
static func listed() -> Array[Dictionary]:
	return recipes().filter(func(r: Dictionary) -> bool: return not r.has("way_of"))


## A recipe and the other ways to make the same thing.
static func ways(recipe: Dictionary) -> Array[Dictionary]:
	if _ways.is_empty():
		for r in recipes():
			var first: String = r.get("way_of", r["id"])
			if not _ways.has(first):
				var none: Array[Dictionary] = []
				_ways[first] = none
			_ways[first].append(r)
	var none: Array[Dictionary] = []
	return _ways.get(recipe["id"], none)


# --- What goes in -------------------------------------------------------------------

## The kind picked for an ingredient, by `_key`. Nothing picked: the game chooses.
static var picked := {}
static var _ways := {}   # recipe id -> it and its other ways, looked up often by the window


## Walls, doors and floors share a pick, so a house comes out in one wood.
static func _key(recipe: Dictionary, id: String) -> String:
	return id if recipe.has("made_of") and _one_kind(recipe, id) else "%s:%s" % [recipe["id"], id]


static func pick_of(recipe: Dictionary, id: String) -> String:
	return picked.get(_key(recipe, id), "")


## Picks of things you ran out of would only be in the way.
static func forget_missing(inventory: Inventory) -> void:
	for key: String in picked.keys():
		if inventory.count(picked[key]) == 0:
			picked.erase(key)


## Everything that can go in for an ingredient: its group, and what "also" lists for it.
static func takes(recipe: Dictionary, id: String) -> Array:
	return members(id) + recipe.get("also", {}).get(id, [])


static func uses_item(recipe: Dictionary, item: String) -> bool:
	return recipe["inputs"].keys().any(func(id: String) -> bool: return item in takes(recipe, id))


## What you can pick from for an ingredient, what you carry first. "" lets the game choose.
static func choices(recipe: Dictionary, id: String, inventory: Inventory) -> Array:
	var kinds := takes(recipe, id).filter(func(each: String) -> bool:
		# plain "raw meat" and "raw fish" are only in old saves
		return inventory.count(each) > 0 or not (each == id and ItemDefs.cooked(each) != ""))
	var have := kinds.filter(func(each: String) -> bool: return inventory.count(each) > 0)
	var out := have + kinds.filter(func(each: String) -> bool: return not each in have)
	if out.size() > 1 and not _one_kind(recipe, id):
		out.push_front("")
	return out


## Picks the next kind for an ingredient (or the one before, with -1).
static func step_kind(recipe: Dictionary, id: String, inventory: Inventory, by: int = 1) -> void:
	var from := choices(recipe, id, inventory)
	if from.size() > 1:
		var now := raw_for(recipe, inventory) if _one_kind(recipe, id) else pick_of(recipe, id)
		picked[_key(recipe, id)] = from[posmod(from.find(now) + by, from.size())]


## True if the kind of this ingredient, always the first, decides what you get: no mixing.
static func _one_kind(recipe: Dictionary, id: String) -> bool:
	return (recipe.has("made_of") or recipe.get("cooks", false)) and id == String(recipe["inputs"].keys()[0])


## What such a recipe makes from one kind: "ruby_ring" from a ruby. "" for other recipes.
static func made_from(recipe: Dictionary, item: String) -> String:
	if not _one_kind(recipe, recipe["inputs"].keys()[0]) or not item in members(recipe["inputs"].keys()[0]):
		return ""
	if recipe.get("cooks", false):
		return ItemDefs.cooked(item)
	return "%s_%s" % [ItemDefs.material(item), recipe["made_of"]] if ItemDefs.material(item) != "" else output_id(recipe)


## Everything a recipe can make.
static func outputs(recipe: Dictionary) -> Array:
	return [output_id(recipe)] + members(recipe["inputs"].keys()[0]).map(func(item: String) -> String:
		return made_from(recipe, item)).filter(func(made: String) -> bool: return made != "")


## Picks the kind that makes this item, for recipes where that matters.
static func pick_for(recipe: Dictionary, item: String, inventory: Inventory) -> void:
	var id: String = recipe["inputs"].keys()[0]
	for each: String in choices(recipe, id, inventory):   # what you carry comes first
		if made_from(recipe, each) == item:
			picked[_key(recipe, id)] = each
			return


## The one kind such a recipe takes: what you picked, else what you hold, else the first
## you have enough of. The first of all ("wood") if you have none, "" for other recipes.
static func raw_for(recipe: Dictionary, inventory: Inventory) -> String:
	var id := String(recipe["inputs"].keys()[0])
	if not _one_kind(recipe, id):
		return ""
	if pick_of(recipe, id) != "":
		return pick_of(recipe, id)
	var kinds := members(id).filter(func(each: String) -> bool: return inventory.count(each) > 0)
	if inventory.held() in kinds:
		return inventory.held()
	for each: String in kinds:
		if inventory.count(each) >= int(recipe["inputs"][id]):
			return each
	return members(id)[0] if kinds.is_empty() else kinds[0]


## One ingredient, as the recipe takes it now for `times` crafts:
## {"item" (its picture), "kinds" (what may be used up), "have", "need", "best"}.
## Every wood is best at something (D-079): "best" in a recipe names it and says what changes,
## how much is needed ("need") or how much comes out ("makes"). It is used, and only it, when
## you have enough or picked it. Otherwise any mix will do.
static func ingredient(recipe: Dictionary, id: String, inventory: Inventory, times: int = 1) -> Dictionary:
	var need := int(recipe["inputs"][id]) * times
	var pick := pick_of(recipe, id)
	var kinds := takes(recipe, id)
	var is_best := false
	if _one_kind(recipe, id):
		kinds = [raw_for(recipe, inventory)]
	elif recipe.has("best") and id == _best_input(recipe) and (pick == recipe["best"]["item"]
			or pick == "" and inventory.count(recipe["best"]["item"]) >= _best_need(recipe) * times):
		is_best = true
		kinds = [recipe["best"]["item"]]
		need = _best_need(recipe) * times
	elif pick != "":
		kinds = [pick]
	var have := 0
	var shown := ""
	for each: String in kinds:
		have += inventory.count(each)
		if shown == "" and inventory.count(each) > 0:
			shown = each
	return {"item": shown if shown != "" else kinds[0], "kinds": kinds, "have": have, "need": need, "best": is_best}


static func _best_need(recipe: Dictionary) -> int:
	return int(recipe["best"].get("need", recipe["inputs"][_best_input(recipe)]))


## The ingredient that the best kind stands in for: "wood".
static func _best_input(recipe: Dictionary) -> String:
	var id: String = recipe["best"]["item"]
	return id if recipe["inputs"].has(id) else ItemDefs.group(id)


## What the best kind does for a recipe, in a few words, or "".
static func best_text(recipe: Dictionary) -> String:
	if not recipe.has("best"):
		return ""
	var name := ItemDefs.display_name(recipe["best"]["item"])
	if recipe["best"].has("makes"):
		return "%s, makes %d" % [name, int(recipe["best"]["makes"])]
	return "%s, only %d" % [name, _best_need(recipe)]


## What crafting takes from the bag: {item id: amount}, or {} if there is not enough.
static func _bill(recipe: Dictionary, inventory: Inventory, times: int) -> Dictionary:
	var bill := {}
	for id: String in recipe["inputs"]:
		var part := ingredient(recipe, id, inventory, times)
		var left: int = part["need"]
		for each: String in part["kinds"]:
			var take := mini(left, inventory.count(each) - int(bill.get(each, 0)))
			if take > 0:
				bill[each] = int(bill.get(each, 0)) + take
				left -= take
		if left > 0:
			return {}
	return bill


# --- What comes out -----------------------------------------------------------------

## What the recipe makes now. "cooks" makes the cooked version of the meat or fish it takes,
## "made_of" makes that shape in the wood or stone it takes: birch walls from birch.
static func result(recipe: Dictionary, inventory: Inventory, times: int = 1) -> Dictionary:
	var id := output_id(recipe)
	var amount := int(recipe["output"][id])
	var own := made_from(recipe, raw_for(recipe, inventory))
	if own != "":
		id = own
	elif recipe.has("best") and ingredient(recipe, _best_input(recipe), inventory, times)["best"]:
		amount = int(recipe["best"].get("makes", amount))
	return {id: amount * times}


## Id of the first item the recipe produces.
static func output_id(recipe: Dictionary, inventory: Inventory = null) -> String:
	var out: Dictionary = recipe["output"] if inventory == null else result(recipe, inventory)
	return String(out.keys()[0])


static func display_name(recipe: Dictionary, inventory: Inventory = null) -> String:
	return ItemDefs.display_name(output_id(recipe, inventory))


## True if crafting would push a limited item (e.g. a tool) over its carry limit.
static func is_capped(recipe: Dictionary, inventory: Inventory, times: int = 1) -> bool:
	var out := result(recipe, inventory, times)
	for id: String in out:
		var limit := ItemDefs.max_stack(id)
		if limit > 0 and inventory.count(id) + int(out[id]) > limit:
			return true
	return false


## How many of an ingredient you carry. An item's "group" counts too, so any fish can
## go where a recipe asks for fish.
static func have(id: String, inventory: Inventory) -> int:
	var total := 0
	for each: String in members(id):
		total += inventory.count(each)
	return total


static var _members := {}


static func members(id: String) -> Array:
	if not _members.has(id):
		# "wood" is oak and also all wood; "cut_gem" is only the name of the group
		_members[id] = ([id] if ItemDefs.has_item(id) else []) + ItemDefs.order().filter(func(other: String) -> bool:
			return ItemDefs.group(other) == id and other != id)
	return _members[id]


## Creative mode: recipes cost nothing.
static var costless := false


static func can_craft(recipe: Dictionary, inventory: Inventory, times: int = 1) -> bool:
	if not costless and _bill(recipe, inventory, times).is_empty() and not recipe["inputs"].is_empty():
		return false
	return not is_capped(recipe, inventory, times)


## How many times it can be crafted in a row from what you carry.
static func most(recipe: Dictionary, inventory: Inventory) -> int:
	var times := 0
	while times < Inventory.STACK and can_craft(recipe, inventory, times + 1):
		times += 1
	return times


## Consumes the inputs and adds the outputs. Returns false (and changes nothing) if it can't.
static func craft(recipe: Dictionary, inventory: Inventory, times: int = 1) -> bool:
	if times < 1 or not can_craft(recipe, inventory, times):
		return false
	var out := result(recipe, inventory, times)
	if not costless:
		var bill := _bill(recipe, inventory, times)
		for id: String in bill:
			inventory.remove(id, bill[id])
	for id: String in out:
		inventory.add(id, int(out[id]))
	return true
