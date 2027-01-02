class_name CaveGenerator
extends RefCounted
## What the caves of the endless map (level -1, levels.gd) are made of. The noise is read at
## the cave cells, not at the place above, so caves stay as they were in older saves.

const REGION := 32     # tiles: each region may hold one place
const PLACE_PERCENT := 45
const PLACE_NAMES := {"mine": "an abandoned mine", "grotto": "a crystal grotto"}
# . floor  # support  i iron  c coal  * crystal  w water  C chest
## Every stretch of rock holds one kind of gem, so other caves are worth a visit.
const GEMS: Array[String] = ["QUARTZ_VEIN", "AMBER_VEIN", "RUBY_VEIN", "SAPPHIRE_VEIN", "EMERALD_VEIN"]
const GEM_PATCH := 40   # tiles
const GEM_RARITY := 0.6
const PLACES := {
	"mine": ["rrrrmrrrr", "r#.....#r", "r.i...c.r", "r#..C..#r", "r.c...i.r", "r#.....#r", "rrrrrrrrr"],
	"grotto": [".**...**.", "**.....**", "*..www..*", "...www.C.", "*..www..*", "**.....**", ".**...**."],
}
const KEY := {".": "CAVE_FLOOR", "#": "SUPPORT", "i": "IRON_ORE", "c": "COAL", "*": "CRYSTAL", "w": "WATER", "C": "CAVE_CHEST",
	"r": "RAILS", "m": "MINE_CART"}   # a track round it, from Chasms.GEN on

## The world_gen of the run: lakes and places appear from 5, so older caves don't change.
static var rules := 5

const ROCK := -1
## What each kind of cave has of its own (D-120), in the order of CaveRegions.NAMES. Every ore is
## everywhere, so nobody gets stuck, but this one lies in far bigger veins. "" is any gem.
const PLANTS: Array[String] = ["PALE_CAP", "SWEET_ROOT", "FROST_BELL", "STONE_PEAR", "PUFFBALL", "SEA_GRAPES"]
const RICH: Array[String] = ["IRON_ORE", "COPPER_ORE", "SILVER_ORE", "GOLD_ORE", "COAL", "TIN_ORE"]
const RICH_GEMS: Array[String] = ["", "AMBER_VEIN", "QUARTZ_VEIN", "RUBY_VEIN", "EMERALD_VEIN", "SAPPHIRE_VEIN"]
const RICHER := 0.1        # off the threshold of that ore
const PLANT_REGION := 6    # tiles: at most one plant in each
const PLANT_PERCENT := 90
const HALL := 0.36   # noise above this is a great hall, from Chasms.GEN on

var deeps: DeepGenerator   # the level below
var dungeons: DungeonGenerator
var chasms: Chasms
var cracks: Cracks
var kinds: CaveKinds       # set by the endless map; without it all caves are alike
var places: CavePlaces     # those of each kind of cave (D-122); the mines and grottos are here
var _seed: int
var _tunnels: FastNoiseLite
var _rooms: FastNoiseLite
var _lakes: FastNoiseLite
var _gems: FastNoiseLite
var _halls: FastNoiseLite
var _pillars: FastNoiseLite
var _veins := {}  # tile name -> [noise, threshold]


func _init(world_seed: int) -> void:
	_seed = world_seed
	deeps = DeepGenerator.new(world_seed, self)
	dungeons = DungeonGenerator.new(world_seed, self)
	chasms = Chasms.new(world_seed, func(cell: Vector2i) -> bool: return is_plain(cell),
		func(_cell: Vector2i, _what: String) -> bool: return true)
	places = CavePlaces.new(world_seed, CaveRegions.NAMES, func(cell: Vector2i) -> int: return kinds.at(cell),
		func(cell: Vector2i) -> bool: return _dug_at(cell) == TileDefs.id_of("CAVE_FLOOR"),
		func(cell: Vector2i) -> bool: return not chasms.is_gap(cell), func(area: Vector2i) -> bool: return kinds == null or kind_in(world_seed, area) != "")
	cracks = Cracks.new(world_seed, func(cell: Vector2i) -> bool: return any_place_at(cell).is_empty() and _dug_at(cell) == ROCK \
			and rock_at(cell) == TileDefs.id_of("CAVE_WALL") and not deeps.is_landing(cell), is_plain)
	_halls = WorldGenerator._noise(world_seed + 24, 0.02)
	_pillars = WorldGenerator._noise(world_seed + 25, 0.17)
	_tunnels = WorldGenerator._noise(world_seed + 11, 0.045)
	_rooms = WorldGenerator._noise(world_seed + 12, 0.06)
	_lakes = WorldGenerator._noise(world_seed + 20, 0.05)
	_gems = WorldGenerator._noise(world_seed + 23, 0.13)
	# rarest first; a higher threshold means smaller, rarer veins
	# New ones go last: they only take plain rock, so the caves of older saves keep their ores
	for rule: Array in [["GOLD_ORE", 0.62, 13], ["IRON_ORE", 0.55, 14], ["COPPER_ORE", 0.48, 15], ["COAL", 0.48, 16],
			["SILVER_ORE", 0.58, 21], ["TIN_ORE", 0.5, 22]]:
		_veins[rule[0]] = [WorldGenerator._noise(world_seed + int(rule[2]), 0.13), rule[1]]


## The place covering a cell, as [kind, layout key], or [] if there is none.
static func place_at(world_seed: int, cell: Vector2i) -> Array:
	if rules < 5:
		return []
	var region := Vector2i(floori(float(cell.x) / REGION), floori(float(cell.y) / REGION))
	var kind := kind_in(world_seed, region)
	if kind == "":
		return []
	var at := cell - corner_in(world_seed, region)
	var layout: Array = PLACES[kind]
	if at.x < 0 or at.y < 0 or at.y >= layout.size() or at.x >= String(layout[0]).length():
		return []
	return [kind, String(layout[at.y])[at.x]]


## The top left cell of the place in a part of the map.
static func corner_in(world_seed: int, region: Vector2i) -> Vector2i:
	var roll := hash(Vector3i(region.x, region.y, world_seed))
	return region * REGION + Vector2i(4 + (roll >> 8) % 18, 4 + (roll >> 16) % 18)


## "mine" or "grotto" where a part of the map has one, or "".
static func kind_in(world_seed: int, region: Vector2i) -> String:
	var roll := hash(Vector3i(region.x, region.y, world_seed))
	return "" if roll % 100 >= PLACE_PERCENT else "mine" if (roll >> 7) & 1 else "grotto"


## The same, and those of cave_places.gd.
func any_place_at(cell: Vector2i) -> Array:
	var place := place_at(_seed, cell)
	return place if not place.is_empty() else places.at(cell)


func tile_at(cell: Vector2i) -> int:
	if deeps.shaft_in(DeepGenerator.region_of(cell)) == cell:
		return TileDefs.id_of("DEEP_SHAFT")
	if Levels.of(cell) == Levels.CAVES and dungeons.gate_tile(cell) != "":
		return TileDefs.id_of(dungeons.gate_tile(cell))
	if deeps.is_landing(cell):
		return TileDefs.id_of("CAVE_FLOOR")
	var place := place_at(_seed, cell)
	if not place.is_empty():
		return TileDefs.id_of(KEY[place[1]] if rules >= Chasms.GEN or not place[1] in ["r", "m"] else "CAVE_FLOOR")
	place = places.at(cell)
	if not place.is_empty():
		return TileDefs.id_of(CavePlaces.tile_for(place[0], place[1], PLANTS[kinds.at(cell)], RICH[kinds.at(cell)]))
	var bridge := chasms.bridge_at(cell)
	if bridge != "":
		return TileDefs.id_of(bridge)
	var dug := _dug_at(cell)
	if dug == TileDefs.id_of("CAVE_FLOOR") and has_own(cell) and _has_plant(cell):
		return TileDefs.id_of(PLANTS[kinds.at(cell)])
	if dug != ROCK:
		return dug
	return TileDefs.id_of(Cracks.TILE) if cracks.has(cell) else rock_at(cell)


## Does the kind of cave decide what is here? Not in older worlds, nor inside hills.
func has_own(cell: Vector2i) -> bool:
	return rules >= Chasms.GEN and kinds != null and Levels.is_cave(cell)


## One spot in most areas: in the open, or against a wall to the north. You can always walk past.
func _has_plant(cell: Vector2i) -> bool:
	if not is_plant_spot(_seed, cell) or chasms.at(cell) != Chasms.NOTHING:
		return false
	for step: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i(-1, 1), Vector2i.DOWN, Vector2i(1, 1)]:
		if not is_plain(cell + step):
			return false
	return _dug_at(cell + Vector2i.UP) == ROCK or [Vector2i(-1, -1), Vector2i.UP, Vector2i(1, -1)].all(func(step: Vector2i) -> bool: return is_plain(cell + step))


static func is_plant_spot(world_seed: int, cell: Vector2i) -> bool:
	var region := Vector2i((Vector2(cell) / PLANT_REGION).floor())
	var at := cell - region * PLANT_REGION
	return at.x == 1 + WorldGenerator.cell_rand(world_seed, region, 71) % (PLANT_REGION - 2) \
		and at.y == 1 + WorldGenerator.cell_rand(world_seed, region, 72) % (PLANT_REGION - 2) \
		and WorldGenerator.cell_rand(world_seed, region, 73) % 100 < PLANT_PERCENT


## The floor or water of tunnels and rooms, or ROCK.
func _dug_at(cell: Vector2i) -> int:
	var cut := chasms.at(cell)
	if cut != Chasms.NOTHING:
		return TileDefs.id_of(cut)
	if rules >= Chasms.GEN and _halls.get_noise_2d(cell.x, cell.y) > HALL and _pillars.get_noise_2d(cell.x, cell.y) < 0.45:
		return TileDefs.id_of("CAVE_FLOOR")
	if absf(_tunnels.get_noise_2d(cell.x, cell.y)) < 0.09 or _rooms.get_noise_2d(cell.x, cell.y) > 0.33:
		# lakes only fill rooms, so tunnels always stay walkable
		if rules >= 5 and _rooms.get_noise_2d(cell.x, cell.y) > 0.4 and _lakes.get_noise_2d(cell.x, cell.y) > 0.25 \
				and absf(_tunnels.get_noise_2d(cell.x, cell.y)) >= 0.09:
			return TileDefs.id_of("WATER")
		return TileDefs.id_of("CAVE_FLOOR")
	return ROCK


## Solid rock, with ore and gems in it. Also what hills are made of.
func rock_at(cell: Vector2i) -> int:
	var rich := RICH[kinds.at(cell)] if has_own(cell) else ""
	for tile: String in _veins:
		if (_veins[tile][0] as FastNoiseLite).get_noise_2d(cell.x, cell.y) > float(_veins[tile][1]) - (RICHER if tile == rich else 0.0):
			return TileDefs.id_of(tile)
	if _gems.get_noise_2d(cell.x, cell.y) > GEM_RARITY:
		return TileDefs.id_of(gem_of(cell))
	return TileDefs.id_of("CAVE_WALL")


## The kind of gem that this stretch of rock holds.
func gem_of(cell: Vector2i) -> String:
	if has_own(cell) and not Levels.is_deep(cell) and RICH_GEMS[kinds.at(cell)] != "":
		return RICH_GEMS[kinds.at(cell)]
	var patch := Vector2i(floori(cell.x / float(GEM_PATCH)), floori(cell.y / float(GEM_PATCH)))
	return GEMS[WorldGenerator.cell_rand(_seed, patch, 37) % GEMS.size()]


## Bare floor, with no place on it.
func is_plain(cell: Vector2i) -> bool:
	return any_place_at(cell).is_empty() and _dug_at(cell) == TileDefs.id_of("CAVE_FLOOR")
