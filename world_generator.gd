class_name WorldGenerator
extends RefCounted
## Turns a seed into a map using the rules in data/biomes.json.
## Changing the output for an existing seed breaks old saves: see SaveSystem.WORLD_GEN.

const PATH := "res://data/biomes.json"      # map rules 1 and 2 (old saves)
const CLIMATE := "res://data/climate.json"  # map rules 3: temperature and moisture


## Returns {Vector2i: tile id} for the whole island.
static func generate(world_seed: int, width: int, height: int, world_gen: int = SaveSystem.WORLD_GEN) -> Dictionary:
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CLIMATE if world_gen >= 3 else PATH))
	var noise := _noise(world_seed, 0.03)
	noise.fractal_octaves = 4
	var climate := _noise(world_seed + 1, 0.025)  # second layer: bends the biome borders
	var wet := _noise(world_seed + 2, 0.022)
	var center := Vector2(width / 2.0, height / 2.0)
	var grid := {}
	for x in width:
		for y in height:
			var cell := Vector2i(x, y)
			var d := Vector2(x, y).distance_to(center) / (width / 2.0)
			var h := noise.get_noise_2d(x, y) + 0.3 - d * d  # island falloff
			var tile: String = rules["highest"]
			for band: Dictionary in rules["elevation"]:
				if h < float(band["below"]):
					tile = band["tile"]
					break
			var temp := (y - center.y) / center.y + climate.get_noise_2d(x, y) * 0.35
			var chance := cell_rand(world_seed, cell, 7) % 100
			var name := tile
			if world_gen < 3:
				name = _apply_biome(rules["biomes"], tile, temp, chance)
			elif rules["mountains"].has(tile):
				name = _pick(rules["mountains"][tile], tile, chance)
			elif rules["beach"].has(tile) and temp >= float(rules["biomes"][0]["temperature_below"]):
				name = _pick(rules["beach"][tile], tile, chance)
			else:
				name = _apply_biome(rules["biomes"], tile, temp, chance, wet.get_noise_2d(x, y))
			grid[cell] = TileDefs.id_of(name)
	if world_gen >= 2:  # older saves keep their old map
		_smooth_coast(grid)
		_space_out(grid, world_seed, rules["spacing"])
	return grid


## Removes one-tile spikes and notches, so coastlines curve instead of zigzagging.
## A cell flips between land and water when at least 5 of its 8 neighbours are the other.
static func _smooth_coast(grid: Dictionary) -> void:
	var water := TileDefs.id_of("WATER")
	var before := grid.duplicate()
	for cell: Vector2i in before:
		var is_water: bool = before[cell] == water
		var others := {}  # neighbour tile id -> how many, only those of the other kind
		var total := 0
		for x in range(-1, 2):
			for y in range(-1, 2):
				var tile: int = before.get(cell + Vector2i(x, y), water)
				if (tile == water) != is_water:
					others[tile] = int(others.get(tile, 0)) + 1
					total += 1
		if total < 5:
			continue
		var best: int = others.keys()[0]
		for tile: int in others:
			if int(others[tile]) > int(others[best]):
				best = tile
		grid[cell] = best


## Leaves room between trees, rocks, cacti and bushes. Cells are visited in a random (but
## seeded) order; one keeps its object only if no earlier one is within reach. The others
## become open ground, so forests can be walked through.
static func _space_out(grid: Dictionary, world_seed: int, spacing: Dictionary) -> void:
	var rules := {}  # tile id -> [reach, gap tile id]
	for tile_name: String in spacing:
		var rule: Dictionary = spacing[tile_name]
		rules[TileDefs.id_of(tile_name)] = [Vector2(rule["reach"][0], rule["reach"][1]), TileDefs.id_of(rule["gap"])]
	var order: Array = []
	for cell: Vector2i in grid:
		if rules.has(grid[cell]):
			order.append([cell_rand(world_seed, cell, 11), cell])
	order.sort()
	var kept := {}  # Vector2i -> reach
	for entry: Array in order:
		var cell: Vector2i = entry[1]
		var rule: Array = rules[grid[cell]]
		if _has_room(kept, cell, rule[0]):
			kept[cell] = rule[0]
		else:
			grid[cell] = rule[1]


## True if nothing already kept is inside the oval around this cell.
static func _has_room(kept: Dictionary, cell: Vector2i, reach: Vector2) -> bool:
	for x in range(-2, 3):
		for y in range(-2, 3):
			var other: Variant = kept.get(cell + Vector2i(x, y))
			if other == null:
				continue
			var r := reach.max(other)
			if Vector2(x / r.x, y / r.y).length_squared() < 1.0:
				return false
	return true


## Returns {water cell: distance to land}, from 1 (touching) to 3. Open sea is left out.
static func water_depths(grid: Dictionary) -> Dictionary:
	var water := TileDefs.id_of("WATER")
	var sides: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	var dock := TileDefs.id_of("DOCK")   # water goes on under it
	var depth := {}
	var queue: Array[Vector2i] = []
	for cell: Vector2i in grid:
		if grid[cell] != water and grid[cell] != dock:
			continue
		for side in sides:
			if not grid.get(cell + side, water) in [water, dock]:
				depth[cell] = 1
				queue.append(cell)
				break
	var i := 0
	while i < queue.size():
		var c := queue[i]
		i += 1
		if int(depth[c]) >= 3:
			continue
		for side in sides:
			var n := c + side
			if grid.has(n) and (grid[n] == water or grid[n] == dock) and not depth.has(n):
				depth[n] = int(depth[c]) + 1
				queue.append(n)
	return depth


## Deterministic per-cell pseudo-random number (same seed + cell = same value).
static func cell_rand(world_seed: int, cell: Vector2i, salt: int) -> int:
	var h: int = cell.x * 374761393 + cell.y * 668265263 + world_seed * 1274126177 + salt * 2246822519
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return absi(h)


## `options` are [tile, upper limit] pairs; chance is 0 to 99.
static func _pick(options: Array, tile: String, chance: int) -> String:
	for option: Array in options:
		if chance < int(option[1]):
			return option[0]
	return tile


## The first biome whose temperature and moisture ranges fit decides what the elevation tile becomes.
static func _apply_biome(biomes: Array, tile: String, temp: float, chance: int, moisture: float = 0.0) -> String:
	for biome: Dictionary in biomes:
		if biome.has("temperature_below") and temp >= float(biome["temperature_below"]):
			continue
		if biome.has("temperature_above") and temp <= float(biome["temperature_above"]):
			continue
		if biome.has("moisture_above") and moisture <= float(biome["moisture_above"]):
			continue
		return _pick(biome["replace"].get(tile, []), tile, chance)
	return tile


static func _noise(noise_seed: int, frequency: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	return noise
