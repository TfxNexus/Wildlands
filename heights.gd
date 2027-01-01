class_name Heights
extends RefCounted
## How high the land is (2.5, D-086): 0 for the ground up to 3 for a peak. It comes from the
## seed, so nothing is saved. Only worlds from world_gen 6 have hills; elsewhere all is 0.
##
## The southern rows of high ground are its cliff face, which nobody can stand on: two rows, so
## that a cliff is taller than you (D-090). On every side there are slopes, gaps in the rock
## where the ground runs down. You can also build ladders and stairs on any edge. Edges keep
## their distance from each other and from water, so a face always has its full height.
##
## Since world_gen 8 the shapes are worked out on blocks of two by two tiles and rounded off,
## which makes broad hills without small dents. Since world_gen 9 slopes are ridges that stand
## out from the hill and really climb (slope.gd), and there are more hills. Older worlds keep
## their land.

const CHUNK := 16
const TOP := 3
const PAD := 16             # cells around a chunk that can change its heights (blocks since gen 8)
const GAP := 3              # tiles between two edges
const FROM := 0.2           # relief where the first hill starts
const STEP := 0.17          # relief from one level to the next
const RAMP_REACH := Vector2i(7, 5)  # no two ramps of the same level closer than this
const CACHE_LIMIT := 900    # chunks
const AROUND: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const SIDES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]
const SIDE_REACH := 5       # the same for ramps on the other three sides
const FIRST_GEN := 6
const SIDES_GEN := 7       # ramps on every side, not only the southern one
const BROAD_GEN := 8       # broad hills with tall cliffs and wide slopes
const BLOCKS := 8          # blocks across a chunk
const BLOCK_GAP := 6       # between two edges: 2 for each block, 3 for a diagonal one
const BROAD_FROM := 0.17
const BROAD_STEP := 0.15
const BROAD_REACH := 7     # no two slopes of the same level and side closer than this
const RIDGE_GEN := 9       # slopes that climb, and more hills
const RIDGE_FROM := 0.1
const RIDGE_STEP := 0.135
const RIDGE_APART := 9     # no two ridges of the same level and side closer than this
const RIDGE_FAR := 5       # tiles from its first tile that a ridge can reach
const SPOT := 8            # tiles: places for a ridge are looked up in squares of this size
## The tiles that the picture of a tree covers, seen from its foot.
const CROWN: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1),
	Vector2i(-2, -1), Vector2i(2, -1), Vector2i(0, -2), Vector2i(-1, -2), Vector2i(1, -2), Vector2i(-2, -2), Vector2i(2, -2), Vector2i(0, -3),
	Vector2i(0, 1), Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-2, 0), Vector2i(2, 0), Vector2i(-1, -3), Vector2i(1, -3)]
## The same for a rock, bush or cactus.
const BESIDE: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(0, -2)]
const DOWNS: Array[Vector2i] = [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]
## Plain ground for the cliffs and the ends of a ramp, where nothing may grow.
const PLAIN := {"beach": "SAND", "grassland": "GRASS", "forest": "FOREST_FLOOR", "desert": "DESERT",
	"snow": "SNOW", "swamp": "SWAMP", "mountains": "MOUNTAIN", "volcano": "BLACK_SAND"}

const NO_RAMP := [Vector2i.ZERO, 0, 0]

## The land kept free for the test rooms of creative mode (showrooms.gd).
const FLAT := Rect2i(-64, -4096, 1024, 128)

## Ladders and stairs you built: cell -> true if creatures can use it too. Kept by world.gd.
var climbs := {}
var decks := {}             # every tile of a bridge -> its tile type (bridges.gd). Kept by world.gd.
var hilly := false          # false in worlds from before 2.5
var face := 1               # rows of rock on a southern side
var ramp_width := 2
var ramp_length := 1        # tiles from the crest to the foot; 1 on the far side of a hill

var ridges := false         # slopes are Slope.ridge, not gaps in the rock

var _built := {}   # cell -> Slope, for the stairs and ladders that lead down to a side
var _spans := {}   # chunk -> {cell: Slope}
var _named := {}   # [first tile, way] -> Slope
var _spots := {}   # square -> [[number, first tile, way, level, what it covers]]
var _map: WeakRef  # the generator, which owns this
var _seed: int
var _low: FastNoiseLite     # the big shapes of the generator's own elevation
var _continent: FastNoiseLite
var _hills: FastNoiseLite
var _raw := {}     # chunk -> PackedInt32Array, before the edges are kept apart
var _done := {}    # chunk -> PackedByteArray
var _flat := {}    # chunk -> true if all of it is level 0
var _sides := false
var _broad := false
var _ways := {}    # cell -> [way down of its ramp or ZERO, tiles from the foot, tiles from its first side]
var _starting := {}  # [cell, way] -> true if a ramp starts here


func _init(map: EndlessGenerator, world_seed: int, world_gen: int) -> void:
	_map = weakref(map)
	_seed = world_seed
	hilly = map != null and world_gen >= FIRST_GEN
	_sides = world_gen >= SIDES_GEN
	_broad = world_gen >= BROAD_GEN
	ridges = world_gen >= RIDGE_GEN
	if _broad:
		face = 2
		ramp_width = 3
		ramp_length = 2
	_low = WorldGenerator._noise(world_seed, 0.03)
	_low.fractal_type = FastNoiseLite.FRACTAL_NONE
	_continent = WorldGenerator._noise(world_seed + 3, 0.006)
	_hills = WorldGenerator._noise(world_seed + 5, 0.013)
	_hills.fractal_type = FastNoiseLite.FRACTAL_NONE


## The one name of a place: a cell inside a hill that has no hill above it is the surface.
func real(cell: Vector2i) -> Vector2i:
	if not Levels.is_inside(cell):
		return cell
	var top := Levels.flat(cell)
	return cell if decks.has(cell) or at(top) >= Levels.of(cell) else top


## Is there more than flat ground in this world?
func has_levels() -> bool:
	return hilly or not decks.is_empty()


## The level of a cell. A face counts as the high ground it belongs to, and the inside of a
## hill as the ground you walk on there.
func at(cell: Vector2i) -> int:
	if decks.has(cell):
		return Levels.of(cell) - 1
	if not hilly or Levels.is_cave(cell):
		return 0
	if Levels.is_inside(cell):
		return mini(at(Levels.flat(cell)), Levels.of(cell) - 1)
	var chunk := Vector2i(cell.x >> 4, cell.y >> 4)
	var found: Variant = _done.get(chunk)
	if found == null:
		found = _settle(chunk)
	return found[(cell.y & 15) * CHUNK + (cell.x & 15)]


## The rock face below a southern edge, ramps included.
func is_face(cell: Vector2i) -> bool:
	return hilly and at(cell) > at(cell + Vector2i.DOWN * face) and not decks.has(cell)


## The lowest tile of a rock face. Any other cell is its own.
func foot(cell: Vector2i) -> Vector2i:
	while is_face(cell) and at(cell + Vector2i.DOWN) == at(cell):
		cell += Vector2i.DOWN
	return cell


## The way down of a natural ramp, or ZERO.
func ramp_way(cell: Vector2i) -> Vector2i:
	if ridges:
		var slope := slope_on(cell)
		return slope.way if slope != null and slope.climb == Vector2i.MAX else Vector2i.ZERO
	return ramp_part(cell)[0]


## The slope whose picture covers this cell, or null. It may hold only a part of the cell.
func slope_on(cell: Vector2i) -> Slope:
	cell = real(cell)
	if not hilly or Levels.is_inside(cell):
		return null
	var one: Slope = _built.get(cell)
	if one != null or not ridges or Levels.is_cave(cell):
		return one
	var chunk := Vector2i(cell.x >> 4, cell.y >> 4)
	var found: Variant = _spans.get(chunk)
	if found == null:
		found = _find_ridges(chunk)
	return found.get(cell)


## The slope you stand on at this very spot, or null.
func slope_at(cell: Vector2i, at_px: Vector2) -> Slope:
	var slope := slope_on(cell)
	return slope if slope != null and slope.holds(at_px) else null


## The height at a spot, also between two levels.
func height_at(cell: Vector2i, at_px: Vector2) -> float:
	var slope := slope_at(cell, at_px)
	if slope != null:
		return slope.height(at_px)
	if is_face(cell):
		var top := float((foot(cell).y - face + 1) * Slope.TILE)
		return at(cell) - clampf((at_px.y - top) / (face * Slope.TILE), 0.0, 1.0)
	return at(cell)


## Notes a ladder or stairs. On a side of a tall cliff they lead down the screen as well.
func set_climb(cell: Vector2i, for_creatures: bool) -> void:
	drop_climb(cell)
	climbs[cell] = for_creatures
	var down := edge_way(cell)
	if down.x == 0 or face != 2 or not _sinks(cell, down, for_creatures):
		return
	var slope := Slope.built(cell, down, at(cell) - 1, for_creatures)
	for x in slope.cells.size.x:
		for y in slope.cells.size.y:
			_built[slope.cells.position + Vector2i(x, y)] = slope


func drop_climb(cell: Vector2i) -> void:
	climbs.erase(cell)
	for near: Vector2i in _built.keys():
		if _built[near].climb == cell:
			_built.erase(near)


## Where stairs or a ladder on this edge would stand and end, besides the edge itself: that
## must be free.
func climb_room(cell: Vector2i, stairs: bool) -> Array[Vector2i]:
	var down := edge_way(cell)
	var out: Array[Vector2i] = []
	if down.x == 0 or face != 2:
		return out
	var long := 2 if stairs else 1
	for i in range(1, long + 1):
		for y in 3:
			out.append(cell + down * i + Vector2i(0, y))
	out.append(cell + down * (long + 1) + Vector2i.DOWN * 2)
	return out


## Is there level ground of the height below for them?
func _sinks(cell: Vector2i, down: Vector2i, stairs: bool) -> bool:
	for low: Vector2i in climb_room(cell, stairs):
		if at(low) != at(cell) - 1 or is_face(low) or slope_on(low) != null:
			return false
	return down.x != 0


## [way down, tiles from the foot, tiles from its left or upper side] of a natural ramp.
func ramp_part(cell: Vector2i) -> Array:
	if not hilly or at(cell) == 0:
		return NO_RAMP
	var found: Variant = _ways.get(cell)
	if found == null:
		found = _find_ramp(cell)
		_ways[cell] = found
	return found


## The way down over a ramp, ladder or stairs, or ZERO.
func way(cell: Vector2i) -> Vector2i:
	cell = real(cell)
	var slope := slope_on(cell)
	if slope != null:
		return slope.way if slope.holds(Vector2(cell * Slope.TILE) + Vector2(8, 8)) else Vector2i.ZERO
	if climbs.is_empty() or not climbs.has(foot(cell)):
		return Vector2i.ZERO if ridges else ramp_way(cell)
	var down := edge_way(cell)
	return Vector2i.ZERO if _built.has(cell + down) and _built[cell + down].climb == cell else down


## Where the ladder or stairs that cover this cell stand, or the cell itself.
func climb_at(cell: Vector2i) -> Vector2i:
	cell = real(cell)
	if _built.has(cell):
		return _built[cell].climb
	return foot(cell) if not climbs.is_empty() and climbs.has(foot(cell)) else cell


## False on a ladder: creatures can't climb one. Over a rock face it covers all rows.
func creatures_fit(cell: Vector2i) -> bool:
	cell = real(cell)
	return climbs.is_empty() or (_built[cell].creatures if _built.has(cell) else climbs.get(foot(cell), true))


## Which way the ground drops at the edge of high ground: where a ladder here would lead.
func edge_way(cell: Vector2i) -> Vector2i:
	if not hilly or Levels.is_inside(real(cell)):
		return Vector2i.ZERO
	if is_face(cell):
		return Vector2i.DOWN
	for down: Vector2i in SIDES:
		if at(cell + down) < at(cell) and not is_face(cell + down):
			return down
	return Vector2i.ZERO


## A ladder over a rock face stands on its lowest tile.
func can_climb(cell: Vector2i, stairs: bool = false) -> bool:
	cell = real(cell)
	if cell != foot(cell) or climbs.has(cell) or is_ramp(cell):
		return false
	var down := edge_way(cell)
	return down != Vector2i.ZERO and slope_on(cell + down) == null and (down.x == 0 or face != 2 or _sinks(cell, down, stairs))


func is_ramp(cell: Vector2i) -> bool:
	return ramp_way(cell) != Vector2i.ZERO


## The lower left tile of a ramp on a southern side.
func is_ramp_start(cell: Vector2i) -> bool:
	if ridges:
		var slope := slope_on(cell)
		return slope != null and slope.way == Vector2i.DOWN and cell == slope.cells.position + Vector2i.DOWN
	return is_face(cell) and _starts(cell, Vector2i.DOWN)


## True beside or on an edge, where the rock is drawn.
func is_edge(cell: Vector2i) -> bool:
	cell = real(cell)
	if not hilly or Levels.is_inside(cell):
		return false
	var level := surface(cell)
	for step in AROUND:
		if ridges and slope_on(cell + step) != null:
			return true
		if surface(cell + step) != level or at(cell + step) != level:
			return true
	return false


## A face you can't walk on.
func is_cliff(cell: Vector2i) -> bool:
	var slope := slope_on(cell)
	if slope != null:  # what lies behind a ridge or under it is no place to stand
		return not slope.holds(Vector2(cell * Slope.TILE) + Vector2(8, 8))
	return is_face(cell) and way(cell) == Vector2i.ZERO


## True where nothing else can be built, dug or grown: cliffs and ramps.
func is_slope(cell: Vector2i) -> bool:
	return is_face(cell) or is_ramp(cell) or _built.has(cell)


## The level of what you see on a cell: a face or ramp belongs to the ground at its foot.
func surface(cell: Vector2i) -> int:
	return at(cell) - (1 if is_face(cell) or (not ridges and is_ramp(cell)) else 0)


## Can someone whose feet are on `from` have a foot on `to`, a cell beside it?
func joined(from: Vector2i, to: Vector2i) -> bool:
	from = real(from)
	to = real(to)
	if not has_levels() or from == to:
		return true
	if Levels.is_inside(from) or Levels.is_inside(to):  # walls and rock are solid by themselves
		return at(from) == at(to) and not is_face(to) and slope_on(from) == null and slope_on(to) == null
	if is_cliff(to):
		return false
	var one := slope_on(from)
	var other := slope_on(to)
	if one != null or other != null:
		if one != null and other != null:
			return one == other
		var slope := one if one != null else other
		var beyond := slope.along(Vector2((to if one != null else from) * Slope.TILE) + Vector2(8, 8))
		return (beyond < 0.0 or beyond > 1.0) and at(to if one != null else from) == slope.level + (1 if beyond < 0.0 else 0)
	var first := way(from)
	var second := way(to)
	if first != Vector2i.ZERO and second != Vector2i.ZERO:
		return first == second
	if first == second:
		return at(from) == at(to)
	var down := first + second  # one of them is zero
	return from.x != to.x if down.x != 0 else from.y != to.y  # only over the two ends


## True if this whole box lies on one level without a cliff or ramp in it.
func is_level(area: Rect2i) -> bool:
	if not hilly:
		return true
	var level := at(area.position)
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			if at(Vector2i(x, y)) != level or is_slope(Vector2i(x, y)):
				return false
	return true


## True if there is no hill in this chunk or right beside it, so nothing to clear.
func is_flat(chunk: Vector2i) -> bool:
	if not hilly:
		return true
	for step: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		at((chunk + step) * CHUNK)
		if not _flat.has(chunk + step):
			return false
	return true


## What may be on a cell: cliffs, ramps and the two ends of a ramp are plain ground.
func cleared(cell: Vector2i, tile: int) -> int:
	if not hilly:
		return tile
	var def := TileDefs.get_def(tile)
	if def["walkable"] and not def.has("hazard"):
		return tile
	var reach: Array[Vector2i] = []
	if ridges and def.has("object"):
		reach = CROWN if def["object"].get("sheet", "") == "trees" else BESIDE
	if not (is_slope(cell) or _ends_ramp(cell) or _spans_two(cell, reach)):
		return tile
	return TileDefs.id_of(PLAIN.get(def.get("biome", ""), "GRASS"))


## Would the picture of a tree or rock here hang over another level? It looked as if it stood
## on both.
func _spans_two(cell: Vector2i, reach: Array[Vector2i]) -> bool:
	if reach.is_empty():
		return false
	var level := at(cell)
	for step in reach:
		if at(cell + step) != level or slope_on(cell + step) != null:
			return true
	return false


func _ends_ramp(cell: Vector2i) -> bool:
	if ridges:
		for step in DOWNS:
			var slope := slope_on(cell + step)
			if slope != null and slope.climb == Vector2i.MAX and (slope.way == step or slope.way == -step):
				return true
		return false
	for step: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]:
		var down := ramp_way(cell + step)
		if down == step or down == -step:
			return true
	return false


## Does one small part of the work for a chunk, so walking never stutters. True when there
## is nothing left to do.
func prepare(chunk: Vector2i) -> bool:
	if not hilly or Levels.of(chunk * CHUNK) != 0:
		return true
	for i in 25 if ridges else 9:  # a ridge depends on the edges two chunks around
		var near := chunk + (Vector2i(i % 5 - 2, i / 5 - 2) if ridges else AROUND[i])
		if _done.has(near):
			continue
		if not _raw.has(near):
			_raw_chunk(near)
			return false
		if Array(_raw[near]).max() > 0:
			var reach := 2 if _broad else 1
			for x in range(-reach, reach + 1):
				for y in range(-reach, reach + 1):
					if not _raw.has(near + Vector2i(x, y)):
						_raw_chunk(near + Vector2i(x, y))
						return false
		_settle(near)
		return false
	if ridges and not _spans.has(chunk):
		_find_ridges(chunk)
		return false
	return true


# --- Working it out ------------------------------------------------------------------

## About how high the land is at a cell, from the noise alone: quick, without its water and edges.
func roughly(cell: Vector2i) -> int:
	var map: EndlessGenerator = _map.get_ref()
	if map.chains.lowers(cell):
		return 0
	var relief := _low.get_noise_2d(cell.x, cell.y) * 0.13 + _continent.get_noise_2d(cell.x, cell.y) * 0.45 + _hills.get_noise_2d(cell.x, cell.y) * 0.5
	return clampi(floori((relief - RIDGE_FROM) / RIDGE_STEP) + 1, 0, TOP)


func _raw_chunk(chunk: Vector2i) -> PackedInt32Array:
	var found: Variant = _raw.get(chunk)
	if found != null:
		return found
	var out := PackedInt32Array()
	var map: EndlessGenerator = _map.get_ref()
	var flat := FLAT.intersects(Rect2i(chunk * CHUNK, Vector2i.ONE * CHUNK))
	if _broad:
		out.resize(BLOCKS * BLOCKS)
		for i in BLOCKS * BLOCKS:
			var cell := chunk * CHUNK + Vector2i(i % BLOCKS, i / BLOCKS) * 2
			if flat or map.is_water(cell) or map.is_water(cell + Vector2i.ONE) \
					or map.is_water(cell + Vector2i.RIGHT) or map.is_water(cell + Vector2i.DOWN):
				out[i] = -1
				continue
			if map.chains.lowers(cell):   # no hills on small islands
				out[i] = 0
				continue
			var relief := _low.get_noise_2d(cell.x, cell.y) * 0.13 + _continent.get_noise_2d(cell.x, cell.y) * 0.45 \
				+ _hills.get_noise_2d(cell.x, cell.y) * 0.5
			out[i] = clampi(floori((relief - (RIDGE_FROM if ridges else BROAD_FROM)) / (RIDGE_STEP if ridges else BROAD_STEP)) + 1, 0, TOP)
		_raw[chunk] = out
		return out
	out.resize(CHUNK * CHUNK)
	for y in CHUNK:
		for x in CHUNK:
			var cell := chunk * CHUNK + Vector2i(x, y)
			if flat or map.is_water(cell):
				out[y * CHUNK + x] = -1
				continue
			var relief := _low.get_noise_2d(cell.x, cell.y) * 0.32 + _continent.get_noise_2d(cell.x, cell.y) * 0.45 \
				+ _hills.get_noise_2d(cell.x, cell.y) * 0.45
			out[y * CHUNK + x] = clampi(floori((relief - FROM) / STEP) + 1, 0, TOP)
	_raw[chunk] = out
	return out


## Keeps edges apart: a cell is at most one level above anything within GAP tiles, two above
## anything within twice that, and so on. Then tops less than five tiles wide go.
func _settle(chunk: Vector2i) -> PackedByteArray:
	if _done.size() > CACHE_LIMIT:
		_done.clear()
		_raw.clear()
		_ways.clear()
		_starting.clear()
		_spans.clear()
		_spots.clear()
		_named.clear()
		_flat.clear()
	var out := PackedByteArray()
	out.resize(CHUNK * CHUNK)
	if Array(_raw_chunk(chunk)).max() <= 0:  # heights only ever get lower from here
		_done[chunk] = out
		_flat[chunk] = true
		return out
	if _broad:
		return _settle_broad(chunk, out)
	var size := CHUNK + 2 * PAD
	var far := PackedInt32Array()
	far.resize(size * size)
	for cy in range(-1, 2):
		for cx in range(-1, 2):
			var part := _raw_chunk(chunk + Vector2i(cx, cy))
			for y in range(maxi(cy * CHUNK, -PAD), mini((cy + 1) * CHUNK, CHUNK + PAD)):
				var row := (y + PAD) * size + PAD
				var from := (y & 15) * CHUNK
				for x in range(maxi(cx * CHUNK, -PAD), mini((cx + 1) * CHUNK, CHUNK + PAD)):
					far[row + x] = part[from + (x & 15)] * GAP
	_spread(far, size)
	var level := PackedInt32Array()
	level.resize(size * size)
	for i in size * size:
		level[i] = maxi(0, ceili(far[i] / float(GAP)))
	for lowest: bool in [true, true, false, false]:  # shrink by two tiles and grow back
		level = _pass(_pass(level, size, 1, lowest), size, size, lowest)
	for y in CHUNK:
		for x in CHUNK:
			out[y * CHUNK + x] = level[(y + PAD) * size + x + PAD]
	_done[chunk] = out
	return out


## Each value becomes at most `straight` more than those beside it, `slant` more at a corner.
static func _spread(far: PackedInt32Array, size: int, straight: int = 1, slant: int = 1) -> void:
	for y in range(1, size):
		for x in size:
			var i := y * size + x
			var best := far[i - size] + straight
			if x > 0:
				best = mini(best, mini(far[i - 1] + straight, far[i - size - 1] + slant))
			if x < size - 1:
				best = mini(best, far[i - size + 1] + slant)
			if best < far[i]:
				far[i] = best
	for y in range(size - 2, -1, -1):
		for x in range(size - 1, -1, -1):
			var i := y * size + x
			var best := far[i + size] + straight
			if x < size - 1:
				best = mini(best, mini(far[i + 1] + straight, far[i + size + 1] + slant))
			if x > 0:
				best = mini(best, far[i + size - 1] + slant)
			if best < far[i]:
				far[i] = best


## The lowest (or highest) of three in a row, `step` apart.
static func _pass(from: PackedInt32Array, size: int, step: int, lowest: bool) -> PackedInt32Array:
	var out := from.duplicate()
	for y in range(1, size - 1):
		for x in range(1, size - 1):
			var i := y * size + x
			out[i] = mini(from[i], mini(from[i - step], from[i + step])) if lowest \
				else maxi(from[i], maxi(from[i - step], from[i + step]))
	return out


## The same on blocks of two by two tiles. Dents and spurs less than four blocks wide go, with
## corners cut off, so the outline is broad and round.
func _settle_broad(chunk: Vector2i, out: PackedByteArray) -> PackedByteArray:
	var size := BLOCKS + 2 * PAD
	var raw := PackedInt32Array()
	raw.resize(size * size)
	for cy in range(-2, 3):
		for cx in range(-2, 3):
			var part := _raw_chunk(chunk + Vector2i(cx, cy))
			for y in BLOCKS:
				for x in BLOCKS:
					raw[(PAD + cy * BLOCKS + y) * size + PAD + cx * BLOCKS + x] = part[y * BLOCKS + x]
	var far := _round(_round(raw, size, false), size, true)
	for i in size * size:
		far[i] = (raw[i] if raw[i] < 0 else far[i]) * BLOCK_GAP
	_spread(far, size, 2, 3)
	for i in size * size:
		far[i] = maxi(0, ceili(far[i] / float(BLOCK_GAP)))
	var level := _round(_round(far, size, true), size, false)
	var highest := 0
	for y in CHUNK:
		for x in CHUNK:
			var here := level[(PAD + y / 2) * size + PAD + x / 2]
			out[y * CHUNK + x] = here
			highest = maxi(highest, here)
	_done[chunk] = out
	if highest == 0:
		_flat[chunk] = true
	return out


## Shrinks (lowest) or grows by a square of four by four blocks without two of its corners, so
## each side keeps a straight piece where a slope fits. One after the other, the shape moves
## there and back again.
static func _round(from: PackedInt32Array, size: int, lowest: bool) -> PackedInt32Array:
	var out := from
	var back := 1 if lowest else -1
	for steps: Array in [[back], [back * size], [1, -1, size, -size, size - 1, 1 - size]]:
		var next := out.duplicate()
		for y in range(1, size - 1):
			for i in range(y * size + 1, y * size + size - 1):
				var best := out[i]
				for step: int in steps:
					best = mini(best, out[i + step]) if lowest else maxi(best, out[i + step])
				next[i] = best
		out = next
	return out


# --- Ramps ---------------------------------------------------------------------------------

## From the first tile of a ramp to the one beside it.
static func _along(down: Vector2i) -> Vector2i:
	return Vector2i.DOWN if down.x != 0 else Vector2i.RIGHT


## You see the far side of a hill foreshortened, so its slopes are short.
func length_of(down: Vector2i) -> int:
	return 1 if down == Vector2i.UP else ramp_length


func _find_ramp(cell: Vector2i) -> Array:
	for down in DOWNS:
		if (down == Vector2i.DOWN) != is_face(cell) or (down != Vector2i.DOWN and not _sides):
			continue
		for back in length_of(down):
			for across in ramp_width:
				if _starts(cell + down * back - _along(down) * across, down):
					return [down, back, across]
	return NO_RAMP


## A ramp starts at its first tile on the edge. Of all places close together the one with the
## lowest number gets it, so every hill has some.
func _starts(cell: Vector2i, down: Vector2i) -> bool:
	if not _could(cell, down):
		return false
	var key := [cell, down]
	if _starting.has(key):
		return _starting[key]
	var reach := Vector2i(SIDE_REACH, SIDE_REACH)
	if _broad:
		reach = Vector2i(BROAD_REACH, BROAD_REACH)
	elif down == Vector2i.DOWN:
		reach = RAMP_REACH
	var mine := [_number(cell, down), cell, down]
	var level := at(cell)
	var yes := true
	for y in range(-reach.y, reach.y + 1):
		for x in range(-reach.x, reach.x + 1):
			var other := cell + Vector2i(x, y)
			if at(other) != level:
				continue
			for its_way: Vector2i in [down] if down == Vector2i.DOWN else SIDES:
				if _could(other, its_way) and [_number(other, its_way), other, its_way] < mine:
					yes = false
					break
			if not yes:
				break
		if not yes:
			break
	_starting[key] = yes
	return yes


func _number(cell: Vector2i, down: Vector2i) -> int:
	return WorldGenerator.cell_rand(_seed, cell, 31 if down == Vector2i.DOWN else 37 + SIDES.find(down))


## A straight piece of edge with high ground on both sides, and room before and behind.
func _could(cell: Vector2i, down: Vector2i) -> bool:
	var level := at(cell)
	if level == 0 or at(cell + down) != level - 1:
		return false
	if down == Vector2i.DOWN:
		for i in range(-1, ramp_width + 1) if _broad else range(ramp_width):
			var one := cell + Vector2i(i, 0)
			if at(one) != level or at(one + down) != level - 1:
				return false
		return true
	var along := _along(down)
	for i in range(-1, ramp_width + 1):
		var one := cell + along * i
		if at(one) != level or is_face(one):
			return false
		if (_broad or (i >= 0 and i < ramp_width)) and (at(one + down) != level - 1 or is_face(one + down)):
			return false
		for back in range(1, length_of(down) + 1):
			if (_broad or (i >= 0 and i < ramp_width)) and (at(one - down * back) != level or is_face(one - down * back)):
				return false
	return true


# --- Ridges --------------------------------------------------------------------------------

## The ridges that cover a part of this chunk. Of all places close together the one with the
## lowest number gets it, so every hill has some, and no two touch.
func _find_ridges(chunk: Vector2i) -> Dictionary:
	var out := {}
	_spans[chunk] = out
	if is_flat(chunk):
		return out
	var here := Rect2i(chunk * CHUNK, Vector2i.ONE * CHUNK)
	for mine: Array in _places(here.grow(RIDGE_FAR)):
		if not here.intersects(mine[4]):
			continue
		var start: Vector2i = mine[1]
		var wins := true
		for other: Array in _places(Rect2i(start, Vector2i.ONE).grow(RIDGE_APART)):
			if other[3] == mine[3] and other < mine and (mine[4].grow(1).intersects(other[4]) \
					or ((other[2] == Vector2i.DOWN) == (mine[2] == Vector2i.DOWN) and _within(start, other[1]))):
				wins = false
				break
		if not wins:
			continue
		var name_ := [start, mine[2]]   # one that crosses into the next chunk is the same there
		if not _named.has(name_):
			_named[name_] = Slope.ridge(start, mine[2], int(mine[3]) - 1)
		var slope: Slope = _named[name_]
		var part := slope.cells.intersection(here)
		for x in part.size.x:
			for y in part.size.y:
				out[part.position + Vector2i(x, y)] = slope
	return out


static func _within(one: Vector2i, other: Vector2i) -> bool:
	return maxi(absi(one.x - other.x), absi(one.y - other.y)) <= RIDGE_APART


## Every place in this area where a ridge could start.
func _places(area: Rect2i) -> Array:
	var out := []
	for x in range(area.position.x >> 3, ((area.end.x - 1) >> 3) + 1):
		for y in range(area.position.y >> 3, ((area.end.y - 1) >> 3) + 1):
			var square := Vector2i(x, y)
			if not _spots.has(square):
				_spots[square] = _look_for_places(square)
			out.append_array(_spots[square])
	return out


func _look_for_places(square: Vector2i) -> Array:
	var out := []
	for x in range(square.x * SPOT, (square.x + 1) * SPOT):
		for y in range(square.y * SPOT, (square.y + 1) * SPOT):
			var cell := Vector2i(x, y)
			var level := at(cell)
			if level == 0:
				continue
			for down in DOWNS:
				if at(cell + down) == level - 1 and _room_for_ridge(cell, down, level):
					out.append([_number(cell, down), cell, down, level, Slope.area(cell, down, Slope.RIDGE_WIDTH, Slope.RIDGE_LONG[down])])
	return out


## A straight piece of edge, high ground behind it, and level ground where the ridge lies.
func _room_for_ridge(cell: Vector2i, down: Vector2i, level: int) -> bool:
	var along := _along(down)
	var behind := 2 if down == Vector2i.DOWN else 1   # past the rows of rock
	for i in range(-1, Slope.RIDGE_WIDTH + 1):
		var one := cell + along * i
		if at(one) != level or is_face(one) != (down == Vector2i.DOWN) or at(one - down * behind) != level or is_face(one - down * behind):
			return false
	var low := Slope.area(cell, down, Slope.RIDGE_WIDTH, Slope.RIDGE_LONG[down])
	if down == Vector2i.DOWN:  # its upper two rows lie on the rock
		low.position.y += 2
		low.size.y -= 2
	low = low.grow_individual(1 if down != Vector2i.RIGHT else 0, 1 if down != Vector2i.DOWN else 0, \
		1 if down != Vector2i.LEFT else 0, 1 if down != Vector2i.UP else 0)
	for x in range(low.position.x, low.end.x):
		for y in range(low.position.y, low.end.y):
			if at(Vector2i(x, y)) != level - 1 or is_face(Vector2i(x, y)):
				return false
	return true
