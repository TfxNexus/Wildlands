class_name EndlessGenerator
extends RefCounted
## Builds a map with no edges, one cell or chunk at a time. A cell comes out the same
## whatever was generated before it. Not used by the game yet (roadmap 1.1).

const CHUNK := 16
const CACHE_LIMIT := 200000  # cells; caches only save time, so they can be dropped any time

var heights: Heights
var chains: IslandChains
var _caves: CaveGenerator
var _seed: int
var _rules: Dictionary
var _spacing := {}  # tile id -> [reach, gap tile id]
var _height: FastNoiseLite
var _continent: FastNoiseLite
var _heat: FastNoiseLite
var _jitter: FastNoiseLite
var _wet: FastNoiseLite
var _water := TileDefs.id_of("WATER")
var _rock := TileDefs.id_of("CAVE_WALL")
var _raw := {}     # cell -> tile id, before smoothing
var _smooth := {}  # cell -> tile id, after smoothing
var _kept := {}    # cell -> true if its object stays


func _init(world_seed: int, world_gen: int = 5) -> void:
	_seed = world_seed
	chains = IslandChains.new(world_seed, world_gen)
	heights = Heights.new(self, world_seed, world_gen)
	_caves = CaveGenerator.new(world_seed)
	_caves.kinds = CaveKinds.new(world_seed, _wild)
	_rules = JSON.parse_string(FileAccess.get_file_as_string(WorldGenerator.CLIMATE))
	_height = WorldGenerator._noise(world_seed, 0.03)
	_height.fractal_octaves = 4
	_jitter = WorldGenerator._noise(world_seed + 1, 0.025)    # ragged biome borders
	_wet = WorldGenerator._noise(world_seed + 2, 0.022)
	_continent = WorldGenerator._noise(world_seed + 3, 0.006) # big landmasses and seas
	_heat = WorldGenerator._noise(world_seed + 4, 0.004)      # large hot and cold regions
	for tile_name: String in _rules["spacing"]:
		var rule: Dictionary = _rules["spacing"][tile_name]
		_spacing[TileDefs.id_of(tile_name)] = [
			Vector2(rule["reach"][0], rule["reach"][1]), TileDefs.id_of(rule["gap"])]


## The finished tile at any cell, however far away.
func tile_at(cell: Vector2i) -> int:
	if Levels.is_cave(cell):
		return _level_of(cell).tile_at(cell)
	if Levels.is_inside(cell):  # solid until you dig; the outermost rock is plain
		return _caves.rock_at(cell) if heights.real(cell) == cell and not heights.is_edge(Levels.flat(cell)) else _rock
	return heights.cleared(cell, _wild(cell))


## The tile before cliffs and ramps are cleared.
func _wild(cell: Vector2i) -> int:
	var tile := _smoothed(cell)
	if _spacing.has(tile) and not _is_kept(cell):
		tile = _spacing[tile][1]
	return tile


## Nearly the same without working out the hills there, for looking far away.
func roughly(cell: Vector2i) -> int:
	return _raw_tile(cell)


## The natural shaft in a part of the caves, or null (deep_generator.gd).
func shaft_in(region: Vector2i) -> Variant:
	return _caves.deeps.shaft_in(region)


## The natural shaft in a part of the Deeps, or null (core_generator.gd).
func core_shaft_in(region: Vector2i) -> Variant:
	return _caves.deeps.core.shaft_in(region)


## The level of the dungeons, and the gates that lead there.
func dungeons() -> DungeonGenerator:
	return _caves.dungeons


## What makes the level underground that a cell is on.
func _level_of(cell: Vector2i) -> RefCounted:
	if Levels.is_dungeon(cell):
		return _caves.dungeons
	return _caves.deeps.core if Levels.is_core(cell) else _caves.deeps if Levels.is_deep(cell) else _caves


## The chasms and rivers of the level a cell is on.
func chasms_of(cell: Vector2i) -> Chasms:
	return _level_of(cell).chasms


## Where the rock of the level a cell is on is cracked.
func cracks_of(cell: Vector2i) -> Cracks:
	return _level_of(cell).cracks


## The special places of the level a cell is on.
func places_of(cell: Vector2i) -> CavePlaces:
	return _level_of(cell).places


## The kind of cave below a cell: a place in CaveRegions.NAMES.
func cave_kind(cell: Vector2i) -> int:
	return _caves.kinds.at(cell)


## The region of the Deeps at a cell of theirs: a place in CaveRegions.DEEP_NAMES.
func deep_region(cell: Vector2i) -> int:
	return _caves.deeps.region_at(cell)


## The region of the Core at a cell of it: a place in CaveRegions.CORE_NAMES.
func core_region(cell: Vector2i) -> int:
	return _caves.deeps.core.region_at(cell)


## The climate: below -0.35 is snow, above 0.35 desert.
func warmth(cell: Vector2i) -> float:
	return _heat.get_noise_2d(cell.x, cell.y) * 1.6 + _jitter.get_noise_2d(cell.x, cell.y) * 0.2


func is_water(cell: Vector2i) -> bool:
	return _smoothed(cell) == _water


## {cell: tile id} for one 16x16 chunk.
func generate_chunk(chunk: Vector2i) -> Dictionary:
	if _raw.size() > CACHE_LIMIT:
		_raw.clear()
		_smooth.clear()
		_kept.clear()
	var cells := {}
	var plain := Levels.of(chunk * CHUNK) == 0 and heights.is_flat(chunk)
	for x in range(chunk.x * CHUNK, (chunk.x + 1) * CHUNK):
		for y in range(chunk.y * CHUNK, (chunk.y + 1) * CHUNK):
			cells[Vector2i(x, y)] = _wild(Vector2i(x, y)) if plain else tile_at(Vector2i(x, y))
	return cells


## Elevation and climate decide the tile, using the same rules as data/climate.json.
func _raw_tile(cell: Vector2i) -> int:
	var found: Variant = _raw.get(cell)
	if found != null:
		return found
	var x := cell.x
	var y := cell.y
	var h := _height.get_noise_2d(x, y) * 0.8 + _continent.get_noise_2d(x, y) * 0.7 + 0.08
	var chain := chains.near(cell)
	var isle := -1
	if not chain.is_empty():
		h = chains.shaped(chain, cell, h)
		isle = chains.isle_at(cell)
	var tile: String = _rules["highest"]
	for band: Dictionary in _rules["elevation"]:
		if h < float(band["below"]):
			tile = band["tile"]
			break
	var temp := warmth(cell)
	var chance := WorldGenerator.cell_rand(_seed, cell, 7) % 100
	var name := tile
	if isle >= 0:
		name = WorldGenerator._pick(_rules["isles"][IslandChains.NAMES[isle]].get(tile, []), tile, chance)
	elif _rules["mountains"].has(tile):
		name = WorldGenerator._pick(_rules["mountains"][tile], tile, chance)
	elif _rules["beach"].has(tile) and temp >= float(_rules["biomes"][0]["temperature_below"]):
		name = WorldGenerator._pick(_rules["beach"][tile], tile, chance)
	else:
		name = WorldGenerator._apply_biome(
			_rules["biomes"], tile, temp, chance, _wet.get_noise_2d(x, y))
	var id := TileDefs.id_of(name)
	_raw[cell] = id
	return id


## Coast smoothing: a cell flips between land and water when 5 of its 8 neighbours differ.
func _smoothed(cell: Vector2i) -> int:
	var found: Variant = _smooth.get(cell)
	if found != null:
		return found
	var tile := _raw_tile(cell)
	var is_water := tile == _water
	var others := {}
	var total := 0
	for x in range(-1, 2):
		for y in range(-1, 2):
			var next := _raw_tile(cell + Vector2i(x, y))
			if (next == _water) != is_water:
				others[next] = int(others.get(next, 0)) + 1
				total += 1
	if total >= 5:
		var best: int = others.keys()[0]
		for other: int in others:
			if int(others[other]) > int(others[best]):
				best = other
		tile = best
	_smooth[cell] = tile
	return tile


## Spacing: each object has a seeded priority. It stays unless a neighbour with a higher
## priority (lower number) is within reach and stays itself. Asking about that neighbour
## only ever moves to a higher priority, so this always ends, after a few steps.
func _is_kept(cell: Vector2i) -> bool:
	var found: Variant = _kept.get(cell)
	if found != null:
		return found
	var reach: Vector2 = _spacing[_smoothed(cell)][0]
	var mine := [WorldGenerator.cell_rand(_seed, cell, 11), cell]
	var kept := true
	for x in range(-2, 3):
		for y in range(-2, 3):
			if x == 0 and y == 0:
				continue
			var other := cell + Vector2i(x, y)
			var tile := _smoothed(other)
			if not _spacing.has(tile):
				continue
			var r: Vector2 = reach.max(_spacing[tile][0])
			if Vector2(x / r.x, y / r.y).length_squared() >= 1.0:
				continue
			if [WorldGenerator.cell_rand(_seed, other, 11), other] < mine and _is_kept(other):
				kept = false
				break
		if not kept:
			break
	_kept[cell] = kept
	return kept
