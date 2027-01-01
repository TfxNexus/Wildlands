class_name IslandChains
extends RefCounted
## Chains of small islands, each in a sea of its own (3.1, D-150). There are three kinds, by the
## climate where they lie: frost isles, palm isles and fire isles with black sand and a volcano.
## Everything comes from the seed. Only the generator and the heights ask this class, and isles.gd
## for the rest of the game. What grows there is in data/climate.json under "isles".

const GEN := 18              # worlds from here on have them
const REGION := 384          # tiles: at most one chain in each
const PERCENT := 80
const EDGE := 120            # tiles from the border of a region to the middle of a chain
const SPAWN_CLEAR := 210.0   # tiles between the middle and the start of the map
const SPOTS := 8             # places it looks at: the one closest to other seas is taken
const SIZES: Array[float] = [6.5, 8.5, 12.5, 9.0, 7.5, 6.0]
const GAPS := [5.0, 9.0]     # tiles of water between two
const SEA := [17.0, 31.0]    # tiles from an island: open sea up to the first, the old land from the second
const RAGGED := 5.0          # tiles
const SHORE := -0.15         # elevation where land begins (data/climate.json)
const DEEP := -0.6
const MILD := 0.2            # warmth that parts the three kinds
const NAMES: Array[String] = ["frost isles", "palm isles", "fire isles"]

var _seed: int
var _on: bool
var _chains := {}            # region -> {"kind", "middle", "isles": [[middle, radius]], "box"} or {}
var _heat: FastNoiseLite
var _continent: FastNoiseLite
var _shape: FastNoiseLite


func _init(world_seed: int, world_gen: int) -> void:
	_seed = world_seed
	_on = world_gen >= GEN
	_heat = WorldGenerator._noise(world_seed + 4, 0.004)        # the same as the generator's
	_continent = WorldGenerator._noise(world_seed + 3, 0.006)
	_shape = WorldGenerator._noise(world_seed + 31, 0.075)


static func region_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(cell.x / float(REGION)), floori(cell.y / float(REGION)))


func chain_in(region: Vector2i) -> Dictionary:
	if not _chains.has(region):
		_chains[region] = _find(region)
	return _chains[region]


func _find(region: Vector2i) -> Dictionary:
	# a region in the caves or inside a hill has none: only the surface is asked about
	if not _on or Levels.of(region * REGION) != 0 or _roll(region, 1) % 100 >= PERCENT:
		return {}
	var middle := Vector2i.ZERO
	var lowest := INF
	for i in SPOTS:
		var spot := region * REGION + Vector2i(EDGE + _roll(region, 10 + i) % (REGION - 2 * EDGE), EDGE + _roll(region, 30 + i) % (REGION - 2 * EDGE))
		var land := _continent.get_noise_2d(spot.x, spot.y)
		if land < lowest and Vector2(spot).length() >= SPAWN_CLEAR:
			lowest = land
			middle = spot
	if lowest == INF:
		return {}
	# one after the other along a bending line
	var isles := []
	var at := Vector2.ZERO
	var way := TAU * (_roll(region, 2) % 1000) / 1000.0
	var bend := (0.25 + 0.3 * (_roll(region, 3) % 1000) / 1000.0) * (1 if _roll(region, 4) % 2 == 0 else -1)
	var total := Vector2.ZERO
	for i in SIZES.size():
		var radius := SIZES[i] + _roll(region, 50 + i) % 100 / 100.0 * 1.5
		if i > 0:
			at += Vector2.from_angle(way) * (isles[i - 1][1] + radius + lerpf(GAPS[0], GAPS[1], _roll(region, 60 + i) % 100 / 100.0))
			way += bend + (_roll(region, 70 + i) % 100 / 100.0 - 0.5) * 0.7
		isles.append([at, radius])
		total += at
	var box := Rect2(Vector2(middle), Vector2.ZERO)
	for isle: Array in isles:
		isle[0] = Vector2(middle) + isle[0] - total / isles.size()
		box = box.merge(Rect2(isle[0], Vector2.ZERO).grow(isle[1] + SEA[1] + RAGGED))
	var warm := _heat.get_noise_2d(middle.x, middle.y) * 1.6
	return {"kind": 0 if warm < -MILD else 2 if warm > MILD else 1, "middle": middle, "isles": isles, "box": Rect2i(box)}


func _roll(region: Vector2i, salt: int) -> int:
	return WorldGenerator.cell_rand(_seed, region, 3100 + salt)


## The chain whose sea or land a cell may be in, or {}.
func near(cell: Vector2i) -> Dictionary:
	if not _on:
		return {}
	var chain := chain_in(region_of(cell))
	return chain if not chain.is_empty() and (chain["box"] as Rect2i).has_point(cell) else {}


## How many tiles a cell is from the shore of the closest island: below 0 on one.
func off_shore(chain: Dictionary, cell: Vector2i) -> float:
	var best := INF
	for isle: Array in chain["isles"]:
		best = minf(best, (Vector2(cell) - isle[0]).length() - isle[1])
	return best + _shape.get_noise_2d(cell.x, cell.y) * (RAGGED if best > 12.0 else 4.6)


## The elevation at a cell, from what it would be without the chain.
func shaped(chain: Dictionary, cell: Vector2i, height: float) -> float:
	var off := off_shore(chain, cell)
	if off < 0.0:
		return SHORE - off * 0.052
	return lerpf(minf(height, DEEP), height, smoothstep(SEA[0], SEA[1], off))


## Is the land flat here, because of a chain?
func lowers(cell: Vector2i) -> bool:
	var chain := near(cell)
	return not chain.is_empty() and off_shore(chain, cell) < SEA[1]


## The kind of island a cell is on (a place in NAMES), or -1.
func isle_at(cell: Vector2i) -> int:
	var chain := near(cell)
	return chain["kind"] if not chain.is_empty() and off_shore(chain, cell) < 0.0 else -1


## The middle of the closest chain of a kind (-1 for any), or null.
func nearest(from: Vector2i, kind: int = -1, far: int = 5) -> Variant:
	var best: Variant = null
	for x in range(-far, far + 1):
		for y in range(-far, far + 1):
			var chain := chain_in(region_of(from) + Vector2i(x, y))
			if not chain.is_empty() and kind in [-1, chain["kind"]] and (best == null or (chain["middle"] - from).length_squared() < (best - from).length_squared()):
				best = chain["middle"]
	return best
