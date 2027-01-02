class_name CoreGenerator
extends RefCounted
## What the Core (level -3, D-165) is made of: fields of magma, halls of obsidian and the silent
## foundry of the people before. Also where the Deeps have a natural shaft down to it. It is the
## lowest level: no chasms here.

const SHAFTS_GEN := 20      # worlds from here on have natural shafts; in any other you build one
const SHAFT_REGION := 64    # tiles: at most one shaft in each
const SHAFT_TRIES := 60
## The regions, in the order of CaveRegions.CORE_NAMES.
enum { MAGMA, OBSIDIAN, FOUNDRY }
const PLANTS: Array[String] = ["CINDER_MELON", "GLASS_THORN", "WIRE_VINE"]
const RICH: Array[String] = ["ADAMANT_ORE", "NIGHT_ORE", "GOLD_ORE"]
const RICH_GEMS: Array[String] = ["RUBY_VEIN", "EMERALD_VEIN", "AMBER_VEIN"]
## Rarest first, like the caves.
const VEINS := [["NIGHT_ORE", 0.56, 93], ["ADAMANT_ORE", 0.54, 94], ["GOLD_ORE", 0.5, 95], ["IRON_ORE", 0.5, 96], ["COAL", 0.52, 97]]
const RICHER := 0.14
const GEM_RARITY := 0.48
const REGION_SIZE := 84.0
const PASSAGE := 0.08       # winding ways between the halls, never under magma: half their width in noise
const BANK := 0.045
const STREAM := 0.055       # half the width of a stream of magma
const GLOW_REGION := 8      # tiles: at most one light in each. 16 is all that a patch of ground can show
const GLOW_PERCENT := 88
## The foundry: a hall, then a corridor along two sides of it.
const BLOCK := Vector2i(19, 15)
const CORRIDOR := 4
const FALLEN_PERCENT := 5

var chasms: Chasms          # none, but every level has one to ask
var cracks: Cracks
var places: CavePlaces
var _seed: int
var _deeps: DeepGenerator
var _halls: FastNoiseLite
var _ways: FastNoiseLite
var _pillars: FastNoiseLite
var _lakes: FastNoiseLite
var _streams: FastNoiseLite
var _gems: FastNoiseLite
var _regions := FastNoiseLite.new()
var _known := {}   # cell -> region
var _veins := {}   # tile name -> [noise, threshold]
var _shafts := {}  # region -> cell in the Deeps, or null


func _init(world_seed: int, deeps: DeepGenerator) -> void:
	_seed = world_seed
	_deeps = deeps
	_halls = WorldGenerator._noise(world_seed + 88, 0.028)
	_ways = WorldGenerator._noise(world_seed + 89, 0.02)
	_pillars = WorldGenerator._noise(world_seed + 90, 0.16)
	_lakes = WorldGenerator._noise(world_seed + 91, 0.045)
	_streams = WorldGenerator._noise(world_seed + 92, 0.018)
	_gems = WorldGenerator._noise(world_seed + 98, 0.13)
	for rule: Array in VEINS:
		_veins[rule[0]] = [WorldGenerator._noise(world_seed + int(rule[2]), 0.13), rule[1]]
	chasms = Chasms.new(world_seed + 900, func(_cell: Vector2i) -> bool: return false, func(_cell: Vector2i, _what: String) -> bool: return false)
	places = CavePlaces.new(world_seed + 900, CaveRegions.CORE_NAMES, region_at, is_floor,
		func(_cell: Vector2i) -> bool: return true, func(_area: Vector2i) -> bool: return false)
	places.always = true        # the Core is newer than any world, so none of them knows another one
	cracks = Cracks.new(world_seed + 900, func(cell: Vector2i) -> bool: return region_at(cell) != FOUNDRY and not is_open(cell) \
			and places.at(cell).is_empty() and _rock_at(cell) == TileDefs.id_of("CAVE_WALL") and not _near_shaft(cell),
		func(cell: Vector2i) -> bool: return is_floor(cell) and places.at(cell).is_empty())
	_regions.seed = world_seed + 99
	_regions.noise_type = FastNoiseLite.TYPE_CELLULAR
	_regions.fractal_type = FastNoiseLite.FRACTAL_NONE
	_regions.domain_warp_fractal_type = FastNoiseLite.DOMAIN_WARP_FRACTAL_NONE
	_regions.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	_regions.frequency = 1.0 / REGION_SIZE
	_regions.domain_warp_enabled = true      # winding borders
	_regions.domain_warp_amplitude = 14.0
	_regions.domain_warp_frequency = 0.03


func tile_at(cell: Vector2i) -> int:
	var above := Levels.on(cell, Levels.DEEPS)
	if shaft_in(shaft_region(above)) == above:
		return TileDefs.id_of("CAVE_EXIT")
	var region := region_at(cell)
	var place := places.at(cell)
	if not place.is_empty():
		return TileDefs.id_of(CavePlaces.tile_for(place[0], place[1], PLANTS[region], RICH[region]))
	if not is_open(cell):
		return TileDefs.id_of(Cracks.TILE) if cracks.has(cell) else _rock_at(cell)
	if is_magma(cell):
		return TileDefs.id_of("MAGMA")
	var thing := _thing_at(cell)
	if thing == "CAVE_FLOOR" and CaveGenerator.is_plant_spot(_seed, cell) and _has_floor(cell, 1) and not _near_shaft(cell):
		return TileDefs.id_of(PLANTS[region])
	return TileDefs.id_of(thing)


func region_at(cell: Vector2i) -> int:
	if not _known.has(cell):
		if _known.size() > 40000:
			_known.clear()
		_known[cell] = hash(int(_regions.get_noise_2d(cell.x, cell.y) * 1000000.0)) % 3   # each patch has a number of its own
	return _known[cell]


func _on_way(cell: Vector2i, more: float = 0.0) -> bool:
	return absf(_ways.get_noise_2d(cell.x, cell.y)) < PASSAGE + more


## Hall, corridor or passage, whatever lies in it.
func is_open(cell: Vector2i) -> bool:
	if _on_way(cell):
		return true
	var hall := _halls.get_noise_2d(cell.x, cell.y)
	match region_at(cell):
		MAGMA: return hall > -0.06 and _pillars.get_noise_2d(cell.x, cell.y) < 0.5
		OBSIDIAN: return hall > 0.0 and _pillars.get_noise_2d(cell.x, cell.y) < 0.38
	return hall > -0.3 and not _is_wall(cell)


## The ways between the halls are never under it, so you can walk everywhere.
func is_magma(cell: Vector2i) -> bool:
	if _on_way(cell, BANK) or not is_open(cell):
		return false
	match region_at(cell):
		MAGMA: return absf(_streams.get_noise_2d(cell.x, cell.y)) < STREAM or _lakes.get_noise_2d(cell.x, cell.y) > 0.16
		OBSIDIAN: return _lakes.get_noise_2d(cell.x, cell.y) > 0.38
	return false


func is_floor(cell: Vector2i) -> bool:
	return is_open(cell) and not is_magma(cell)


## What stands on an open cell, or its floor.
func _thing_at(cell: Vector2i) -> String:
	var region := region_at(cell)
	if region == FOUNDRY:
		return _in_foundry(cell)
	var at := Vector2i((Vector2(cell) / GLOW_REGION).floor())
	var spot := cell - at * GLOW_REGION
	if spot.x == 1 + WorldGenerator.cell_rand(_seed, at, 352) % (GLOW_REGION - 2) and spot.y == 1 + WorldGenerator.cell_rand(_seed, at, 353) % (GLOW_REGION - 2) \
			and WorldGenerator.cell_rand(_seed, at, 351) % 100 < GLOW_PERCENT and _has_floor(cell, 1) and not _near_shaft(cell):
		return "GLOWING_ROCK" if region == MAGMA else "OBSIDIAN_SPIRE"
	return "CAVE_FLOOR"


# --- The silent foundry ----------------------------------------------------------------------

func _block_of(cell: Vector2i) -> Vector2i:
	return Vector2i((Vector2(cell) / Vector2(BLOCK)).floor())


## The wall of a hall, with a wide door in the middle of every side. Little of it ever fell.
func _is_wall(cell: Vector2i) -> bool:
	var at := cell - _block_of(cell) * BLOCK - Vector2i.ONE * CORRIDOR
	var far := BLOCK - Vector2i.ONE * (CORRIDOR + 1)
	if at.x < 0 or at.y < 0 or WorldGenerator.cell_rand(_seed, cell, 357) % 100 < FALLEN_PERCENT:
		return false
	if at.y == 0 or at.y == far.y:
		return absi(at.x - far.x / 2) > 1
	return (at.x == 0 or at.x == far.x) and absi(at.y - far.y / 2) > 1


## Lamps along the corridors, and in most halls two rows of machines that stand still.
func _in_foundry(cell: Vector2i) -> String:
	var block := _block_of(cell)
	var at := cell - block * BLOCK
	if _near_shaft(cell):
		return "CAVE_FLOOR"
	if at == Vector2i.ONE * (CORRIDOR - 1) or at == Vector2i(CORRIDOR + 7, 0):
		return "CORE_LAMP"
	var inner := at - Vector2i.ONE * CORRIDOR
	if not inner.x in [3, 11] or not inner.y in [3, 7] or not _has_floor(cell, 1):
		if inner == Vector2i(7, 5) and WorldGenerator.cell_rand(_seed, block, 358) % 100 < 45:
			return "CORE_LAMP"
		return "CAVE_FLOOR"
	var roll := WorldGenerator.cell_rand(_seed, cell, 359) % 100
	return "OLD_ENGINE" if roll < 34 else "OLD_PRESS" if roll < 62 else "SCRAP_HEAP" if roll < 88 else "CAVE_FLOOR"


func _rock_at(cell: Vector2i) -> int:
	var region := region_at(cell)
	if region == FOUNDRY and _halls.get_noise_2d(cell.x, cell.y) > -0.3:
		return TileDefs.id_of("CAVE_WALL")   # built, so there is no ore in it
	for tile: String in _veins:
		if (_veins[tile][0] as FastNoiseLite).get_noise_2d(cell.x, cell.y) > float(_veins[tile][1]) - (RICHER if tile == RICH[region] else 0.0):
			return TileDefs.id_of(tile)
	if _gems.get_noise_2d(cell.x, cell.y) > GEM_RARITY:
		return TileDefs.id_of(RICH_GEMS[region])
	return TileDefs.id_of("CAVE_WALL")


# --- Shafts --------------------------------------------------------------------------------

## The part of the Deeps that this cell of theirs is in.
static func shaft_region(cell: Vector2i) -> Vector2i:
	return Vector2i((Vector2(cell) / SHAFT_REGION).floor())


## The shaft in this part of the Deeps, or null: on a floor that is there anyway, over floor of
## the Core.
func shaft_in(region: Vector2i) -> Variant:
	if CaveGenerator.rules < SHAFTS_GEN:
		return null
	if not _shafts.has(region):
		_shafts[region] = null
		for i in SHAFT_TRIES:
			var cell := region * SHAFT_REGION + Vector2i(4 + WorldGenerator.cell_rand(_seed, region, 360 + i * 2) % (SHAFT_REGION - 8),
				4 + WorldGenerator.cell_rand(_seed, region, 361 + i * 2) % (SHAFT_REGION - 8))
			if _deeps.has_room_for_shaft(cell) and _has_floor(Levels.on(cell, Levels.CORE), 2):
				_shafts[region] = cell
				break
	return _shafts[region]


## Around a shaft of the Deeps (or its ladder in the Core, asked with the cell above it)?
func is_near_shaft(cell: Vector2i) -> bool:
	var shaft: Variant = shaft_in(shaft_region(cell))
	return shaft != null and maxi(absi(shaft.x - cell.x), absi(shaft.y - cell.y)) <= 2


func _near_shaft(cell: Vector2i) -> bool:
	return is_near_shaft(Levels.on(cell, Levels.DEEPS))


func _has_floor(middle: Vector2i, reach: int) -> bool:
	for x in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			var cell := middle + Vector2i(x, y)
			if not is_floor(cell) or not places.at(cell).is_empty():
				return false
	return true
