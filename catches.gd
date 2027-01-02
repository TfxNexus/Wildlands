class_name Catches
extends RefCounted
## Which fish bites (2.0), from data/fish.json. It depends on the water (pond, sea or
## cave), the land you stand on, deep water and how good your rod is.

const PATH := "res://data/fish.json"
const DEEP_RADIUS := 3   # tiles of water on every side
const SHORE_REACH := 24  # tiles a raft looks for the land around a lake
const LUCK := 4.0        # how much likelier a good rod makes the rare ones

static var _table: Array = []


static func table() -> Array:
	if _table.is_empty():
		_table = ItemDefs.load_json(PATH)
	return _table


## The entries that can bite in this water.
static func options(water: String, biome: String, deep: bool) -> Array:
	return table().filter(func(e: Dictionary) -> bool:
		return water in e["waters"] and (not e.has("biomes") or biome in e["biomes"]) \
			and (deep or not e.get("deep", false)))


static func pick(water: String, biome: String, deep: bool, good_rod: bool, roll: float = -1.0) -> String:
	var choices := options(water, biome, deep)
	var weights: Array = choices.map(func(e: Dictionary) -> float:
		return float(e["weight"]) * (LUCK if good_rod and e.get("rare", false) else 1.0))
	var total := 0.0
	for w: float in weights:
		total += w
	var at := (randf() if roll < 0.0 else roll) * total
	for i in choices.size():
		at -= weights[i]
		if at <= 0.0:
			return String(choices[i]["item"])
	return "fish"


## The fish for a cast at `cell`, from where the player stands.
static func at(world: Node2D, cell: Vector2i) -> String:
	var water := "cave" if Levels.is_cave(cell) \
		else ("sea" if world._actions.reaches_open_sea(cell) else "pond")
	var here: Vector2i = world.world_to_cell(world.player.position)
	var biome := _biome(world, here)
	if world.player.boating and water == "pond":
		biome = _shore_biome(world, here)
	return pick(water, biome, water == "sea" and _is_deep(world, cell),
		has_good_rod(world) or world.survival.worn_value("fish_luck") > 0.0 or world.events.is_on("aurora"))


static func has_good_rod(world: Node2D) -> bool:
	return ItemDefs.value(world.inventory.held(), "good_rod") > 0.0


## How hard a fish fights on the line (fishing.gd), 0 to 1.
static func pull(fish: String) -> float:
	for entry: Dictionary in table():
		if entry["item"] == fish:
			return float(entry["pull"])
	return 0.3


static func _biome(world: Node2D, cell: Vector2i) -> String:
	return world.biome_at(cell)


## On a raft there is only water underfoot, so a lake takes after its closest land
## (sand aside, as it says nothing about the climate).
static func _shore_biome(world: Node2D, here: Vector2i) -> String:
	for reach in range(1, SHORE_REACH + 1):
		for i in range(-reach, reach + 1):
			for cell: Vector2i in [here + Vector2i(i, -reach), here + Vector2i(i, reach),
					here + Vector2i(-reach, i), here + Vector2i(reach, i)]:
				var biome := _biome(world, cell)
				if not biome in ["", "water", "beach"]:
					return biome
	return ""


static func _is_deep(world: Node2D, cell: Vector2i) -> bool:
	for x in range(-DEEP_RADIUS, DEEP_RADIUS + 1):
		for y in range(-DEEP_RADIUS, DEEP_RADIUS + 1):
			if world.get_tile(cell + Vector2i(x, y)) != world.T.WATER:
				return false
	return true
