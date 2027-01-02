class_name Gear
extends RefCounted
## What makes one piece of gear differ from another of its kind (3.3, D-159), from data/gear.json.
##
## A piece has a "make": one number that goes along wherever the piece goes (bag, chest, ground,
## conveyor, save). quality (0 to 2) + 10 x upgrades (0 to 3) + 100 x the number of its enchantment.
## 0 is ordinary, and plain found gear (1 or 2) is what it was before there were upgrades.
## Needs nothing of the world: the work at the anvil is in forge.gd.

const PATH := "res://data/gear.json"

static var _data: Dictionary = {}
static var _by_number: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = ItemDefs.load_json(PATH)
		for one: Dictionary in _data["enchantments"]:
			_by_number[int(one["n"])] = one
	return _data


static func make_of(quality_level: int, level: int, enchantment: int = 0) -> int:
	return quality_level + level * 10 + enchantment * 100


static func quality(make: int) -> int:
	return make % 10


static func level(make: int) -> int:
	return make / 10 % 10


static func enchantment(make: int) -> int:
	return make / 100


## A make from a save, or an ordinary one if it makes no sense.
static func checked(make: int) -> int:
	data()
	var fine := make >= 0 and quality(make) <= 2 and level(make) <= most() \
		and (enchantment(make) == 0 or _by_number.has(enchantment(make)))
	return make if fine else 0


static func most() -> int:
	return int(data()["upgrades"]["most"])


## How good it is, to tell which of two is the better one.
static func rank(make: int) -> int:
	return quality(make) + level(make) * 2 + (1 if enchantment(make) > 0 else 0)


## "weapon" (in the hand), "shot" (bow, crossbow), "tool", "armour", "shield", or "" for what can't
## be worked on.
static func kind(id: String) -> String:
	if id in ["bow", "crossbow"]:
		return "shot"
	if ItemDefs.max_stack(id) == 0:
		return ""
	if ItemDefs.field(id, "weapon") != "":
		return "weapon"
	if ItemDefs.tool_kind(id) in ["chop", "mine"]:
		return "tool"
	match ItemDefs.slot(id):
		"off": return "shield"
		"head", "body", "feet": return "armour"
	return ""


## What its enchantment is: {} if it has none.
static func spell(make: int) -> Dictionary:
	data()
	return _by_number.get(enchantment(make), {})


## The enchantments that suit an item.
static func spells_for(id: String) -> Array:
	return data()["enchantments"].filter(func(one: Dictionary) -> bool: return kind(id) in one["for"])


## One number its enchantment gives.
static func value(make: int, key: String) -> float:
	if make < 100:
		return 0.0
	return float(spell(make).get("gives", {}).get(key, 0.0))


## What quality and upgrades add to the damage of a hit.
static func more_damage(own: int, make: int) -> int:
	return quality(make) + level(make) * maxi(1, roundi(own * float(data()["upgrades"]["damage_share"])))


static func more_defense(make: int) -> int:
	return quality(make) + level(make)


static func block(id: String, make: int) -> float:
	return minf(0.95, ItemDefs.value(id, "block") + Gear.quality(make) * 0.03 + level(make) * float(data()["upgrades"]["block"]))


static func block_cost(id: String, make: int) -> float:
	return maxf(2.0, ItemDefs.value(id, "block_cost") - level(make) * float(data()["upgrades"]["block_cost"]))


static func prefix(make: int) -> String:
	var found := "Superb " if quality(make) >= 2 else ("Fine " if quality(make) == 1 else "")
	return found + (String(spell(make)["name"]) + " " if enchantment(make) > 0 else "")


static func suffix(make: int) -> String:
	return " +%d" % level(make) if level(make) > 0 else ""


## Good finds sometimes come enchanted.
static func found(id: String, quality_level: int) -> int:
	if quality_level <= 0 or kind(id) == "" or randf() >= float(data()["found_enchanted"]):
		return quality_level
	return make_of(quality_level, 0, int(spells_for(id).filter(func(one: Dictionary) -> bool: return not one.has("made_only")).pick_random()["n"]))


# --- Sets ------------------------------------------------------------------------------------

## The set an item belongs to: {} if none.
static func set_of(id: String) -> Dictionary:
	for one: Dictionary in data()["sets"]:
		if id in one["pieces"]:
			return one
	return {}


## How many pieces of a set are among what you wear.
static func worn_of(one: Dictionary, equipment: Dictionary) -> int:
	var many := 0
	for id: Variant in equipment.values():
		if id in one["pieces"]:
			many += 1
	return many


## Everything the sets you wear give, added up: {key: number}.
static func set_gives(equipment: Dictionary) -> Dictionary:
	var out := {}
	for one: Dictionary in data()["sets"]:
		var many := worn_of(one, equipment)
		for step: String in (["two", "three"] if many >= 3 else ["two"] if many == 2 else []):
			for key: String in one[step]:
				out[key] = float(out.get(key, 0.0)) + float(one[step][key])
	return out


## What a set does, one line for each step.
static func set_lines(one: Dictionary) -> PackedStringArray:
	var out := PackedStringArray(["%s set" % one["name"], "2 worn: %s" % one["words"][0]])
	if one["words"][1] != "":
		out.append("3 worn: %s" % one["words"][1])
	return out
