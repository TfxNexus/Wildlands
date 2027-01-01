class_name ItemDefs
extends RefCounted
## Item data, loaded from res://data/items.json. To add an item: add an entry there
## and a picture tools/icons/<id>.png (see tools/build_icons.py). No code change is needed.
##
## Entry fields: "id", "name", and optionally
##   "food"  hunger restored when eaten; "drink" thirst restored; "well_fed" seconds
##   "risk"  chance (0-1) that eating it raw poisons you for "poison" seconds
##   "group"  stands in for that item in recipes; "cooked" what it becomes over a fire
##   "cures" removes poison; "warm" warms you up
##   "boon"  what a meal does for "boon_for" seconds, a key of SurvivalStats.BOONS
##   "dries" what it becomes on a drying rack; "keeps" days until it goes bad; "lasts" says it never does
##   "max"   most you can carry (used to stop duplicate tools)
##   "tool"  "chop" or "mine": having it in the inventory counts as using it
##   "bonus" extra items gained per gather action while the tool is owned
##   "damage"  hit strength when held (anything without it hits like a bare hand)
##   "slot"    "head", "body", "feet" or "off" (shield): can be worn
##   "block"   share of a hit a shield stops; "block_cost" stamina per block
##   "defense" blocks part of each attack; "insulation" warms (+) or cools (-) while worn
##   "info"    extra line in the item's description
##   "summons" boss id (data/bosses.json) called by right clicking with it
## Tools and armour never break.
## The order of the entries is the order of the HUD hotbar.

const DATA_PATH := "res://data/items.json"
const GEAR_CARRIED := 4   # of one kind
const BOW_DAMAGE := 12    # about what an arrow does: a better bow adds a share of it

static var _items: Dictionary = {}
static var _order: Array[String] = []
static var _loaded := false

## Tools work from the bag and blocks break in one hit (the rules before the hotbar).
## Only the older tests use this.
static var classic_tools := false


## Reads a JSON file. Returns null (and logs an error) if it is missing or invalid.
static func load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("Missing data file: " + path)
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed == null:
		push_error("Invalid JSON in " + path)
	return parsed


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = load_json(DATA_PATH)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for entry in parsed.get("items", []):
		if typeof(entry) != TYPE_DICTIONARY or String(entry.get("id", "")) == "":
			push_warning("Skipping bad item entry in " + DATA_PATH)
			continue
		var id: String = String(entry["id"])
		_items[id] = entry
		_order.append(id)


## All item ids in hotbar order.
static func order() -> Array[String]:
	_load()
	return _order


static func has_item(id: String) -> bool:
	_load()
	return _items.has(id)


static func display_name(id: String) -> String:
	_load()
	return String(_items.get(id, {}).get("name", id.capitalize()))


static func food_value(id: String) -> float:
	_load()
	return float(_items.get(id, {}).get("food", 0.0))


static func food_ids() -> Array[String]:
	var out: Array[String] = []
	for id in order():
		if food_value(id) > 0.0:
			out.append(id)
	return out


static func heal_value(id: String) -> float:
	_load()
	return float(_items.get(id, {}).get("heal", 0.0))


## Any other number on an item ("drink", "well_fed", "risk", "poison", "warm"), 0 if absent.
static func value(id: String, key: String) -> float:
	_load()
	return float(_items.get(id, {}).get(key, 0.0))


## Items in a group can stand in for it in recipes (all fish are "fish").
static func group(id: String) -> String:
	_load()
	return String(_items.get(id, {}).get("group", ""))


## The wood or stone this is ("birch"), or "" for oak and everything else.
static func material(id: String) -> String:
	_load()
	return String(_items.get(id, {}).get("material", ""))


## What this becomes over a fire, or "".
static func cooked(id: String) -> String:
	_load()
	return String(_items.get(id, {}).get("cooked", ""))


static func cures(id: String) -> bool:
	_load()
	return bool(_items.get(id, {}).get("cures", false))


## True if the hotbar should only show this item while you carry it.
static func hide_empty(id: String) -> bool:
	_load()
	return bool(_items.get(id, {}).get("hide_empty", false))


## Most of this item you can carry. 0 means no limit. Of gear it is a few, each in its own slot.
static func max_stack(id: String) -> int:
	_load()
	return GEAR_CARRIED if is_gear(id) else int(_items.get(id, {}).get("max", 0))


## Tools, weapons and what you wear: every piece is its own (gear.gd).
static func is_gear(id: String) -> bool:
	_load()
	var item: Dictionary = _items.get(id, {})
	return int(item.get("max", 0)) == 1 and (item.has("damage") or item.has("slot") or item.has("tool"))


## "head", "body", "feet", "off", "ring" (any accessory), or "" if it can't be worn.
static func slot(id: String) -> String:
	_load()
	return String(_items.get(id, {}).get("slot", ""))


static func summons(id: String) -> String:
	_load()
	return String(_items.get(id, {}).get("summons", ""))


static func info(id: String) -> String:
	_load()
	return String(_items.get(id, {}).get("info", ""))


## How hard a hit with this in your hand is. `make` is what sets the piece apart (gear.gd).
static func damage(id: String, make: int = 0) -> int:
	var own := int(value(id, "damage"))
	return own + Gear.more_damage(own, make) if own > 0 else int(Balance.num("combat", "hand_damage"))


static func defense(id: String, make: int = 0) -> int:
	return int(value(id, "defense")) + Gear.more_defense(make) if slot(id) not in ["", "off", "ring"] else 0


## "chop", "mine", "fish" or "".
static func tool_kind(id: String) -> String:
	_load()
	return String(_items.get(id, {}).get("tool", ""))


## The tools that count right now: the one in your hand.
static func _usable(inventory: Inventory) -> Array:
	return inventory.all().keys() if classic_tools else [inventory.held()]


## True if you are holding a tool of this kind ("chop", "mine" or "fish").
static func has_tool(kind: String, inventory: Inventory) -> bool:
	_load()
	for id: String in _usable(inventory):
		if tool_kind(id) == kind:
			return true
	return false


## True if a tool of this kind is anywhere in the inventory.
static func owns_tool(kind: String, inventory: Inventory) -> bool:
	for id: String in inventory.all():
		if tool_kind(id) == kind:
			return true
	return false


## Best tier among the tools of this kind that count right now (0 for the basic ones).
static func tool_tier(kind: String, inventory: Inventory) -> int:
	var best := 0
	for id: String in _usable(inventory):
		if tool_kind(id) == kind:
			best = maxi(best, int(value(id, "tier")))
	return best


## What it becomes on a drying rack, or "".
static func dries_to(id: String) -> String:
	return field(id, "dries")


## Any word from items.json, "" if the item has none.
static func field(id: String, key: String) -> String:
	_load()
	return String(_items.get(id, {}).get(key, ""))


## Extra items per gather action from the tool in hand (0 if none).
static func tool_bonus(kind: String, inventory: Inventory) -> int:
	_load()
	var best := 0
	for id: String in _usable(inventory):
		if tool_kind(id) == kind:
			var make := inventory.quality(id) if classic_tools else inventory.held_make()
			best = maxi(best, int(_items[id].get("bonus", 0)) + Gear.level(make) + int(Gear.value(make, "bonus")))
	return best
