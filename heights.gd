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
## which makes broad hills without small dents. Older worlds keep their land.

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
const DOWNS: Array[Vector2i] = [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]
## Plain ground for the cliffs and the ends of a ramp, where nothing may grow.
const PLAIN := {"beach": "SAND", "grassland": "GRASS", "forest": "FOREST_FLOOR", "desert": "DESERT",
	"snow": "SNOW", "swamp": "SWAMP", "mountains": "MOUNTAIN"}

const NO_RAMP := [Vector2i.ZERO, 0, 0]

## The land kept free for the test rooms of creative mode (showrooms.gd).
const FLAT := Rect2i(-64, -4096, 1024, 128)

## Ladders and stairs you built: cell -> true if creatures can use it too. Kept by world.gd.
var climbs := {}
var hilly := false          # false in worlds from before 2.5
var face := 1               # rows of rock on a southern side
var ramp_width := 2
var ramp_length := 1        # tiles from the crest to the foot; 1 on the far side of a hill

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
	if _broad:
		face = 2
		ramp_width = 3
		ramp_length = 2
	_low = WorldGenerator._noise(world_seed, 0.03)
	_low.fractal_type = FastNoiseLite.FRACTAL_NONE
	_continent = WorldGenerator._noise(world_seed + 3, 0.006)
	_hills = WorldGenerator._noise(world_seed + 5, 0.013)
	_hills.fractal_type = FastNoiseLite.FRACTAL_NONE


## The level of a cell. A face counts as the high ground it belongs to.
func at(cell: Vector2i) -> int:
	if not hilly or Levels.is_cave(cell):
		return 0
	var chunk := Vector2i(cell.x >> 4, cell.y >> 4)
	var found: Variant = _done.get(chunk)
	if found == null:
		found = _settle(chunk)
	return found[(cell.y & 15) * CHUNK + (cell.x & 15)]


## The rock face below a southern edge, ramps included.
func is_face(cell: Vector2i) -> bool:
	return hilly and at(cell) > at(cell + Vector2i.DOWN * face)


## The lowest tile of a rock face. Any other cell is its own.
func foot(cell: Vector2i) -> Vector2i:
	while is_face(cell) and at(cell + Vector2i.DOWN) == at(cell):
		cell += Vector2i.DOWN
	return cell


## The way down of a natural ramp, or ZERO.
func ramp_way(cell: Vector2i) -> Vector2i:
	return ramp_part(cell)[0]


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
	return edge_way(cell) if climbs.has(foot(cell)) else ramp_way(cell)


## Where the ladder or stairs that cover this cell stand, or the cell itself.
func climb_at(cell: Vector2i) -> Vector2i:
	return foot(cell) if not climbs.is_empty() and climbs.has(foot(cell)) else cell


## False on a ladder: creatures can't climb one. Over a rock face it covers all rows.
func creatures_fit(cell: Vector2i) -> bool:
	return climbs.is_empty() or climbs.get(foot(cell), true)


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


## A ladder over a rock face stands on its lowest tile.
func can_climb(cell: Vector2i) -> bool:
	return cell == foot(cell) and not climbs.has(cell) and ramp_way(cell) == Vector2i.ZERO and edge_way(cell) != Vector2i.ZERO


func is_ramp(cell: Vector2i) -> bool:
	return ramp_way(cell) != Vector2i.ZERO


## The lower left tile of a ramp on a southern side.
func is_ramp_start(cell: Vector2i) -> bool:
	return is_face(cell) and _starts(cell, Vector2i.DOWN)


## True beside or on an edge, where the rock is drawn.
func is_edge(cell: Vector2i) -> bool:
	if not hilly:
		return false
	var level := surface(cell)
	for step in AROUND:
		if surface(cell + step) != level or at(cell + step) != level:
			return true
	return false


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
	if not hilly or Levels.is_cave(chunk * CHUNK):
		return true
	for step in AROUND:
		var near := chunk + step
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
	return true


# --- Working it out ------------------------------------------------------------------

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
			var relief := _low.get_noise_2d(cell.x, cell.y) * 0.13 + _continent.get_noise_2d(cell.x, cell.y) * 0.45 \
				+ _hills.get_noise_2d(cell.x, cell.y) * 0.5
			out[i] = clampi(floori((relief - BROAD_FROM) / BROAD_STEP) + 1, 0, TOP)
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
