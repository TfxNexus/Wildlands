class_name StoreRules
extends RefCounted
## What each chest in a settlement is for, and what settlers must leave alone (3.0, D-140). You
## choose; settlers keep to it when they put things away and take them (settlers.gd, jobs.gd), and
## a hauler carries things over to where they belong. Kinds: data/stores.json.
##
## GameState.store_rules: cell of a chest -> kind; one that isn't in there takes anything.
## GameState.kept_items: item id -> true for what they don't use up, wherever it lies.

const PATH := "res://data/stores.json"
const ANY := "any"
const MINE := "mine"
const OTHER := "other"          # fits only where anything goes
const NEAR := 3                 # tiles: chests that belong together outdoors

static var _kinds: Array = []
static var _of_item := {}


static func kinds() -> Array:
	if _kinds.is_empty():
		_kinds = JSON.parse_string(FileAccess.get_file_as_string(PATH))["kinds"]
	return _kinds


static func kind(id: String) -> Dictionary:
	for one: Dictionary in kinds():
		if one["id"] == id:
			return one
	return {}


## Short, for the heading of a chest.
static func title(id: String) -> String:
	return kind(id).get("title", String(kind(id)["name"]).get_slice(" ", 0))


## Which kind of chest an item belongs in.
static func kind_of(item: String) -> String:
	if not _of_item.has(item):
		_of_item[item] = _find_kind(item)
	return _of_item[item]


static func _find_kind(item: String) -> String:
	for one: Dictionary in kinds():
		if item in one.get("ids", []):
			return one["id"]
	for one: Dictionary in kinds():
		if ItemDefs.group(item) != "" and ItemDefs.group(item) in one.get("groups", []):
			return one["id"]
	if Building.PIECES.has(item):
		return "built"
	for one: Dictionary in kinds():
		if one.get("ends", []).any(func(end: String) -> bool: return item.ends_with(end)):
			return one["id"]
	match ChestSlots.group(item):
		0, 1: return "gear"
		2: return "food"
	return OTHER


static func rule(cell: Vector2i) -> String:
	return GameState.store_rules.get(cell, ANY)


static func set_rule(cell: Vector2i, to: String) -> void:
	if to == ANY:
		GameState.store_rules.erase(cell)
	else:
		GameState.store_rules[cell] = to


## May settlers put this here?
static func takes(cell: Vector2i, item: String) -> bool:
	return rule(cell) in [ANY, kind_of(item)]


static func is_kept(item: String) -> bool:
	return GameState.kept_items.has(item)


static func keep(item: String, yes: bool) -> void:
	if yes:
		GameState.kept_items[item] = true
	else:
		GameState.kept_items.erase(item)


# --- Saving -------------------------------------------------------------------------------------

## [x, y, level, kind] per chest.
static func to_rows() -> Array:
	return GameState.store_rules.keys().map(func(cell: Vector2i) -> Array: return Levels.to_row(cell) + [GameState.store_rules[cell]])


static func from_save(rows: Array, items: Array) -> void:
	GameState.store_rules = {}
	GameState.kept_items = {}
	for row: Array in rows:
		if not kind(row[3]).is_empty() and GameState.places.has(Levels.from_row(row)):
			set_rule(Levels.from_row(row), row[3])
	for item: String in items:
		if ItemDefs.has_item(item):
			keep(item, true)
