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

var _seed: int
var _caves: CaveGenerator
var _halls: FastNoiseLite
var _ways: FastNoiseLite
var _pillars: FastNoiseLite
var _lakes: FastNoiseLite
var _gems: FastNoiseLite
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
	for rule: Array in VEINS:
		_veins[rule[0]] = [WorldGenerator._noise(world_seed + int(rule[2]), 0.13), rule[1]]


func tile_at(cell: Vector2i) -> int:
	var above := Levels.on(cell, Levels.CAVES)
	if shaft_in(region_of(above)) == above:
		return TileDefs.id_of("CAVE_EXIT")
	var place := CaveGenerator.place_at(_seed, cell)
	if not place.is_empty() and place[0] == "grotto":
		return TileDefs.id_of(CaveGenerator.KEY[place[1]])
	if is_open(cell):
		if _is_lake(cell):
			return TileDefs.id_of("WATER")
		return TileDefs.id_of("GLOWCAP" if _is_glowcap(cell) else "CAVE_FLOOR")
	return _rock_at(cell)


## Hall or passage, whatever lies in it.
func is_open(cell: Vector2i) -> bool:
	if absf(_ways.get_noise_2d(cell.x, cell.y)) < PASSAGE:
		return true
	return _halls.get_noise_2d(cell.x, cell.y) > 0.02 and _pillars.get_noise_2d(cell.x, cell.y) < 0.5


## Lakes keep to the middle of halls, so every passage can be walked.
func _is_lake(cell: Vector2i) -> bool:
	return _halls.get_noise_2d(cell.x, cell.y) > 0.16 and _lakes.get_noise_2d(cell.x, cell.y) > 0.22 \
		and absf(_ways.get_noise_2d(cell.x, cell.y)) > PASSAGE + 0.05


func _is_glowcap(cell: Vector2i) -> bool:
	var region := Vector2i((Vector2(cell) / GLOW_REGION).floor())
	if WorldGenerator.cell_rand(_seed, region, 51) % 100 >= GLOW_PERCENT:
		return false
	var spot := region * GLOW_REGION + Vector2i(1 + WorldGenerator.cell_rand(_seed, region, 52) % (GLOW_REGION - 2),
		1 + WorldGenerator.cell_rand(_seed, region, 53) % (GLOW_REGION - 2))
	if cell != spot:
		return false
	var top := Levels.on(cell, Levels.CAVES)   # not in the landing of a shaft
	var shaft: Variant = shaft_in(region_of(top))
	return (shaft == null or maxi(absi(shaft.x - top.x), absi(shaft.y - top.y)) > 2) and _has_floor(cell, 1)


func _rock_at(cell: Vector2i) -> int:
	for tile: String in _veins:
		if (_veins[tile][0] as FastNoiseLite).get_noise_2d(cell.x, cell.y) > float(_veins[tile][1]):
			return TileDefs.id_of(tile)
	if _gems.get_noise_2d(cell.x, cell.y) > GEM_RARITY:
		return TileDefs.id_of(_caves.gem_of(cell))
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
		if not CaveGenerator.place_at(_seed, cell + step).is_empty():
			return false
	return _has_floor(Levels.on(cell, Levels.DEEPS), 2)


func _has_floor(middle: Vector2i, reach: int) -> bool:
	for x in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			var cell := middle + Vector2i(x, y)
			if not is_open(cell) or _is_lake(cell) or not CaveGenerator.place_at(_seed, cell).is_empty():
				return false
	return true
