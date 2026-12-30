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
	"mine": [".........", ".#.....#.", "..i...c..", ".#..C..#.", "..c...i..", ".#.....#.", "........."],
	"grotto": [".**...**.", "**.....**", "*..www..*", "...www.C.", "*..www..*", "**.....**", ".**...**."],
}
const KEY := {".": "CAVE_FLOOR", "#": "SUPPORT", "i": "IRON_ORE", "c": "COAL", "*": "CRYSTAL", "w": "WATER", "C": "CAVE_CHEST"}

## The world_gen of the run: lakes and places appear from 5, so older caves don't change.
static var rules := 5

const ROCK := -1
const HALL := 0.36   # noise above this is a great hall, from Chasms.GEN on

var deeps: DeepGenerator   # the level below
var chasms: Chasms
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
	chasms = Chasms.new(world_seed, func(cell: Vector2i) -> bool: return is_plain(cell),
		func(_cell: Vector2i, _what: String) -> bool: return true)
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
	var roll := hash(Vector3i(region.x, region.y, world_seed))
	if roll % 100 >= PLACE_PERCENT:
		return []
	var kind := "mine" if (roll >> 7) & 1 else "grotto"
	var at := cell - region * REGION - Vector2i(4 + (roll >> 8) % 18, 4 + (roll >> 16) % 18)
	var layout: Array = PLACES[kind]
	if at.x < 0 or at.y < 0 or at.y >= layout.size() or at.x >= String(layout[0]).length():
		return []
	return [kind, String(layout[at.y])[at.x]]


func tile_at(cell: Vector2i) -> int:
	if deeps.shaft_in(DeepGenerator.region_of(cell)) == cell:
		return TileDefs.id_of("DEEP_SHAFT")
	if deeps.is_landing(cell):
		return TileDefs.id_of("CAVE_FLOOR")
	var place := place_at(_seed, cell)
	if not place.is_empty():
		return TileDefs.id_of(KEY[place[1]])
	var bridge := chasms.bridge_at(cell)
	if bridge != "":
		return TileDefs.id_of(bridge)
	var dug := _dug_at(cell)
	return dug if dug != ROCK else rock_at(cell)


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
	for tile: String in _veins:
		if (_veins[tile][0] as FastNoiseLite).get_noise_2d(cell.x, cell.y) > float(_veins[tile][1]):
			return TileDefs.id_of(tile)
	if _gems.get_noise_2d(cell.x, cell.y) > GEM_RARITY:
		return TileDefs.id_of(gem_of(cell))
	return TileDefs.id_of("CAVE_WALL")


## The kind of gem that this stretch of rock holds.
func gem_of(cell: Vector2i) -> String:
	var patch := Vector2i(floori(cell.x / float(GEM_PATCH)), floori(cell.y / float(GEM_PATCH)))
	return GEMS[WorldGenerator.cell_rand(_seed, patch, 37) % GEMS.size()]


## Bare floor, with no place on it.
func is_plain(cell: Vector2i) -> bool:
	return place_at(_seed, cell).is_empty() and _dug_at(cell) == TileDefs.id_of("CAVE_FLOOR")
