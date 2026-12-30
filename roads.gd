class_name Roads
extends RefCounted
## Roads between villages (2.8, D-128). Which areas a road runs through comes from the seed: from
## village to village, along the rows and columns of areas. Two neighbours meet at a spot on their
## border that both work out in the same way, so an area can lay its part without knowing the other.
## A road is plain ground, two tiles wide. It takes the natural slopes up and down, and
## crosses water on a bridge of at most LONG tiles.

const SIZE := Villages.SIZE
const ROWS := 8               # of an area looked at in one step
const LONG := 12              # tiles of water under a bridge
const WET := 8.0              # how much a road would rather go round
const LAND := 0.6             # of an area must be land for a road to go there
const SIGN := 30              # the number of the signpost of an area, see Villages.key_of()
const SIDES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const NOWHERE := Vector2i.MAX

var cells := {}               # of every road so far

var _world: Node2D
var _marks: Landmarks
var _routes := {}             # [block, side] -> areas in a row, or []
var _meets := {}              # [area, side] -> the first of the two cells on this side of the border
var _land := {}               # area -> what rivers.gd saw there
var _work := {}               # area -> how far its road is


func _init(world: Node2D, marks: Landmarks) -> void:
	_world = world
	_marks = marks


# --- Which way ----------------------------------------------------------------------------------

## The areas from the village of a block to that of the next one to the right or below.
func _route(block: Vector2i, side: Vector2i) -> Array:
	var key := [block, side]
	if _routes.has(key):
		return _routes[key]
	var villages := _marks.villages
	var from := villages.spot(block)
	var to := villages.spot(block + side)
	_routes[key] = []
	if from == NOWHERE or to == NOWHERE:
		return []
	var first := WorldGenerator.cell_rand(_world.world_seed, block, 1300 + side.x) % 2
	for turn in 2:
		var across := (turn + first) % 2 == 0
		var way := [from]
		for leg in 2:
			var at: Vector2i = way.back()
			var step := Vector2i(signi(to.x - at.x), 0) if across == (leg == 0) else Vector2i(0, signi(to.y - at.y))
			while (at.x != to.x if step.x != 0 else at.y != to.y) and step != Vector2i.ZERO:
				at += step
				way.append(at)
		if way.all(func(area: Vector2i) -> bool: return villages.dry(area) >= LAND):
			_routes[key] = way
			break
	return _routes[key]


## The sides of an area where a road goes on into the next.
func sides(area: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not _marks.villages.on():
		return out
	var block := Villages.block_of(area)
	for pair: Array in [[block, Vector2i.RIGHT], [block, Vector2i.DOWN], [block + Vector2i.LEFT, Vector2i.RIGHT], [block + Vector2i.UP, Vector2i.DOWN]]:
		var way := _route(pair[0], pair[1])
		var i := way.find(area)
		if i < 0:
			continue
		for next: int in [i - 1, i + 1]:
			if next >= 0 and next < way.size() and not out.has(way[next] - area):
				out.append(way[next] - area)
	return out


## Where the road crosses the border on a side: the upper or left one of two cells of this area.
func meeting(area: Vector2i, side: Vector2i) -> Vector2i:
	if side == Vector2i.LEFT or side == Vector2i.UP:
		var other := meeting(area + side, -side)
		return other - side if other != NOWHERE else NOWHERE
	var key := [area, side]
	if _meets.has(key):
		return _meets[key]
	_meets[key] = NOWHERE
	var along := Vector2i(side.y, side.x)
	var from := area * SIZE + side * (SIZE - 1)
	var wish := 14 + WorldGenerator.cell_rand(_world.world_seed, area, 1310 + side.x) % 36
	for away in SIZE:
		for at: int in [wish - away, wish + away]:
			if at >= 6 and at < SIZE - 7 and _fits(from + along * at, along, side):
				_meets[key] = from + along * at
				return _meets[key]
	return NOWHERE


func _fits(cell: Vector2i, along: Vector2i, side: Vector2i) -> bool:
	var heights: Heights = _world.map.generator.heights
	var level := heights.at(cell)
	for step: Vector2i in [Vector2i.ZERO, along, side, along + side, -side, along - side, side * 2, along + side * 2]:
		if heights.at(cell + step) != level or heights.is_face(cell + step) or heights.slope_on(cell + step) != null or _world.map.generator.is_water(cell + step):
			return false
	return true


# --- Laying it ------------------------------------------------------------------------------------

## Remembers the land before the river is dug; rivers.gd forgets it afterwards. False: call again.
func keep(area: Vector2i) -> bool:
	if _land.has(area) or sides(area).is_empty():
		return true
	if not _marks.rivers.prepare(area):
		return false
	_land[area] = _marks.rivers.land(area)
	return true


## One step further with the road of an area, once its river is there. True when it is done.
func step(area: Vector2i) -> bool:
	if not _land.has(area) or _land[area].is_empty():
		_land.erase(area)
		return true
	if not _work.has(area):
		_work[area] = {"net": AStar2D.new(), "row": 0, "ends": _ends(area), "solid": _solid(area), "ways": []}
		return false
	var work: Dictionary = _work[area]
	if work["row"] < SIZE:
		_look(area, work)
		return false
	if not work["ends"].is_empty():
		var pair: Array = work["ends"].pop_front()
		_connect(area, work, pair[0], pair[1])
		return false
	_put_sign(area, work["ways"])
	_work.erase(area)
	_land.erase(area)
	return true


## What is to be joined: [from, to] in cells of the world.
func _ends(area: Vector2i) -> Array:
	var out := []
	var meets: Array[Vector2i] = []
	for side in sides(area):
		var at := meeting(area, side)
		if at != NOWHERE:
			meets.append(at)
	var village: Dictionary = _marks.villages.all.get(area, {})
	if not village.is_empty():
		for at in meets:
			out.append([at, Villages._gate(village["box"], at)])
		return out
	for i in range(1, meets.size()):
		out.append([meets[0], meets[i]])
	var home: Dictionary = _marks.homes.all.get(area, {})
	if not home.is_empty() and not meets.is_empty():   # a path to who lives by the road
		out.append([Vector2i(home["door"].x, home["box"].end.y), meets[0]])
	elif meets.size() == 1:   # the village it was meant for had no room: it leads to what is there
		for site: Dictionary in _marks.sites:
			if Rect2i(area * SIZE, Vector2i.ONE * SIZE).has_point(site["cell"]) and site["type"] in ["ruin", "cave", "sinkhole", "hollow_tree", "crevasse"]:
				out.append([meets[0], site["cell"] + Vector2i(0, 2)])
				break
	return out


## Cells that a road goes round: pictures of places, homes and squares.
func _solid(area: Vector2i) -> Dictionary:
	var out := {}
	var land := Rect2i(area * SIZE, Vector2i.ONE * SIZE)
	for cell in _marks.taken_in(land):
		if _marks.under_picture.has(cell) or _marks.blocks(cell) or _marks._cleared.get(cell, -1) == _world.T.WATER:
			out[cell] = true
	for cell: Vector2i in _marks.villages.lanes:
		if land.has_point(cell):
			out.erase(cell)
	return out


func _number(at: Vector2i) -> int:
	return at.y * SIZE + at.x


## The next rows of the area as a net of cells that you can walk between.
func _look(area: Vector2i, work: Dictionary) -> void:
	var net: AStar2D = work["net"]
	var heights: PackedByteArray = _land[area][0]
	var flags: PackedByteArray = _land[area][1]
	var solid: Dictionary = work["solid"]
	var corner := area * SIZE
	var lanes := _marks.villages.lanes
	var hills: Heights = _world.map.generator.heights
	for y in range(work["row"], work["row"] + ROWS):
		for x in SIZE:
			var at := Vector2i(x, y)
			var i := y * SIZE + x
			if flags[i] == Rivers.FACE or flags[i] == Rivers.LAKE or solid.has(corner + at):
				continue
			# some patches are worth going round, so that it winds
			var wind := 1.0 + 1.3 * absf(sin((corner.x + x) * 0.21 + (corner.y + y) * 0.13)) * absf(cos((corner.y + y) * 0.19 - (corner.x + x) * 0.08))
			net.add_point(i, Vector2(at), 1.0 if lanes.has(corner + at) else 1.5 + wind)
			for back: Vector2i in [Vector2i.LEFT, Vector2i.UP]:
				var other := at + back
				if other.x < 0 or other.y < 0:
					continue
				if net.has_point(_number(other)):
					var j := _number(other)
					if (heights[i] == heights[j] and flags[i] == 0 and flags[j] == 0) \
							or ((flags[i] != 0 or flags[j] != 0) and hills.joined(corner + at, corner + other) and hills.joined(corner + other, corner + at)):
						net.connect_points(i, j)
				elif flags[i] == 0:
					_span(net, area, at, back, heights, flags)
			if x > 0 and y > 0 and flags[i] == 0:   # across a corner, where all four are joined
				for bend: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1)]:
					var far := at + bend
					if far.x >= SIZE or not net.has_point(_number(far)) or flags[_number(far)] != 0 or heights[_number(far)] != heights[i]:
						continue
					var beside := [_number(at + Vector2i(bend.x, 0)), _number(at + Vector2i(0, bend.y))]
					if beside.all(func(n: int) -> bool: return flags[n] == 0 and heights[n] == heights[i] and not solid.has(corner + Vector2i(n % SIZE, n / SIZE))):
						net.connect_points(i, _number(far))
	work["row"] += ROWS


## A bridge back over the water beside a cell, if there is land on the other side.
func _span(net: AStar2D, area: Vector2i, at: Vector2i, back: Vector2i, heights: PackedByteArray, flags: PackedByteArray) -> void:
	for far in range(1, LONG + 2):
		var there := at + back * far
		if there.x < 0 or there.y < 0:
			return
		if net.has_point(_number(there)):
			if far > 1 and flags[_number(there)] == 0 and heights[_number(there)] == heights[_number(at)]:
				var half := SIZE * SIZE + net.get_point_count()   # a point on the water makes it dearer than a short way round
				net.add_point(half, (Vector2(at) + Vector2(there)) / 2.0, WET)
				net.connect_points(_number(at), half)
				net.connect_points(half, _number(there))
			return
		if not _is_wet(area, there, flags):
			return


func _is_wet(area: Vector2i, at: Vector2i, flags: PackedByteArray) -> bool:
	return flags[_number(at)] == Rivers.LAKE or _marks._cleared.get(area * SIZE + at, -1) == _world.T.WATER


func _connect(area: Vector2i, work: Dictionary, from: Vector2i, to: Vector2i) -> void:
	var net: AStar2D = work["net"]
	var corner := area * SIZE
	var one := net.get_closest_point(Vector2(from - corner))
	var other := net.get_closest_point(Vector2(to - corner))
	if one < 0 or other < 0:
		return
	var way: Array[Vector2i] = []
	for i in net.get_id_path(one, other):
		if i < SIZE * SIZE:
			way.append(Vector2i(i % SIZE, i / SIZE))
	if way.is_empty():
		return
	var ground := TileDefs.id_of(Villages.ROAD)
	for i in way.size():
		net.set_point_weight_scale(_number(way[i]), 1.0)   # the next one joins it
		_pave(area, way[i], ground)
		if i > 0:
			var jump := way[i] - way[i - 1]
			var length := maxi(absi(jump.x), absi(jump.y))
			var on := Vector2i(signi(jump.x), signi(jump.y))
			for k in range(1, length):
				var cell := corner + way[i - 1] + on * k
				_marks._cleared[cell] = TileDefs.id_of("RIVER_BRIDGE" if on.x != 0 else "RIVER_BRIDGE_NS")
				cells[cell] = true
	work["ways"].append(way)


## Two tiles wide where there is room.
func _pave(area: Vector2i, at: Vector2i, ground: int) -> void:
	var heights: PackedByteArray = _land[area][0]
	var flags: PackedByteArray = _land[area][1]
	var corner := area * SIZE
	var level := heights[_number(at)]
	for step: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
		var there := at + step
		if there.x >= SIZE or there.y >= SIZE or heights[_number(there)] != level or flags[_number(there)] != 0:
			continue
		var cell := corner + there
		if _marks._cleared.get(cell, -1) == _world.T.WATER or TileDefs.get_def(_marks._cleared.get(cell, 0)).has("span") \
				or _marks.blocks(cell) or _marks.under_picture.has(cell):
			continue
		_marks._cleared[cell] = ground
		cells[cell] = true
	for x in range(-1, 3):   # no crown hangs over it
		for y in range(1, 4):
			var there := at + Vector2i(x, y)
			if there.x >= 0 and there.x < SIZE and there.y < SIZE:
				_marks.clear_plant(corner + there, true)


## One signpost beside the road of an area.
func _put_sign(area: Vector2i, ways: Array) -> void:
	if ways.is_empty():
		return
	var way: Array[Vector2i] = ways[0]
	var corner := area * SIZE
	var flags: PackedByteArray = _land[area][1]
	for i in way.size() / 2:
		for at: Vector2i in [way[way.size() / 2 + i] + Vector2i.LEFT, way[way.size() / 2 + i] + Vector2i.UP]:
			var cell := corner + at
			if at.x < 2 or at.y < 2 or cells.has(cell) or flags[_number(at)] != 0 or _marks.under_picture.has(cell) or _marks.villages.lanes.has(cell) \
					or _land[area][0][_number(at)] != _land[area][0][_number(way[way.size() / 2 + i])] or _marks._cleared.get(cell, -1) == _world.T.WATER:
				continue
			for x in range(-1, 2):
				for y in range(-1, 2):
					if at.x + x < SIZE and at.y + y < SIZE:
						_marks.clear_plant(cell + Vector2i(x, y))
			_marks.homes.belong({"area": Villages.key_of(area, SIGN), "person": "", "name": "everyone", "house": {}, "roof": "", "shape": 0,
				"places": {cell: [WorldData.NOTHING, WorldData.NOTHING, TileDefs.id_of("SIGNPOST")]}})
			return
