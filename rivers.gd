class_name Rivers
extends RefCounted
## Rivers and waterfalls (2.5, D-100). A river starts at a spring on a hill, winds along the
## top, falls over the cliff towards you, once for every level, and ends in a lake or the sea,
## in a cave in a hillside, or in a pond of its own. It is ordinary water, so you can drink,
## fish, sail and build bridges there; only the falls are pictures of their own.
## Like the ways down (landmarks.gd) a river comes from the seed and stays inside one area, so
## it never depends on what was explored first.

const GEN := 11               # worlds from here on have rivers
const PERCENT := 75           # of the areas that have a cliff with room for one
const SIZE := Landmarks.REGION * EndlessGenerator.CHUNK
const EDGE := 3               # tiles kept free along the border of an area
const ROWS_A_FRAME := 8       # of the look at the land: more would make the game stutter
const SPAWN_CLEAR := 12.0
const TRIES := 8
const CAVE_PERCENT := 45      # chance to look for a hillside to run into before a lake
const CAVE_ROOMS: Array[Vector2i] = [Vector2i(1, 7), Vector2i(0, 6)]   # the first that fits, see Landmarks.ROOMS
const PICTURE := Vector2i(48, 72)
const OVER_LIP := 14          # px of the picture above the edge
const BAD := 1
const FACE := 2
const LAKE := 4
const NOWHERE := Vector2i(-1, -1)
enum {STUCK, GOES_ON, ENDS}

const CODE := """shader_type canvas_item;
uniform float speed = 9.0;   // pictures a second
void vertex() {
	UV.x += floor(mod(TIME * speed, 4.0)) * 0.25;
}
"""

var falls: Array[Vector2i] = []   # the left cell at the foot of each
var running := {}       # cells of river water -> true

var _world: Node2D
var _marks: Landmarks
var _looked := {}       # area -> [heights, flags, rows done]
var _work := {}         # area -> how far the search for its river is, see step()
var _pictures := {}     # foot of a fall -> Sprite2D
var _holder := Node2D.new()
static var _moving := _make_moving(9.0)
static var still := _make_moving(1.0 / TileArt.WATER_FRAME_SECONDS)   # as fast as other water


func _init(world: Node2D, marks: Landmarks) -> void:
	_world = world
	_marks = marks
	_holder.z_index = -1


static func _make_moving(speed: float) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = Shader.new()
	out.shader.code = CODE
	out.set_shader_parameter("speed", speed)
	return out


# --- Looking at the land ------------------------------------------------------------------

## Reads a few more rows of an area. True when all of it is known.
func prepare(region: Vector2i) -> bool:
	if GameState.world_gen < GEN or not _world.map.generator.heights.hilly:
		return true
	if not _looked.has(region):
		var empty := PackedByteArray()
		empty.resize(SIZE * SIZE)
		_looked[region] = [empty, empty.duplicate(), 0]
	var land: Array = _looked[region]
	var heights: Heights = _world.map.generator.heights
	var corner := region * SIZE
	var from: int = land[2]
	if from >= SIZE:
		return true
	for y in range(from, from + ROWS_A_FRAME):
		for x in SIZE:
			var cell := corner + Vector2i(x, y)
			var height := heights.at(cell)
			var flag := 0
			if heights.slope_on(cell) != null:
				flag = BAD
			elif height > 0 and heights.is_face(cell):
				flag = FACE
			elif height == 0 and _world.map.generator.is_water(cell):
				flag = LAKE
			land[0][y * SIZE + x] = height
			land[1][y * SIZE + x] = flag
	land[2] = from + ROWS_A_FRAME
	return land[2] >= SIZE


## What prepare() found: [heights, flags, rows], or [] if there is nothing to know.
func land(region: Vector2i) -> Array:
	return _looked.get(region, [])


# --- Planning -----------------------------------------------------------------------------

## Goes one step further with the river of an area, about 10 ms at most. True when it is decided.
func step(region: Vector2i) -> bool:
	if GameState.world_gen < GEN or not _world.map.generator.heights.hilly \
			or WorldGenerator.cell_rand(_world.world_seed, region, 28) % 100 >= PERCENT:
		_looked.erase(region)
		return true
	if not prepare(region):
		return false
	if not _work.has(region):
		_work[region] = {"lips": _lips(region), "try": 0, "wet": {}, "feet": [] as Array[Vector2i], "lip": NOWHERE}
		return false
	var work: Dictionary = _work[region]
	if work["lip"] != NOWHERE:
		match _run_down(region, work):
			GOES_ON:
				return false
			ENDS:
				return _finish(region)
		work["lip"] = NOWHERE   # this one leads nowhere: the next
		work["wet"] = {}
		work["feet"] = [] as Array[Vector2i]
		return false
	var lips: Array = work["lips"]
	var i: int = work["try"]
	work["try"] = i + 1
	if i < mini(TRIES, lips.size()):
		# the best few of the highest level, then on through the list
		var lip: Vector2i = lips[i * maxi(1, lips.size() / TRIES)][2]
		if not _is_taken(region, Rect2i(lip - Vector2i(2, 5), Vector2i(6, 9))) and _spring(region, lip, work["wet"]):
			work["lip"] = lip
		return false
	_into_cave_from_lake(region, work["wet"])
	return _finish(region)


func _finish(region: Vector2i) -> bool:
	_fill(region, _work[region]["wet"], _work[region]["feet"])
	_work.erase(region)
	_looked.erase(region)
	return true


## Where water could fall: the left one of two cells at the foot of a straight southern cliff,
## the highest first, otherwise as the seed has it.
func _lips(region: Vector2i) -> Array:
	var heights: PackedByteArray = _looked[region][0]
	var flags: PackedByteArray = _looked[region][1]
	var out := []
	for y in range(EDGE + 8, SIZE - EDGE - 5):
		for x in range(EDGE + 2, SIZE - EDGE - 4):
			var i := y * SIZE + x
			if flags[i - SIZE] != FACE or heights[i - SIZE] != heights[i] + 1:
				continue
			var level := heights[i]
			var fits := true
			for dx in range(-1, 3):      # straight, with a tile of rock on both sides
				for dy in range(-6, 4):
					var at := i + dy * SIZE + dx
					var want := level + 1 if dy < 0 else level
					if heights[at] != want or flags[at] != (FACE if dy in [-1, -2] else 0):
						fits = false
						break
				if not fits:
					break
			if fits:
				out.append([-level, WorldGenerator.cell_rand(_world.world_seed, region * SIZE + Vector2i(x, y), 29), Vector2i(x, y)])
	out.sort()
	return out


## From the foot of a fall on: over the next edge, or to where the river ends.
func _run_down(region: Vector2i, work: Dictionary) -> int:
	var lip: Vector2i = work["lip"]
	var wet: Dictionary = work["wet"]
	var level := int(_looked[region][0][lip.y * SIZE + lip.x])
	work["feet"].append(lip)
	var grid := _grid(region, level, wet)
	for y in range(-4, 1):
		_wet(wet, Rect2i(lip + Vector2i(0, y), Vector2i(2, 1)))
	_wet(wet, Rect2i(lip + Vector2i(-1, 1), Vector2i(4, 2)))    # the pool it falls into
	var from := lip + Vector2i(0, 2)
	var tried := 0
	for entry: Array in work["lips"]:
		var next: Vector2i = entry[2]
		if -entry[0] != level - 1 or tried >= 4:
			continue
		tried += 1
		if _is_taken(region, Rect2i(next - Vector2i(2, 5), Vector2i(6, 9))):
			continue
		var way := grid.get_id_path(from, next + Vector2i.UP * 5)
		if way.size() > 4:
			_wet_path(wet, way)
			work["lip"] = next
			return GOES_ON
	var cave_first := WorldGenerator.cell_rand(_world.world_seed, region, 30) % 100 < CAVE_PERCENT
	if (cave_first and _into_cave(region, level, grid, from, wet)) or (level == 0 and _into_lake(region, grid, from, wet)) \
			or (not cave_first and _into_cave(region, level, grid, from, wet)) \
			or _into_pond(region, grid, from, wet, 8) or _into_pond(region, grid, from, wet, 2, 7):
		return ENDS
	return STUCK


## Finds room for a spring above a fall and joins them.
func _spring(region: Vector2i, lip: Vector2i, wet: Dictionary) -> bool:
	var grid := _grid(region, int(_looked[region][0][lip.y * SIZE + lip.x]) + 1, wet)
	return _into_pond(region, grid, lip + Vector2i.UP * 5, wet, 7) or _into_pond(region, grid, lip + Vector2i.UP * 5, wet, 2, 7)


## A round pond, `far` tiles away or more, but no more than `most` in each direction.
func _into_pond(region: Vector2i, grid: AStarGrid2D, from: Vector2i, wet: Dictionary, far: int, most: int = 20) -> bool:
	if grid.is_point_solid(from):
		return false
	for i in 24:
		var roll := WorldGenerator.cell_rand(_world.world_seed, region * SIZE + from, 60 + i)
		var middle := from + Vector2i(roll % (2 * most + 1) - most, (roll >> 8) % (2 * most + 1) - most)
		if Vector2(middle - from).length() < far or not _has_pond_room(grid, middle):
			continue
		var way := grid.get_id_path(from, middle)
		if way.is_empty() or way.size() > 60:
			continue
		_wet_path(wet, way)
		for x in range(-2, 4):
			for y in range(-1, 3):
				if not (x in [-2, 3] and y in [-1, 2]):
					wet[middle + Vector2i(x, y)] = true
		return true
	return false


func _has_pond_room(grid: AStarGrid2D, middle: Vector2i) -> bool:
	for x in range(-2, 3):
		for y in range(-1, 2):
			if not grid.is_in_boundsv(middle + Vector2i(x, y)) or grid.is_point_solid(middle + Vector2i(x, y)):
				return false
	return true


func _into_lake(region: Vector2i, grid: AStarGrid2D, from: Vector2i, wet: Dictionary) -> bool:
	var flags: PackedByteArray = _looked[region][1]
	var best := Vector2i(-1, -1)
	for y in range(EDGE, SIZE - EDGE - 1):
		for x in range(EDGE, SIZE - EDGE - 1):
			var at := Vector2i(x, y)
			if flags[y * SIZE + x] == LAKE and not grid.is_point_solid(at) and _is_wide(flags, y * SIZE + x) \
					and (best.x < 0 or (at - from).length_squared() < (best - from).length_squared()):
				best = at
	if best.x < 0:
		return false
	var way := grid.get_id_path(from, best)
	_wet_path(wet, way)
	return not way.is_empty()


## A lake, not a puddle: a river that ends in one looks cut off.
static func _is_wide(flags: PackedByteArray, i: int) -> bool:
	return flags[i - 2] == LAKE and flags[i + 2] == LAKE and flags[i - 2 * SIZE] == LAKE and flags[i + 2 * SIZE] == LAKE


## Into the side of a hill, where the water goes on between two banks that you can walk on.
func _into_cave(region: Vector2i, level: int, grid: AStarGrid2D, from: Vector2i, wet: Dictionary) -> bool:
	for at in _mouths(region, level, grid):
		if _touches(wet, Rect2i(at - Vector2i(4, 9), Vector2i(10, 9))):
			continue
		var way := grid.get_id_path(from, at + Vector2i(0, 2))
		if way.size() < 6 or way.size() > 90 or _banks(at).any(func(bank: Rect2i) -> bool: return _crosses(way, bank)):
			continue
		_wet_path(wet, way)
		_run_in(region, at, wet)
		return true
	return false


## A river without a fall: out of a lake, or a spring, into a cave.
func _into_cave_from_lake(region: Vector2i, wet: Dictionary) -> void:
	var grid := _grid(region, 0, {})
	for at in _mouths(region, 0, grid):
		var from := at + Vector2i(0, 2)
		var way := {}
		if (_into_lake(region, grid, from, way) and way.size() < 90) or _into_pond(region, grid, from, way, 8):
			if not _banks(at).any(func(bank: Rect2i) -> bool: return _touches(way, bank)):
				wet.merge(way)
				_run_in(region, at, wet)
				return


## The ground on both sides of the water in front of a mouth: you can walk in left and right.
static func _banks(at: Vector2i) -> Array[Rect2i]:
	return [Rect2i(at - Vector2i(2, 0), Vector2i(2, 2)), Rect2i(at + Vector2i(2, 0), Vector2i(2, 2))]


func _run_in(region: Vector2i, at: Vector2i, wet: Dictionary) -> void:
	_wet(wet, Rect2i(at, Vector2i(2, 2)))
	_marks.open_hillside(region * SIZE + at + Vector2i.LEFT, _room_at(region, at), true)


## The first few places on this level where a cave could take in a river: the ground in front
## of the left bank's neighbour, where the water starts.
func _mouths(region: Vector2i, level: int, grid: AStarGrid2D) -> Array[Vector2i]:
	var heights: PackedByteArray = _looked[region][0]
	var flags: PackedByteArray = _looked[region][1]
	var turn := WorldGenerator.cell_rand(_world.world_seed, region, 31)
	var out: Array[Vector2i] = []
	for i in 48:
		var x := 8 + (turn + i * 7) % 48
		for y in range(12, SIZE - EDGE - 5):
			var at := y * SIZE + x
			if heights[at] == level and flags[at - SIZE] == FACE and heights[at - SIZE] > level \
					and not grid.is_point_solid(Vector2i(x, y + 2)) \
					and _room_at(region, Vector2i(x, y)) != NOWHERE:
				out.append(Vector2i(x, y))
				if out.size() >= 4:
					return out
	return out


## The biggest cave that fits behind a cliff, or NOWHERE.
func _room_at(region: Vector2i, at: Vector2i) -> Vector2i:
	for room in CAVE_ROOMS:
		if _marks.has_hillside_room(region * SIZE + at + Vector2i.LEFT, room, Landmarks.RIVER_MOUTH):
			return room
	return NOWHERE


# --- Small steps --------------------------------------------------------------------------

## The cells of an area where the upper left corner of a river two tiles wide can be, on one
## level, a tile away from every edge.
func _grid(region: Vector2i, level: int, wet: Dictionary) -> AStarGrid2D:
	var heights: PackedByteArray = _looked[region][0]
	var flags: PackedByteArray = _looked[region][1]
	var shut := PackedByteArray()
	shut.resize(SIZE * SIZE)
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			if x < EDGE or y < EDGE or x >= SIZE - EDGE - 1 or y >= SIZE - EDGE - 1:
				shut[i] = 1
			if heights[i] == level and (flags[i] == 0 or flags[i] == LAKE):
				continue
			# this one is no ground for it: nothing that touches it either
			for ny in range(maxi(0, y - 2), mini(SIZE, y + 2)):
				for nx in range(maxi(0, x - 2), mini(SIZE, x + 2)):
					shut[ny * SIZE + nx] = 1
	var out := AStarGrid2D.new()
	out.region = Rect2i(0, 0, SIZE, SIZE)
	out.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	out.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	out.update()
	var corner := region * SIZE
	var spawn: Vector2i = _world.map.spawn
	for y in SIZE:
		for x in SIZE:
			var at := Vector2i(x, y)
			if shut[y * SIZE + x] == 1:
				out.set_point_solid(at)
			else:   # patches it likes less make it wind
				out.set_point_weight_scale(at, 1.0 + 5.0 * absf(sin((corner.x + x) * 0.33 + (corner.y + y) * 0.12)) * absf(cos((corner.y + y) * 0.29 - (corner.x + x) * 0.09)))
	for cell: Vector2i in _marks.taken_in(Rect2i(corner, Vector2i.ONE * SIZE)):
		for x in range(-2, 2):
			for y in range(-2, 2):
				_shut(out, cell - corner + Vector2i(x, y))
	if Rect2i(corner, Vector2i.ONE * SIZE).grow(int(SPAWN_CLEAR)).has_point(spawn):
		for y in SIZE:
			for x in SIZE:
				if Vector2(corner + Vector2i(x, y) - spawn).length() < SPAWN_CLEAR:
					out.set_point_solid(Vector2i(x, y))
	for cell: Vector2i in wet:   # not back into itself
		for x in range(-2, 2):
			for y in range(-2, 2):
				_shut(out, cell + Vector2i(x, y))
	return out


static func _shut(grid: AStarGrid2D, at: Vector2i) -> void:
	if grid.is_in_boundsv(at):
		grid.set_point_solid(at)


func _is_taken(region: Vector2i, area: Rect2i) -> bool:
	area.position += region * SIZE
	return not _marks.taken_in(area).is_empty() or area.grow(int(SPAWN_CLEAR)).has_point(_world.map.spawn)


static func _touches(wet: Dictionary, area: Rect2i) -> bool:
	return wet.keys().any(func(cell: Vector2i) -> bool: return area.has_point(cell))


static func _crosses(way: Array[Vector2i], area: Rect2i) -> bool:
	return way.any(func(at: Vector2i) -> bool: return area.intersects(Rect2i(at, Vector2i(2, 2))))


static func _wet(wet: Dictionary, area: Rect2i) -> void:
	for x in area.size.x:
		for y in area.size.y:
			wet[area.position + Vector2i(x, y)] = true


static func _wet_path(wet: Dictionary, way: Array[Vector2i]) -> void:
	for at in way:
		_wet(wet, Rect2i(at, Vector2i(2, 2)))


func _fill(region: Vector2i, wet: Dictionary, feet: Array[Vector2i]) -> void:
	var corner := region * SIZE
	for cell: Vector2i in wet:
		_marks.put_water(corner + cell)
		running[corner + cell] = true
	for cell: Vector2i in wet:   # you can walk along it, and nothing stands half in the water
		for way in Heights.DOWNS:
			if not wet.has(cell + way):
				_marks.clear_plant(corner + cell + way)
	for foot in feet:
		falls.append(corner + foot)
		for x in range(-2, 4):       # nothing hides a fall
			for y in range(-3, 6):
				_marks.clear_plant(corner + foot + Vector2i(x, y), true)
		_marks.sites.append({"type": "waterfall", "cell": corner + foot + Vector2i(1, 2), "biome": ""})
		_draw(corner + foot)


# --- Drawing ------------------------------------------------------------------------------

## Call once the ground is there: the falls go over its cliffs.
func start() -> void:
	_world.add_child(_holder)


func show_level(level: int) -> void:
	_holder.visible = level == 0


func _draw(foot: Vector2i) -> void:
	var fall := Sprite2D.new()
	fall.texture = load("res://assets/art/waterfall.png")
	fall.region_enabled = true
	fall.region_rect = Rect2(Vector2.ZERO, PICTURE)
	fall.centered = false
	fall.material = _moving
	fall.position = Vector2(foot * TileArt.TILE) - Vector2(8, 32 + OVER_LIP)
	_holder.add_child(fall)
	_pictures[foot] = fall


## Someone filled in some water, or dug it out again: a fall needs water above it.
func changed(cell: Vector2i) -> void:
	for foot: Vector2i in _pictures:
		if Rect2i(foot - Vector2i(0, 3), Vector2i(2, 4)).has_point(cell):
			_pictures[foot].visible = is_falling(foot)


## The land of a chunk is there, with what you changed on it.
func loaded(chunk: Vector2i) -> void:
	for foot: Vector2i in _pictures:
		for x in 2:
			if WorldMap.chunk_of(foot + Vector2i(x, -3)) == chunk:
				_pictures[foot].visible = is_falling(foot)


func is_falling(foot: Vector2i) -> bool:
	return _world.get_tile(foot + Vector2i.UP * 3) == _world.T.WATER or _world.get_tile(foot + Vector2i(1, -3)) == _world.T.WATER
