class_name WorldGenerator
extends RefCounted
## Turns a seed into a map using the rules in data/biomes.json.
## Changing the output for an existing seed breaks old saves: see SaveSystem.WORLD_GEN.

const PATH := "res://data/biomes.json"


## Returns {Vector2i: tile id} for the whole island.
static func generate(world_seed: int, width: int, height: int) -> Dictionary:
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var noise := _noise(world_seed, 0.03)
	noise.fractal_octaves = 4
	var climate := _noise(world_seed + 1, 0.025)  # second layer: bends the biome borders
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
			grid[cell] = TileDefs.id_of(_apply_biome(rules["biomes"], tile, temp, chance))
	return grid


## Returns {water cell: distance to land}, from 1 (touching) to 3. Open sea is left out.
static func water_depths(grid: Dictionary) -> Dictionary:
	var water := TileDefs.id_of("WATER")
	var sides: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	var depth := {}
	var queue: Array[Vector2i] = []
	for cell: Vector2i in grid:
		if grid[cell] != water:
			continue
		for side in sides:
			if grid.get(cell + side, water) != water:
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
			if grid.has(n) and grid[n] == water and not depth.has(n):
				depth[n] = int(depth[c]) + 1
				queue.append(n)
	return depth


## Deterministic per-cell pseudo-random number (same seed + cell = same value).
static func cell_rand(world_seed: int, cell: Vector2i, salt: int) -> int:
	var h: int = cell.x * 374761393 + cell.y * 668265263 + world_seed * 1274126177 + salt * 2246822519
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return absi(h)


## The first biome whose temperature range fits decides what the elevation tile becomes.
static func _apply_biome(biomes: Array, tile: String, temp: float, chance: int) -> String:
	for biome: Dictionary in biomes:
		if biome.has("temperature_below") and temp >= float(biome["temperature_below"]):
			continue
		if biome.has("temperature_above") and temp <= float(biome["temperature_above"]):
			continue
		for option: Array in biome["replace"].get(tile, []):
			if chance < int(option[1]):
				return option[0]
		return tile
	return tile


static func _noise(noise_seed: int, frequency: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	return noise
