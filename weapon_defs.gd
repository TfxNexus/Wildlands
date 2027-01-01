class_name WeaponDefs
extends RefCounted
## The kinds of weapons and their numbers, from data/weapons.json (3.3, D-156). An item belongs to
## a kind by "weapon" in data/items.json; "art" is its row in assets/art/character/weapons.png.

const PATH := "res://data/weapons.json"
const REPEAT := 0.32       # seconds between swings with a tool or anything else

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = ItemDefs.load_json(PATH)
	return _data


## "sword", "spear" and so on, or "" for tools and everything else.
static func kind(id: String) -> String:
	return ItemDefs.field(id, "weapon")


## A number of an item's kind, or of its special move.
static func num(id: String, key: String, special: bool = false, other: float = 0.0) -> float:
	var def: Dictionary = data()["kinds"].get(kind(id), {})
	return float(def["special"].get(key, other) if special else def.get(key, other))


static func word(id: String, key: String, special: bool = false) -> String:
	var def: Dictionary = data()["kinds"].get(kind(id), {})
	return String(def["special"].get(key, "") if special else def.get(key, ""))


static func shoots(id: String) -> bool:
	return word(id, "look") != ""


## Seconds until the next swing with this item.
static func wait(id: String) -> float:
	return num(id, "wait", false, REPEAT) if kind(id) != "" else REPEAT
