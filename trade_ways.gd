class_name TradeWays
extends RefCounted
## Finds the way of a trade route (3.0, D-143), over land or over water, also through land that
## isn't loaded. It looks at one tile in each block of 4 x 4, a part each frame, and only at blocks
## that may lie on the way. A road makes it faster, hills slower. trade.gd says from where to where.

const STEP := 4                 # tiles
const AROUND := 80              # tiles it may go round
const SLICE := 2500             # microseconds each frame
const SHORE := 34               # tiles: they come this far to a boat
const PAVED := 3                # tiles of road in a block that make it part of the road
const STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const FORGET := 20000           # milliseconds that a way is remembered while things are built


## One search. `state`: "" while it goes on, "found" or "none".
class Way:
	var from: Vector2i
	var to: Vector2i
	var by: String
	var any_shore := false      # a boat to a village lands where there is water
	var state := ""
	var path: Array[Vector2i] = []   # every fourth tile
	var time := 0.0             # seconds
	var road := 0.0             # how much of it is road, 0 to 1
	var made := 0
	var of := 0                 # Building.changes at that time
	var _open: Array = []       # a heap of [cost and what is left at least, node]
	var _cost := {}
	var _came := {}
	var _done := {}
	var _goal := Vector2i.ZERO
	var _box := Rect2i()


var _world: Node2D
var _ways := {}                 # [from, to, by] -> Way
var _queue: Array[Way] = []
var _paved := {}                # block -> tiles of road in it
var _paved_at := -100000


func _init(world: Node2D) -> void:
	_world = world


## The way from cell to cell; look at its `state`.
func ask(from: Vector2i, to: Vector2i, by: String, any_shore: bool = false) -> Way:
	var key := [from, to, by]
	var old: Way = _ways.get(key)
	if old != null and (old.state == "" or old.of == _world.building.changes or Time.get_ticks_msec() - old.made < FORGET):
		return old
	var way := Way.new()
	way.from = from
	way.to = to
	way.by = by
	way.any_shore = any_shore
	way.of = _world.building.changes
	_ways[key] = way
	_queue.append(way)
	_begin(way)
	return way


## Call every frame.
func update() -> void:
	var until := Time.get_ticks_usec() + SLICE
	while not _queue.is_empty() and Time.get_ticks_usec() < until:
		for i in 12:
			if _step(_queue[0]):
				_queue.pop_front()
				break


static func block_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(cell.x / float(STEP)), floori(cell.y / float(STEP)))


static func middle_of(block: Vector2i) -> Vector2i:
	return block * STEP + Vector2i(STEP / 2, STEP / 2)


# --- What the land is like -----------------------------------------------------------------------

func is_wet(cell: Vector2i) -> bool:
	if GameState.places.has(cell):
		var ground := int(GameState.places[cell][WorldData.GROUND])
		if ground != WorldData.NOTHING:
			return ground == _world.T.WATER
	if _world._base.has(cell) or _world.map == null:
		return int(_world._base.get(cell, _world.T.WATER)) == _world.T.WATER
	return _world.map.generator.roughly(cell) == _world.T.WATER


func _height(cell: Vector2i) -> int:
	return _world.map.generator.heights.roughly(cell) if _world.map != null and _world.map.generator.heights.hilly else 0


## Is there room for a boat in a block?
func is_sea(block: Vector2i) -> bool:
	var cell := middle_of(block)
	return is_wet(cell) and is_wet(cell + Vector2i(2, 0)) and is_wet(cell - Vector2i(2, 0)) and is_wet(cell + Vector2i(0, 1)) and is_wet(cell - Vector2i(0, 1))


## Every road there is: those between villages, as far as you know them, and what you paved.
func _look_at_roads() -> void:
	if Time.get_ticks_msec() - _paved_at < 5000:
		return
	_paved_at = Time.get_ticks_msec()
	_paved.clear()
	for cell: Vector2i in _world.landmarks.roads.cells:
		_paved[block_of(cell)] = int(_paved.get(block_of(cell), 0)) + 1
	var dirt := TileDefs.id_of("DIRT")
	for cell: Vector2i in GameState.places:
		var row: Array = GameState.places[cell]
		if Levels.of(cell) == 0 and (int(row[WorldData.COVER]) != WorldData.NOTHING or int(row[WorldData.GROUND]) == dirt):
			_paved[block_of(cell)] = int(_paved.get(block_of(cell), 0)) + 1


func is_road(block: Vector2i) -> bool:
	return int(_paved.get(block, 0)) >= PAVED


# --- Looking for it --------------------------------------------------------------------------------

func _begin(way: Way) -> void:
	_look_at_roads()
	way._box = Rect2i(block_of(way.from), Vector2i.ONE).merge(Rect2i(block_of(way.to), Vector2i.ONE)).grow(AROUND / STEP)
	var start := block_of(way.from)
	way._goal = block_of(way.to)
	if way.by == "boat":
		start = _sea_by(start)
		if not way.any_shore:
			way._goal = _sea_by(way._goal)
		if start == Vector2i.MAX or way._goal == Vector2i.MAX:
			way.state = "none"
			way.made = Time.get_ticks_msec()
			return
	way._cost[start] = 0.0
	way._came[start] = start
	_push(way._open, [_least(way, start), start])


## The nearest block where a boat can lie, or MAX.
func _sea_by(block: Vector2i) -> Vector2i:
	for reach in 3:
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				if maxi(absi(x), absi(y)) == reach and is_sea(block + Vector2i(x, y)):
					return block + Vector2i(x, y)
	return Vector2i.MAX


static func _fastest(by: String) -> float:
	return float(Trade.data()["speed"]["boat" if by == "boat" else "road"])


## Seconds it still takes at the very least.
static func _least(way: Way, block: Vector2i) -> float:
	var away := (way._goal - block).abs()
	var far := (maxi(away.x, away.y) + 0.414 * mini(away.x, away.y)) * STEP
	if way.any_shore:
		far = maxf(0.0, far - SHORE * 1.42)
	return far / _fastest(way.by)


## One block further. True when this one is decided.
func _step(way: Way) -> bool:
	if way.state != "":
		return true
	if way._open.is_empty():
		way.state = "none"
		way.made = Time.get_ticks_msec()
		return true
	var here: Vector2i = _pop(way._open)[1]
	if way._done.has(here):
		return false
	way._done[here] = true
	if here == way._goal or (way.any_shore and way.by == "boat" and Vector2(here - way._goal).length() * STEP <= SHORE):
		_finish(way, here)
		return true
	var speeds: Dictionary = Trade.data()["speed"]
	var high := _height(middle_of(here)) if way.by != "boat" else 0
	for step in STEPS:
		var next := here + step
		if way._done.has(next) or not way._box.has_point(next):
			continue
		var cost := STEP * (1.414 if step.x != 0 and step.y != 0 else 1.0)
		if way.by == "boat":
			if not is_sea(next):
				continue
			cost /= float(speeds["boat"])
		else:
			var road := is_road(next)
			if not road and next != way._goal and is_wet(middle_of(next)):
				continue
			cost /= float(speeds["road" if road else "land"])
			if not road and _height(middle_of(next)) != high:
				cost += float(Trade.data()["climb"])
		var sum: float = way._cost[here] + cost
		if sum < float(way._cost.get(next, INF)):
			way._cost[next] = sum
			way._came[next] = here
			_push(way._open, [sum + _least(way, next), next])
	return false


func _finish(way: Way, last: Vector2i) -> void:
	way.state = "found"
	way.time = maxf(8.0, way._cost[last])
	way.made = Time.get_ticks_msec()
	var at := last
	var roads := 0
	while way._came[at] != at:
		way.path.push_front(middle_of(at))
		roads += int(is_road(at))
		at = way._came[at]
	way.path.push_front(middle_of(at))
	way.road = 0.0 if way.by == "boat" else float(roads) / maxi(1, way.path.size() - 1)
	if way.by != "boat":
		way.path[0] = way.from
		way.path[-1] = way.to
	for kept: Variant in [way._open, way._cost, way._came, way._done]:
		kept.clear()


# --- A heap ---------------------------------------------------------------------------------------

static func _push(heap: Array, one: Array) -> void:
	heap.append(one)
	var i := heap.size() - 1
	while i > 0:
		var up := (i - 1) / 2
		if heap[up][0] <= one[0]:
			break
		heap[i] = heap[up]
		i = up
	heap[i] = one


static func _pop(heap: Array) -> Array:
	var first: Array = heap[0]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return first
	var i := 0
	while true:
		var down := i * 2 + 1
		if down >= heap.size():
			break
		if down + 1 < heap.size() and heap[down + 1][0] < heap[down][0]:
			down += 1
		if heap[down][0] >= last[0]:
			break
		heap[i] = heap[down]
		i = down
	heap[i] = last
	return first
