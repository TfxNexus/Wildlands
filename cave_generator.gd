class_name CaveGenerator
extends RefCounted
## The underground layer of the endless map. It shares the surface's coordinates, far to
## the south: the cave under surface cell (x, y) is at (x, y + DEPTH). So chunks, saving,
## building and the minimap work down there without any changes.

const DEPTH := 32768   # tiles between a cave mouth and the ladder below it
const EDGE := 16384    # every row from here on is underground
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

var _seed: int
var _tunnels: FastNoiseLite
var _rooms: FastNoiseLite
var _lakes: FastNoiseLite
var _gems: FastNoiseLite
var _veins := {}  # tile name -> [noise, threshold]


func _init(world_seed: int) -> void:
	_seed = world_seed
	_tunnels = WorldGenerator._noise(world_seed + 11, 0.045)
	_rooms = WorldGenerator._noise(world_seed + 12, 0.06)
	_lakes = WorldGenerator._noise(world_seed + 20, 0.05)
	_gems = WorldGenerator._noise(world_seed + 23, 0.13)
	# rarest first; a higher threshold means smaller, rarer veins
	# New ones go last: they only take plain rock, so the caves of older saves keep their ores
	for rule: Array in [["GOLD_ORE", 0.62, 13], ["IRON_ORE", 0.55, 14], ["COPPER_ORE", 0.48, 15], ["COAL", 0.48, 16],
			["SILVER_ORE", 0.58, 21], ["TIN_ORE", 0.5, 22]]:
		_veins[rule[0]] = [WorldGenerator._noise(world_seed + int(rule[2]), 0.13), rule[1]]


static func is_under(cell: Vector2i) -> bool:
	return cell.y >= EDGE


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
	var place := place_at(_seed, cell)
	if not place.is_empty():
		return TileDefs.id_of(KEY[place[1]])
	if absf(_tunnels.get_noise_2d(cell.x, cell.y)) < 0.09 or _rooms.get_noise_2d(cell.x, cell.y) > 0.33:
		# lakes only fill rooms, so tunnels always stay walkable
		if rules >= 5 and _rooms.get_noise_2d(cell.x, cell.y) > 0.4 and _lakes.get_noise_2d(cell.x, cell.y) > 0.25 \
				and absf(_tunnels.get_noise_2d(cell.x, cell.y)) >= 0.09:
			return TileDefs.id_of("WATER")
		return TileDefs.id_of("CAVE_FLOOR")
	for tile: String in _veins:
		if (_veins[tile][0] as FastNoiseLite).get_noise_2d(cell.x, cell.y) > float(_veins[tile][1]):
			return TileDefs.id_of(tile)
	if _gems.get_noise_2d(cell.x, cell.y) > GEM_RARITY:
		var patch := Vector2i(floori(cell.x / float(GEM_PATCH)), floori(cell.y / float(GEM_PATCH)))
		return TileDefs.id_of(GEMS[WorldGenerator.cell_rand(_seed, patch, 37) % GEMS.size()])
	return TileDefs.id_of("CAVE_WALL")
