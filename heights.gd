class_name Heights
extends RefCounted
## How high the land is (2.5, D-086): 0 for the ground up to 3 for a peak. It comes from the
## seed, so nothing is saved. Only worlds from world_gen 6 have hills; elsewhere all is 0.
##
## The southern row of high ground is its cliff face, which nobody can stand on. Some faces
## are a ramp, two tiles wide. On the other sides a ramp cuts into the edge. You can also
## build ladders and stairs on any edge. Two edges are always at least
## three tiles apart and water keeps its distance, so a face is exactly one tile high.

const CHUNK := 16
const TOP := 3
const PAD := 16             # tiles around a chunk that can change its heights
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
## Plain ground for the cliffs and the ends of a ramp, where nothing may grow.
const PLAIN := {"beach": "SAND", "grassland": "GRASS", "forest": "FOREST_FLOOR", "desert": "DESERT",
	"snow": "SNOW", "swamp": "SWAMP", "mountains": "MOUNTAIN"}

## The land kept free for the test rooms of creative mode (showrooms.gd).
const FLAT := Rect2i(-64, -4096, 1024, 128)

## Ladders and stairs you built: cell -> true if creatures can use it too. Kept by world.gd.
var climbs := {}
var hilly := false          # false in worlds from before 2.5

var _map: WeakRef  # the generator, which owns this
var _seed: int
var _low: FastNoiseLite     # the big shapes of the generator's own elevation
var _continent: FastNoiseLite
var _hills: FastNoiseLite
var _raw := {}     # chunk -> PackedInt32Array, before the edges are kept apart
var _done := {}    # chunk -> PackedByteArray
var _flat := {}    # chunk -> true if all of it is level 0
var _sides := false
var _ways := {}    # cell -> way down of its ramp, or ZERO
var _side_starts := {}  # [cell, way] -> true
var _ramps := {}   # cell -> true if a ramp starts here (its left half)


func _init(map: EndlessGenerator, world_seed: int, world_gen: int) -> void:
	_map = weakref(map)
	_seed = world_seed
	hilly = map != null and world_gen >= FIRST_GEN
	_sides = world_gen >= SIDES_GEN
	_low = WorldGenerator._noise(world_seed, 0.03)
	_low.fractal_type = FastNoiseLite.FRACTAL_NONE
	_continent = WorldGenerator._noise(world_seed + 3, 0.006)
	_hills = WorldGenerator._noise(world_seed + 5, 0.013)
	_hills.fractal_type = FastNoiseLite.FRACTAL_NONE


## The level of a cell. A face counts as the high ground it belongs to.
func at(cell: Vector2i) -> int:
	if not hilly or CaveGenerator.is_under(cell):
		return 0
	var chunk := Vector2i(cell.x >> 4, cell.y >> 4)
	var found: Variant = _done.get(chunk)
	if found == null:
		found = _settle(chunk)
	return found[(cell.y & 15) * CHUNK + (cell.x & 15)]


## The rock face below a southern edge, ramps included.
func is_face(cell: Vector2i) -> bool:
	return hilly and at(cell) > at(cell + Vector2i.DOWN)


## The way down of a natural ramp, or ZERO.
func ramp_way(cell: Vector2i) -> Vector2i:
	if not hilly or at(cell) == 0:
		return Vector2i.ZERO
	var found: Variant = _ways.get(cell)
	if found == null:
		found = _find_way(cell)
		_ways[cell] = found
	return found


## The way down over a ramp, ladder or stairs, or ZERO.
func way(cell: Vector2i) -> Vector2i:
	return edge_way(cell) if climbs.has(cell) else ramp_way(cell)


## Which way the ground drops at the edge of high ground: where a ladder here would lead.
func edge_way(cell: Vector2i) -> Vector2i:
	if not hilly:
		return Vector2i.ZERO
	if is_face(cell):
		return Vector2i.DOWN
	for down: Vector2i in SIDES:
		if at(cell + down) < at(cell) and not is_face(cell + down):
			return down
	return Vector2i.ZERO


func can_climb(cell: Vector2i) -> bool:
	return not climbs.has(cell) and ramp_way(cell) == Vector2i.ZERO and edge_way(cell) != Vector2i.ZERO


func is_ramp(cell: Vector2i) -> bool:
	return ramp_way(cell) != Vector2i.ZERO


## The left half of a ramp on a southern side.
func is_ramp_start(cell: Vector2i) -> bool:
	return is_face(cell) and _starts_ramp(cell)


## A face you can't walk on.
func is_cliff(cell: Vector2i) -> bool:
	return is_face(cell) and way(cell) == Vector2i.ZERO


## True where nothing else can be built, dug or grown: cliffs and ramps.
func is_slope(cell: Vector2i) -> bool:
	return is_face(cell) or is_ramp(cell)


## The level of what you see on a cell: a face or ramp belongs to the ground at its foot.
func surface(cell: Vector2i) -> int:
	return at(cell) - (1 if is_slope(cell) else 0)


## Can someone whose feet are on `from` have a foot on `to`, a cell beside it?
func joined(from: Vector2i, to: Vector2i) -> bool:
	if not hilly or from == to:
		return true
	if is_cliff(to):
		return false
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
	if not hilly or not (is_slope(cell) or _ends_ramp(cell)):
		return tile
	var def := TileDefs.get_def(tile)
	if def["walkable"] and not def.has("hazard"):
		return tile
	return TileDefs.id_of(PLAIN.get(def.get("biome", ""), "GRASS"))


func _ends_ramp(cell: Vector2i) -> bool:
	for step: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]:
		var down := ramp_way(cell + step)
		if down == step or down == -step:
			return true
	return false


## Does one small part of the work for a chunk, so walking never stutters. True when there
## is nothing left to do.
func prepare(chunk: Vector2i) -> bool:
	if not hilly or CaveGenerator.is_under(chunk * CHUNK):
		return true
	for step in AROUND:
		var near := chunk + step
		if _done.has(near):
			continue
		if not _raw.has(near):
			_raw_chunk(near)
			return false
		if Array(_raw[near]).max() > 0:
			for beside in AROUND:
				if not _raw.has(near + beside):
					_raw_chunk(near + beside)
					return false
		_settle(near)
		return false
	return true


# --- Working it out ------------------------------------------------------------------

func _raw_chunk(chunk: Vector2i) -> PackedInt32Array:
	var found: Variant = _raw.get(chunk)
	if found != null:
		return found
	var out := PackedInt32Array()
	out.resize(CHUNK * CHUNK)
	var map: EndlessGenerator = _map.get_ref()
	var flat := FLAT.intersects(Rect2i(chunk * CHUNK, Vector2i.ONE * CHUNK))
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
		_ramps.clear()
		_ways.clear()
		_side_starts.clear()
		_flat.clear()
	var out := PackedByteArray()
	out.resize(CHUNK * CHUNK)
	if Array(_raw_chunk(chunk)).max() <= 0:  # heights only ever get lower from here
		_done[chunk] = out
		_flat[chunk] = true
		return out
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


## Each value becomes at most one more than the lowest beside it (corners count as beside).
static func _spread(far: PackedInt32Array, size: int) -> void:
	for y in range(1, size):
		for x in size:
			var i := y * size + x
			var best := far[i - size]
			if x > 0:
				best = mini(best, mini(far[i - 1], far[i - size - 1]))
			if x < size - 1:
				best = mini(best, far[i - size + 1])
			if best + 1 < far[i]:
				far[i] = best + 1
	for y in range(size - 2, -1, -1):
		for x in range(size - 1, -1, -1):
			var i := y * size + x
			var best := far[i + size]
			if x < size - 1:
				best = mini(best, mini(far[i + 1], far[i + size + 1]))
			if x > 0:
				best = mini(best, far[i + size - 1])
			if best + 1 < far[i]:
				far[i] = best + 1


## The lowest (or highest) of three in a row, `step` apart.
static func _pass(from: PackedInt32Array, size: int, step: int, lowest: bool) -> PackedInt32Array:
	var out := from.duplicate()
	for y in range(1, size - 1):
		for x in range(1, size - 1):
			var i := y * size + x
			out[i] = mini(from[i], mini(from[i - step], from[i + step])) if lowest \
				else maxi(from[i], maxi(from[i - step], from[i + step]))
	return out


## Two faces side by side in one row could carry a ramp. Of all such places close together
## the one with the lowest number gets it, so every cliff has at least one.
func _starts_ramp(cell: Vector2i) -> bool:
	var found: Variant = _ramps.get(cell)
	if found != null:
		return found
	var yes := _could_ramp(cell)
	if yes:
		var mine := [WorldGenerator.cell_rand(_seed, cell, 31), cell]
		var level := at(cell)
		for y in range(-RAMP_REACH.y, RAMP_REACH.y + 1):
			for x in range(-RAMP_REACH.x, RAMP_REACH.x + 1):
				var other := cell + Vector2i(x, y)
				if other != cell and at(other) == level and _could_ramp(other) \
						and [WorldGenerator.cell_rand(_seed, other, 31), other] < mine:
					yes = false
					break
			if not yes:
				break
	_ramps[cell] = yes
	return yes


func _could_ramp(cell: Vector2i) -> bool:
	if not is_face(cell):
		return false
	var beside := cell + Vector2i.RIGHT
	return at(beside) == at(cell) and is_face(beside)


func _find_way(cell: Vector2i) -> Vector2i:
	if is_face(cell):
		return Vector2i.DOWN if _starts_ramp(cell) or _starts_ramp(cell + Vector2i.LEFT) else Vector2i.ZERO
	if _sides:
		for down in SIDES:
			if _starts_side(cell, down) or _starts_side(cell - _along(down), down):
				return down
	return Vector2i.ZERO


## From the first tile of a side ramp to its second.
static func _along(down: Vector2i) -> Vector2i:
	return Vector2i.DOWN if down.x != 0 else Vector2i.RIGHT


## True for the upper or left half of a natural ramp on one of the other three sides.
func is_first_half(cell: Vector2i) -> bool:
	return _starts_side(cell, ramp_way(cell))


## As on the southern side: of all places close together, one gets the ramp.
func _starts_side(cell: Vector2i, down: Vector2i) -> bool:
	if not _could_side(cell, down):
		return false
	var key := [cell, down]
	if _side_starts.has(key):
		return _side_starts[key]
	var mine := [_side_number(cell, down), cell, down]
	var level := at(cell)
	var yes := true
	for y in range(-SIDE_REACH, SIDE_REACH + 1):
		for x in range(-SIDE_REACH, SIDE_REACH + 1):
			var other := cell + Vector2i(x, y)
			if at(other) != level:
				continue
			for its_way in SIDES:
				if _could_side(other, its_way) and [_side_number(other, its_way), other, its_way] < mine:
					yes = false
					break
			if not yes:
				break
		if not yes:
			break
	_side_starts[key] = yes
	return yes


func _side_number(cell: Vector2i, down: Vector2i) -> int:
	return WorldGenerator.cell_rand(_seed, cell, 37 + SIDES.find(down))


## Two tiles along a straight edge, open ground before and behind them, and high ground on
## both sides.
func _could_side(cell: Vector2i, down: Vector2i) -> bool:
	var level := at(cell)
	if down == Vector2i.ZERO or level == 0 or at(cell + down) != level - 1:
		return false
	var along := _along(down)
	for one: Vector2i in [cell, cell + along]:
		if at(one) != level or is_face(one) or at(one + down) != level - 1 or is_face(one + down) \
				or at(one - down) != level or is_face(one - down):
			return false
	for beside: Vector2i in [cell - along, cell + along * 2]:
		if at(beside) != level or is_face(beside):
			return false
	return true
