class_name ItemDefs
extends RefCounted
## Item data, loaded from res://data/items.json. To add an item: add an entry there
## (and an icon column in assets/art/icons.png). No code change is needed.
##
## Entry fields: "id", "name", "icon" (column in pack/icons.png), and optionally
##   "food"  hunger restored when eaten; "drink" thirst restored; "well_fed" seconds
##   "risk"  chance (0-1) that eating it raw poisons you for "poison" seconds
##   "cures" removes poison; "warm" warms you up
##   "max"   most you can carry (used to stop duplicate tools)
##   "tool"  "chop" or "mine": having it in the inventory counts as using it
##   "bonus" extra items gained per gather action while the tool is owned
## The order of the entries is the order of the HUD hotbar.

const DATA_PATH := "res://data/items.json"

static var _items: Dictionary = {}
static var _order: Array[String] = []
static var _loaded := false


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


static func icon_index(id: String) -> int:
	_load()
	return int(_items.get(id, {}).get("icon", 0))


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


static func cures(id: String) -> bool:
	_load()
	return bool(_items.get(id, {}).get("cures", false))


## True if the hotbar should only show this item while you carry it.
static func hide_empty(id: String) -> bool:
	_load()
	return bool(_items.get(id, {}).get("hide_empty", false))


## Most of this item you can carry. 0 means no limit.
static func max_stack(id: String) -> int:
	_load()
	return int(_items.get(id, {}).get("max", 0))


## True if the inventory holds at least one tool of this kind ("chop" or "mine").
static func has_tool(kind: String, inventory: Inventory) -> bool:
	_load()
	for id in _order:
		if String(_items[id].get("tool", "")) == kind and inventory.count(id) > 0:
			return true
	return false


## Extra items per gather action from the best owned tool of this kind (0 if none).
static func tool_bonus(kind: String, inventory: Inventory) -> int:
	_load()
	var best := 0
	for id in _order:
		if String(_items[id].get("tool", "")) == kind and inventory.count(id) > 0:
			best = maxi(best, int(_items[id].get("bonus", 0)))
	return best
