class_name DeepGenerator
extends RefCounted
## What the Deeps (level -2, D-116) are made of: halls far bigger than the caves above, with
## pillars and lakes, better ore and glowcaps for light. Also where the caves have a natural
## shaft down to them.

const SHAFTS_GEN := 12      # worlds from here on have natural shafts; in any other you build one
const SHAFT_REGION := 40    # tiles: at most one shaft in each
const SHAFT_TRIES := 60
## The floor round a shaft. You can always pass in front of it.
const LANDING: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 2), Vector2i(0, 2), Vector2i(1, 2)]
const GLOW_REGION := 6      # tiles: at most one group of glowcaps in each
const GLOW_PERCENT := 90
const PASSAGE := 0.075      # winding ways between the halls: half their width in noise
## Rarest first, like the caves.
const VEINS := [["GOLD_ORE", 0.52, 43], ["SILVER_ORE", 0.48, 44], ["IRON_ORE", 0.5, 45], ["COAL", 0.52, 46]]
const GEM_RARITY := 0.5
## The regions (D-118), in the order of CaveRegions.DEEP_NAMES, each about 70 tiles across.
enum { FOREST, CRYSTALS, SEA, CITY }
## What each has of its own (D-120), as in cave_generator.gd. The forest has its glowcaps.
const PLANTS: Array[String] = ["", "GLASS_LILY", "MOON_REED", "GHOST_ORCHID"]
const RICH: Array[String] = ["COAL", "SILVER_ORE", "IRON_ORE", "GOLD_ORE"]
const RICH_GEMS: Array[String] = ["EMERALD_VEIN", "", "SAPPHIRE_VEIN", "RUBY_VEIN"]
const RICHER := 0.1
const REGION_SIZE := 72.0
const CRYSTAL_GEMS := 0.32  # GEM_RARITY in the crystal fields
const SEA_GLOWCAPS := 45    # percent
const GREAT_PERCENT := 55   # so many glowcaps of the forest are as big as trees
## The city is laid out in blocks: a street along two sides, then a house or a square.
const BLOCK := Vector2i(17, 14)
const STREET := 4
const SQUARE_PERCENT := 16
const FALLEN_PERCENT := 14  # so much of the walls is gone

var _seed: int
var _caves: CaveGenerator
var _halls: FastNoiseLite
var _ways: FastNoiseLite
var _pillars: FastNoiseLite
var _lakes: FastNoiseLite
var _gems: FastNoiseLite
var chasms: Chasms
var cracks: Cracks
var places: CavePlaces
var core: CoreGenerator   # the level below
var _regions := FastNoiseLite.new()
var _known := {}   # cell -> region
var _open := {}    # cell -> is_open()
var _veins := {}   # tile name -> [noise, threshold]
var _shafts := {}  # region -> cell in the caves, or null


func _init(world_seed: int, caves: CaveGenerator) -> void:
	_seed = world_seed
	_caves = caves
	_halls = WorldGenerator._noise(world_seed + 40, 0.026)
	_ways = WorldGenerator._noise(world_seed + 41, 0.022)
	_pillars = WorldGenerator._noise(world_seed + 42, 0.17)
	_lakes = WorldGenerator._noise(world_seed + 47, 0.04)
	_gems = WorldGenerator._noise(world_seed + 48, 0.13)
	chasms = Chasms.new(world_seed + 500, func(cell: Vector2i) -> bool: return is_open(cell) and _is_clear(cell),
		func(cell: Vector2i, what: String) -> bool: return region_at(cell) != SEA and (what == "CHASM" or region_at(cell) != CITY))
	places = CavePlaces.new(world_seed + 500, CaveRegions.DEEP_NAMES, region_at,
		func(cell: Vector2i) -> bool: return is_open(cell) and not _is_lake(cell),
		_is_free, func(area: Vector2i) -> bool: return CaveGenerator.kind_in(_seed, area) == "grotto")
	places.use_blocks(BLOCK, STREET)
	cracks = Cracks.new(world_seed + 500, func(cell: Vector2i) -> bool: return region_at(cell) != CITY and not is_open(cell) \
			and _is_free_of_places(cell) and _rock_at(cell) == TileDefs.id_of("CAVE_WALL") and not _near_shaft(cell),
		func(cell: Vector2i) -> bool: return is_open(cell) and not _is_lake(cell) and not chasms.is_gap(cell) and _is_free_of_places(cell))
	core = CoreGenerator.new(world_seed, self)
	_regions.seed = world_seed + 49
	_regions.noise_type = FastNoiseLite.TYPE_CELLULAR
	_regions.fractal_type = FastNoiseLite.FRACTAL_NONE
	_regions.domain_warp_fractal_type = FastNoiseLite.DOMAIN_WARP_FRACTAL_NONE
	_regions.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	_regions.frequency = 1.0 / REGION_SIZE
	_regions.domain_warp_enabled = true      # winding borders
	_regions.domain_warp_amplitude = 14.0
	_regions.domain_warp_frequency = 0.03
	for rule: Array in VEINS:
		_veins[rule[0]] = [WorldGenerator._noise(world_seed + int(rule[2]), 0.13), rule[1]]


func tile_at(cell: Vector2i) -> int:
	var above := Levels.on(cell, Levels.CAVES)
	if shaft_in(region_of(above)) == above:
		return TileDefs.id_of("CAVE_EXIT")
	if core.shaft_in(CoreGenerator.shaft_region(cell)) == cell:
		return TileDefs.id_of("CORE_SHAFT")
	var gate := _caves.dungeons.gate_tile(cell)
	if gate != "":
		return TileDefs.id_of(gate)
	var place := CaveGenerator.place_at(_seed, cell)
	if not place.is_empty() and place[0] == "grotto":
		return TileDefs.id_of(CaveGenerator.KEY[place[1]])
	place = places.at(cell)
	if not place.is_empty():
		return TileDefs.id_of(CavePlaces.tile_for(place[0], place[1], PLANTS[region_at(cell)], RICH[region_at(cell)]))
	var bridge := chasms.bridge_at(cell)
	if bridge != "":
		return TileDefs.id_of(bridge)
	if chasms.is_gap(cell):
		return TileDefs.id_of(chasms.at(cell))
	if is_open(cell):
		if _is_lake(cell):
			return TileDefs.id_of("WATER")
		var thing := _thing_at(cell)
		var plant := PLANTS[region_at(cell)]
		if thing == "CAVE_FLOOR" and plant != "" and CaveGenerator.rules >= Chasms.GEN and CaveGenerator.is_plant_spot(_seed, cell) \
				and chasms.at(cell) == Chasms.NOTHING and _has_floor(cell, 1) and not _near_shaft(cell):
			return TileDefs.id_of(plant)
		return TileDefs.id_of(thing)
	return TileDefs.id_of(Cracks.TILE) if cracks.has(cell) else _rock_at(cell)


## Hall or passage, whatever lies in it.
func is_open(cell: Vector2i) -> bool:
	if not _open.has(cell):   # asked again for every neighbour
		if _open.size() > 40000:
			_open.clear()
		_open[cell] = _find_open(cell)
	return _open[cell]


func _find_open(cell: Vector2i) -> bool:
	if chasms.at(cell) != Chasms.NOTHING:
		return true
	if absf(_ways.get_noise_2d(cell.x, cell.y)) < PASSAGE:
		return true
	var hall := _halls.get_noise_2d(cell.x, cell.y)
	match region_at(cell):
		SEA: return hall > -0.16 and _pillars.get_noise_2d(cell.x, cell.y) < 0.55
		CITY: return hall > -0.3 and not _is_wall(cell)
	return hall > 0.02 and _pillars.get_noise_2d(cell.x, cell.y) < 0.5


func _is_free_of_places(cell: Vector2i) -> bool:
	var place := CaveGenerator.place_at(_seed, cell)
	return (place.is_empty() or place[0] != "grotto") and places.at(cell).is_empty()


func region_at(cell: Vector2i) -> int:
	if not _known.has(cell):
		if _known.size() > 40000:
			_known.clear()
		_known[cell] = hash(int(_regions.get_noise_2d(cell.x, cell.y) * 1000000.0)) % 4   # each patch has a number of its own
	return _known[cell]


## Lakes keep to the middle of halls, so every passage can be walked.
func _is_lake(cell: Vector2i) -> bool:
	var region := region_at(cell)
	if region == CITY or chasms.at(cell) != Chasms.NOTHING:
		return false
	if region == SEA:   # water nearly everywhere; the passages are banks to walk on
		return _halls.get_noise_2d(cell.x, cell.y) > -0.06 and _lakes.get_noise_2d(cell.x, cell.y) > -0.28 \
			and absf(_ways.get_noise_2d(cell.x, cell.y)) > PASSAGE + 0.04
	return _halls.get_noise_2d(cell.x, cell.y) > 0.16 and _lakes.get_noise_2d(cell.x, cell.y) > 0.22 \
		and absf(_ways.get_noise_2d(cell.x, cell.y)) > PASSAGE + 0.05


## What stands on an open cell, or its floor.
func _thing_at(cell: Vector2i) -> String:
	var region := region_at(cell)
	if region == CITY:
		return _in_city(cell)
	if _is_lit(cell):
		var roll := WorldGenerator.cell_rand(_seed, cell, 54) % 100
		match region:
			FOREST: return "GREAT_GLOWCAP" if roll < GREAT_PERCENT else "GLOWCAP"
			CRYSTALS: return "CRYSTAL_SPIRE"
		if roll < SEA_GLOWCAPS:
			return "GLOWCAP"
	elif region == CRYSTALS and WorldGenerator.cell_rand(_seed, cell, 55) % 100 < 24 and _pillars.get_noise_2d(cell.x, cell.y) > 0.12 \
			and _has_floor(cell, 1) and not _near_shaft(cell):
		return "CRYSTAL"
	return "CAVE_FLOOR"


## One place in each GLOW_REGION for something that gives light.
func _is_lit(cell: Vector2i) -> bool:
	var region := Vector2i((Vector2(cell) / GLOW_REGION).floor())
	var at := cell - region * GLOW_REGION
	return at.x == 1 + WorldGenerator.cell_rand(_seed, region, 52) % (GLOW_REGION - 2) \
		and at.y == 1 + WorldGenerator.cell_rand(_seed, region, 53) % (GLOW_REGION - 2) \
		and WorldGenerator.cell_rand(_seed, region, 51) % 100 < GLOW_PERCENT and _has_floor(cell, 1) and not _near_shaft(cell)


## In the landing of a shaft, or round one that leads on to the Core?
func _near_shaft(cell: Vector2i) -> bool:
	return _near_ladder(cell) or core.is_near_shaft(cell)


## Can there be a shaft to the Core here? Not next to the ladder up.
func has_room_for_shaft(cell: Vector2i) -> bool:
	return region_at(cell) != CITY and _has_floor(cell, 2) and not _near_ladder(cell)


func _near_ladder(cell: Vector2i) -> bool:
	var top := Levels.on(cell, Levels.CAVES)
	var shaft: Variant = shaft_in(region_of(top))
	return shaft != null and maxi(absi(shaft.x - top.x), absi(shaft.y - top.y)) <= 2


# --- The buried city -----------------------------------------------------------------------

func _block_of(cell: Vector2i) -> Vector2i:
	return Vector2i((Vector2(cell) / Vector2(BLOCK)).floor())


func _is_square(block: Vector2i) -> bool:
	return hash(Vector3i(block.x, block.y, _seed)) % 100 < SQUARE_PERCENT


## The wall of a house: all round, with two doors, and one across the middle. Some of it fell.
func _is_wall(cell: Vector2i) -> bool:
	var block := _block_of(cell)
	var at := cell - block * BLOCK - Vector2i.ONE * STREET   # from the corner of the house
	var far := BLOCK - Vector2i.ONE * (STREET + 1)
	if at.x < 0 or at.y < 0 or _is_square(block) or WorldGenerator.cell_rand(_seed, cell, 57) % 100 < FALLEN_PERCENT:
		return false
	var door := 2 + WorldGenerator.cell_rand(_seed, block, 58) % (far.x - 4)
	var middle := 5 + WorldGenerator.cell_rand(_seed, block, 59) % 3
	if at.y == 0 or at.y == far.y:
		return at.x < door or at.x > door + 1
	return at.x == 0 or at.x == far.x or at.x == middle and at.y < far.y - 2


## Lamps at the corners of the streets, and pillars round the squares.
func _in_city(cell: Vector2i) -> String:
	var block := _block_of(cell)
	var at := cell - block * BLOCK
	var inner := at - Vector2i.ONE * STREET
	if at == Vector2i.ONE * (STREET - 1) or at == (BLOCK + Vector2i.ONE * STREET) / 2 and _is_square(block):
		return "CITY_LAMP" if not _near_shaft(cell) else "CAVE_FLOOR"
	if chasms.at(cell) != Chasms.NOTHING:   # the ends of a bridge stay free
		return "CAVE_FLOOR"
	if inner.x >= 0 and inner.y >= 0 and inner.x % 4 == 0 and inner.y % 4 == 1 and (inner.x in [0, 12] or inner.y in [1, 9]) \
			and _is_square(block) and not _near_shaft(cell):
		return "OLD_PILLAR"
	return "CAVE_FLOOR"


func _rock_at(cell: Vector2i) -> int:
	var region := region_at(cell)
	if region == CITY and _halls.get_noise_2d(cell.x, cell.y) > -0.3:
		return TileDefs.id_of("CAVE_WALL")   # built, so there is no ore in it
	var own := CaveGenerator.rules >= Chasms.GEN
	for tile: String in _veins:
		if (_veins[tile][0] as FastNoiseLite).get_noise_2d(cell.x, cell.y) > float(_veins[tile][1]) - (RICHER if own and tile == RICH[region] else 0.0):
			return TileDefs.id_of(tile)
	if _gems.get_noise_2d(cell.x, cell.y) > (CRYSTAL_GEMS if region == CRYSTALS else GEM_RARITY):
		return TileDefs.id_of(RICH_GEMS[region] if own and RICH_GEMS[region] != "" else _caves.gem_of(cell))
	return TileDefs.id_of("CAVE_WALL")


# --- Shafts --------------------------------------------------------------------------------

## The part of the caves that this cell of theirs is in.
static func region_of(cell: Vector2i) -> Vector2i:
	return Vector2i((Vector2(cell) / SHAFT_REGION).floor())


## Is this rock or water of the caves cleared, so you can walk round a shaft?
func is_landing(cell: Vector2i) -> bool:
	var shaft: Variant = shaft_in(region_of(cell))
	return shaft != null and cell - shaft in LANDING


## The shaft in this part of the caves, or null: on a floor that is there anyway, over a hall
## or passage of the Deeps.
func shaft_in(region: Vector2i) -> Variant:
	if CaveGenerator.rules < SHAFTS_GEN:
		return null
	if not _shafts.has(region):
		_shafts[region] = null
		for i in SHAFT_TRIES:
			var cell := region * SHAFT_REGION + Vector2i(3 + WorldGenerator.cell_rand(_seed, region, 60 + i * 2) % (SHAFT_REGION - 6),
				3 + WorldGenerator.cell_rand(_seed, region, 61 + i * 2) % (SHAFT_REGION - 6))
			if _has_room(cell):
				_shafts[region] = cell
				break
	return _shafts[region]


func _has_room(cell: Vector2i) -> bool:
	if not _caves.is_plain(cell) or not _caves.is_plain(cell + Vector2i(0, 2)):
		return false
	for step in LANDING:
		if not _caves.any_place_at(cell + step).is_empty():
			return false
	return _has_floor(Levels.on(cell, Levels.DEEPS), 2)


func _has_grotto(cell: Vector2i) -> bool:
	var place := CaveGenerator.place_at(_seed, cell)
	return not place.is_empty() and place[0] == "grotto"


## May a place be here? A house of the city must not be in solid rock.
func _is_free(cell: Vector2i) -> bool:
	return not chasms.is_gap(cell) and (region_at(cell) != CITY or _halls.get_noise_2d(cell.x, cell.y) > -0.3)


## No water, chasm or place here.
func _is_clear(cell: Vector2i) -> bool:
	return not chasms.is_gap(cell) and not _is_lake(cell) and not _has_grotto(cell) and places.at(cell).is_empty()


func _has_floor(middle: Vector2i, reach: int) -> bool:
	for x in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			var cell := middle + Vector2i(x, y)
			if not is_open(cell) or not _is_clear(cell):
				return false
	return true
