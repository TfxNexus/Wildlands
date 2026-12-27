class_name Catches
extends RefCounted
## Which fish bites (2.0), from data/fish.json. It depends on the water (pond, sea or
## cave), the land you stand on, deep water and how good your rod is.

const PATH := "res://data/fish.json"
const DEEP_RADIUS := 3   # tiles of water on every side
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
	var water := "cave" if CaveGenerator.is_under(cell) \
		else ("sea" if world._actions.reaches_open_sea(cell) else "pond")
	var stand: int = world.ground_type(world.world_to_cell(world.player.position))
	return pick(water, TileDefs.get_def(stand).get("biome", ""), water == "sea" and _is_deep(world, cell),
		ItemDefs.value(world.inventory.held(), "good_rod") > 0.0)


static func _is_deep(world: Node2D, cell: Vector2i) -> bool:
	for x in range(-DEEP_RADIUS, DEEP_RADIUS + 1):
		for y in range(-DEEP_RADIUS, DEEP_RADIUS + 1):
			if world.get_tile(cell + Vector2i(x, y)) != world.T.WATER:
				return false
	return true
