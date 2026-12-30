class_name Villages
extends RefCounted
## Villages (2.8, D-128): a square with a well, a fire and houses around it that suit the land.
## The map is divided into blocks of 5 x 5 areas, each with at most one village, in the area
## that the seed picks from those with enough dry, level land. Everything stays inside that area and
## comes from the seed (data/villages.json); the houses are ordinary homes (homes.gd), so their
## people live, trade and ask like any others. Roads between the villages: roads.gd.

const PATH := "res://data/villages.json"
const GEN := 15
const BLOCK := 5              # areas
const INNER := 1              # areas kept free along the border of a block
const SIZE := Landmarks.REGION * EndlessGenerator.CHUNK
const EDGE := 5               # tiles from the border of the area
const SAMPLES := 8            # each way in an area, to see how level it is
const WINDOW := 5             # of those, about as big as a village
const LEVEL := 24             # of the 25 in a window alike: good enough to be chosen
const HOPELESS := 17          # with fewer nobody builds there
const AIR := 3                # tiles behind the square that the well needs
const LEAST := 3              # homes: with fewer it is no village
const MOST := 6
const FAR := 27.0             # tiles from the square to a house
const GAP := 2                # tiles between two houses
const KEYS := 4096            # the homes of a village have the area as their key, this much further on for each
const SQUARE := 20            # the number of the square itself
const SEEN := 40              # says in GameState.homes that you have been there
const ROAD := "DIRT"         # the ground of lanes and roads
const IN_IT := 24.0           # tiles from the square

static var _data := {}

var all := {}                 # area -> {"area", "name", "biome", "box", "middle", "homes": keys}
var lanes := {}               # cells of the paths inside villages

var _world: Node2D
var _marks: Landmarks
var _spots := {}              # block -> area, or NOWHERE
var _dry := {}                # area -> how much of it is land, 0 to 1
var _work := {}               # area -> how far its village is, see plan()
var _done := {}               # areas that are decided
var _inside := ""             # the village you are in

const NOWHERE := Vector2i.MAX


func _init(world: Node2D, marks: Landmarks) -> void:
	_world = world
	_marks = marks


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


## The key of a home in a village, and the area that any key belongs to.
static func key_of(area: Vector2i, number: int) -> Vector2i:
	return area + Vector2i(KEYS * (number + 1), 0)


static func area_of(key: Vector2i) -> Vector2i:
	return Vector2i(posmod(key.x + KEYS / 2, KEYS) - KEYS / 2, key.y)


func on() -> bool:
	return GameState.world_gen >= GEN and Homes.enabled and _world.map != null and _world.map.generator.heights.hilly


# --- Where they are ------------------------------------------------------------------------------

static func block_of(area: Vector2i) -> Vector2i:
	return Vector2i(floori(area.x / float(BLOCK)), floori(area.y / float(BLOCK)))


## The area of a block that is to have a village, or NOWHERE. Quick: it only samples the land.
func spot(block: Vector2i) -> Vector2i:
	if _spots.has(block):
		return _spots[block]
	var choices := []
	for x in range(INNER, BLOCK - INNER):
		for y in range(INNER, BLOCK - INNER):
			var area := block * BLOCK + Vector2i(x, y)
			choices.append([_roll(area, 0), area])
	choices.sort()
	_spots[block] = NOWHERE
	var most := HOPELESS
	for choice: Array in choices:
		var room := _room_in(choice[1])
		if room > most:
			most = room
			_spots[block] = choice[1]
			if room >= LEVEL:
				break
	return _spots[block]


## How many samples of the best part of an area are dry and equally high.
func _room_in(area: Vector2i) -> int:
	if dry(area) < 0.4:
		return 0
	var map: EndlessGenerator = _world.map.generator
	var levels := PackedInt32Array()
	for y in SAMPLES:
		for x in SAMPLES:
			var cell := area * SIZE + Vector2i(x, y) * 8 + Vector2i(4, 4)
			levels.append(-1 if map.is_water(cell) else map.heights.roughly(cell))
	var best := 0
	for y in SAMPLES - WINDOW + 1:
		for x in SAMPLES - WINDOW + 1:
			var level := levels[(y + WINDOW / 2) * SAMPLES + x + WINDOW / 2]
			var same := 0
			for i in WINDOW * WINDOW:
				same += int(level >= 0 and levels[(y + i / WINDOW) * SAMPLES + x + i % WINDOW] == level)
			best = maxi(best, same)
	return best


func is_spot(area: Vector2i) -> bool:
	return on() and spot(block_of(area)) == area


## How much of an area is land, from a few samples; 0 for the test rooms of creative mode.
func dry(area: Vector2i) -> float:
	if not _dry.has(area):
		var land := 0
		if not Showrooms.LAND.intersects(Rect2i(area * SIZE, Vector2i.ONE * SIZE)):
			for x in 5:
				for y in 5:
					land += int(not _world.map.generator.is_water(area * SIZE + Vector2i(6 + x * 13, 6 + y * 13)))
		_dry[area] = land / 25.0
	return _dry[area]


func _roll(area: Vector2i, salt: int) -> int:
	return WorldGenerator.cell_rand(_world.world_seed, area, 1200 + salt)


## The villages nearest to a cell, at most `count`, as entries of `all`. It has to decide their
## areas to be sure of them, so don't ask every frame.
func near(cell: Vector2i, count: int = 2, rings: int = 1) -> Array:
	var found := []
	if not on():
		return found
	var area := Vector2i((Vector2(cell) / SIZE).floor())
	var spots := []
	for x in range(-rings, rings + 1):
		for y in range(-rings, rings + 1):
			var at := spot(block_of(area) + Vector2i(x, y))
			if at != NOWHERE:
				spots.append([((Vector2(at) + Vector2(0.5, 0.5)) * SIZE).distance_to(cell), at])
	spots.sort()
	for one: Array in spots:
		if found.size() >= count:
			break
		_marks.plan_home(one[1])
		if all.has(one[1]):
			found.append(all[one[1]])
	return found


# --- Planning one ----------------------------------------------------------------------------------

## Builds the village of an area, if this one is to have it and there is room, a step at a time
## so that the game doesn't stutter. Returns false while there is more to do: call it again.
func plan(area: Vector2i) -> bool:
	if not is_spot(area) or all.has(area) or _done.has(area):
		return true
	if not _work.has(area):
		if not _marks.rivers.prepare(area):
			return false
		var land: Array = _marks.rivers.land(area)
		if land.is_empty():
			_done[area] = true
			return true
		_work[area] = {"land": land, "free": _free(area, land), "level": 0, "most": 0, "box": Rect2i(), "homes": [], "next": 0}
		return false
	if _step(area, _work[area]):
		_work.erase(area)
		_done[area] = true
		return true
	return false


func _step(area: Vector2i, work: Dictionary) -> bool:
	var land: Array = work["land"]
	var free: PackedByteArray = work["free"]
	var corner := area * SIZE
	var rows: Array = data()["square"]
	var size := Vector2i(String(rows[0]).length(), rows.size())
	if work["level"] <= Heights.TOP:   # a place for the square, level by level
		_look_for_square(area, work, size)
		work["level"] += 1
		return false
	var box: Rect2i = work["box"]
	if box.size == Vector2i.ZERO:
		return true
	var level: int = land[0][(box.position.y - corner.y) * SIZE + box.position.x - corner.x]
	var middle := box.position + size / 2
	if not work.has("biome"):
		work["biome"] = _marks.homes._biome(middle)
		for i in free.size():
			if land[0][i] != level:
				free[i] = 0
		_take(free, Rect2i(box.position - corner - Vector2i(0, AIR), size + Vector2i(0, AIR)).grow(GAP))
		work["free"] = free
		return not data()["lands"].has(work["biome"])
	var rule: Dictionary = data()["lands"][work["biome"]]
	var homes: Array = work["homes"]
	if work["next"] < rule["people"].size() and homes.size() < MOST:   # then house by house
		var id: String = rule["people"][work["next"]]
		work["next"] += 1
		var room := _best_room(area, free, Homes.size_of(Homes.person(id)["home"]), middle - corner)
		if room.size == Vector2i.ZERO:
			return false
		room.position += corner
		var made: Dictionary = _marks.homes._make(key_of(area, homes.size()), id, work["biome"], room, rule)
		if id != "fisher" or not made["w"].is_empty():
			homes.append(made)
			_take(free, Rect2i(room.position - corner, room.size).grow(GAP))
			work["free"] = free
		return false
	if homes.size() < LEAST:
		return true
	if not work.has("square"):
		work["square"] = _lay_square(area, box, work["biome"], rule)
		work["homes"] = _join(area, land, level, work["square"], homes)
		return false
	_settle(area, work["biome"], work["square"], homes)
	return true


## 1 for every cell of the area that is dry, not on a slope and needed by nothing else.
func _free(area: Vector2i, land: Array) -> PackedByteArray:
	var free := PackedByteArray()
	free.resize(SIZE * SIZE)
	for y in range(EDGE, SIZE - EDGE):
		for x in range(EDGE, SIZE - EDGE):
			free[y * SIZE + x] = int(land[1][y * SIZE + x] == 0)
	for cell in _marks.taken_in(Rect2i(area * SIZE, Vector2i.ONE * SIZE)):
		var at := cell - area * SIZE
		free[at.y * SIZE + at.x] = 0
	_take(free, Rect2i(_world.map.spawn - area * SIZE, Vector2i.ONE).grow(int(Landmarks.SPAWN_CLEAR) - 4))
	return free


static func _take(free: PackedByteArray, box: Rect2i) -> void:
	box = box.intersection(Rect2i(0, 0, SIZE, SIZE))
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			free[y * SIZE + x] = 0


## Sums from the corner, so that counting the free cells of any box takes four steps.
static func _sums(free: PackedByteArray) -> PackedInt32Array:
	var out := PackedInt32Array()
	var wide := SIZE + 1
	out.resize(wide * wide)
	for y in SIZE:
		var row := 0
		for x in SIZE:
			row += free[y * SIZE + x]
			out[(y + 1) * wide + x + 1] = out[y * wide + x + 1] + row
	return out


static func _count(sums: PackedInt32Array, box: Rect2i) -> int:
	box = box.intersection(Rect2i(0, 0, SIZE, SIZE))
	var wide := SIZE + 1
	return sums[box.end.y * wide + box.end.x] - sums[box.position.y * wide + box.end.x] \
		- sums[box.end.y * wide + box.position.x] + sums[box.position.y * wide + box.position.x]


## The place with the most room around it on its own level.
func _look_for_square(area: Vector2i, work: Dictionary, size: Vector2i) -> void:
	var level: int = work["level"]
	var heights: PackedByteArray = work["land"][0]
	if not heights.has(level):
		return
	var on_it: PackedByteArray = work["free"].duplicate()
	for i in on_it.size():
		if heights[i] != level:
			on_it[i] = 0
	var sums := _sums(on_it)
	for y in range(EDGE + 6, SIZE - EDGE - 6 - size.y, 2):
		for x in range(EDGE + 6, SIZE - EDGE - 6 - size.x, 2):
			if _count(sums, Rect2i(x, y - AIR, size.x, size.y + AIR)) < size.x * (size.y + AIR):
				continue
			var room := _count(sums, Rect2i(Vector2i(x, y), size).grow(16)) + _roll(area * SIZE + Vector2i(x, y), 1) % 60
			if room > work["most"]:
				work["most"] = room
				work["box"] = Rect2i(area * SIZE + Vector2i(x, y), size)


## The nearest place for a house, in cells of the area.
func _best_room(area: Vector2i, free: PackedByteArray, size: Vector2i, middle: Vector2i) -> Rect2i:
	var sums := _sums(free)
	var best := Rect2i()
	var least := FAR
	for y in range(EDGE, SIZE - EDGE - size.y):
		for x in range(EDGE, SIZE - EDGE - size.x):
			var box := Rect2i(Vector2i(x, y), size)
			var far := (Vector2(box.position) + Vector2(size) / 2.0 - Vector2(middle)).length() + _roll(area * SIZE + box.position, 2) % 5
			if far < least and _count(sums, box) == size.x * size.y:
				least = far
				best = box
	return best


## The square as homes.gd knows a house: something with places that belongs to someone.
func _lay_square(area: Vector2i, box: Rect2i, biome: String, rule: Dictionary) -> Dictionary:
	var wood: String = Homes.WOOD.get(biome, "")
	var out := {"area": key_of(area, SQUARE), "person": "", "name": _name_for(area, rule), "biome": biome, "box": box,
		"places": {}, "house": {}, "m": [], "well": NOWHERE, "door": box.position + box.size / 2, "roof": "", "shape": 0}
	var extras := 0
	for y in box.size.y:
		for x in box.size.x:
			var letter := String(data()["square"][y])[x]
			var cell := box.position + Vector2i(x, y)
			if letter == " ":
				continue
			var place: Array = [WorldData.NOTHING, TileDefs.id_of(rule["cover"]), WorldData.NOTHING]
			var piece := ""
			match letter:
				"m": out["m"].append(cell)
				"O": out["well"] = cell
				"x":
					piece = rule["extra"][extras % rule["extra"].size()]
					extras += 1
				",": pass
				_: piece = Homes.KEY[letter]
			if piece != "":
				place[WorldData.OBJECT] = TileDefs.id_of(wood + piece if TileDefs.has_name(wood + piece) else piece)
			out["places"][cell] = place
	return out


## No two villages near each other share a name.
func _name_for(area: Vector2i, rule: Dictionary) -> String:
	var block := block_of(area)
	return rule["names"][posmod(_roll(Vector2i.ZERO, 3) + block.x + block.y * 3, rule["names"].size())]


## A lane from every door to the square. Homes that can't have one are left out.
func _join(area: Vector2i, land: Array, level: int, square: Dictionary, homes: Array) -> Array:
	var corner := area * SIZE
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, SIZE, SIZE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	for y in SIZE:
		for x in SIZE:
			if land[0][y * SIZE + x] != level or land[1][y * SIZE + x] != 0:
				grid.set_point_solid(Vector2i(x, y))
			else:
				grid.set_point_weight_scale(Vector2i(x, y), 3.0)
	for cell in _marks.taken_in(Rect2i(corner, Vector2i.ONE * SIZE)):
		grid.set_point_solid(cell - corner)
	for made: Dictionary in homes:
		for x in range(made["box"].position.x - 1, made["box"].end.x + 1):   # nobody's garden is a street
			for y in range(made["box"].position.y - 1, made["box"].end.y + 1):
				grid.set_point_weight_scale(Vector2i(x, y) - corner, 14.0)
		for cell: Vector2i in made["places"]:
			if not TileDefs.is_walkable(WorldData.top(made["places"][cell])) or made["house"].has(cell):
				grid.set_point_solid(cell - corner)
	var fits := []
	square["lanes"] = {}
	for made: Dictionary in homes:
		var from: Vector2i = made["door"] + Vector2i.DOWN - corner
		var way := grid.get_id_path(from, _gate(square["box"], from + corner) - corner)
		if way.is_empty():
			continue
		for at in way:
			grid.set_point_weight_scale(at, 1.0)   # lanes run together
			square["lanes"][at + corner] = true
		made["area"] = key_of(area, fits.size())
		fits.append(made)
	for made: Dictionary in fits:
		for cell: Vector2i in made["places"]:
			square["lanes"].erase(cell)
	return fits


## Where a way from a cell enters the square: the middle of the nearest side.
static func _gate(box: Rect2i, from: Vector2i) -> Vector2i:
	var middle := box.position + box.size / 2
	var best := middle
	for gate: Vector2i in gates(box):
		if best == middle or (gate - from).length_squared() < (best - from).length_squared():
			best = gate
	return best


static func gates(box: Rect2i) -> Array[Vector2i]:
	var middle := box.position + box.size / 2
	return [Vector2i(middle.x, box.position.y - 1), Vector2i(middle.x, box.end.y), Vector2i(box.position.x - 1, middle.y), Vector2i(box.end.x, middle.y)]


func _settle(area: Vector2i, biome: String, square: Dictionary, made_homes: Array) -> void:
	var homes := _marks.homes
	var box: Rect2i = square["box"]
	var road := TileDefs.id_of(ROAD)
	var well: Vector2i = square["well"]
	homes._clear(box)
	var around := box.grow(1)
	for x in range(around.position.x, around.end.x):   # a road may come right up to it
		for y in range(around.position.y, around.end.y):
			if not box.has_point(Vector2i(x, y)):
				_marks.under_picture.erase(Vector2i(x, y))
	if _world.map.generator.heights.is_level(Rect2i(well - Vector2i(3, 6), Vector2i(7, 8))):
		_marks._add_endless(well, "well", biome)
	var keys: Array[Vector2i] = []
	var i := 0
	for made: Dictionary in made_homes:
		made["m"] = [square["m"][i % square["m"].size()]]   # they all meet at noon, each at a spot of their own
		made["square"] = box
		made["village"] = square["name"]
		homes.settle(made)
		keys.append(made["area"])
		i += 1
	homes.belong(square)
	for cell: Vector2i in square["lanes"]:
		_marks._cleared[cell] = road
		lanes[cell] = true
		_marks._clear_trees(Rect2i(cell - Vector2i(1, 0), Vector2i(3, 3)))
	all[area] = {"area": area, "name": square["name"], "biome": biome, "box": box, "middle": square["door"], "homes": keys}
	_marks.sites.append({"type": "village", "cell": Vector2i(box.position.x + box.size.x / 2, box.end.y - 1), "biome": biome})


# --- Being there -------------------------------------------------------------------------------------

## Says the name of a village when you come in. The first time it goes on your map.
func look_around(here: Vector2i) -> void:
	var found := ""
	for one: Dictionary in all.values():
		if Vector2(one["middle"] - here).length() < IN_IT * (1.3 if _inside == one["name"] else 1.0):
			found = one["name"]
			var seen := key_of(one["area"], SEEN)
			if not GameState.homes.has(seen):
				GameState.homes[seen] = true
				Waypoints.add(one["middle"], found, "village", 5)
	if found != _inside:
		_inside = found
		if found != "":
			_world.hud.toast(found, 3.0)


const WAYS: Array[String] = ["east", "southeast", "south", "southwest", "west", "northwest", "north", "northeast"]

## What a signpost at a cell says.
func directions(cell: Vector2i) -> String:
	var lines := PackedStringArray()
	for one: Dictionary in near(cell):
		var away := Vector2(one["middle"] - cell)
		if away.length() < IN_IT:
			lines.append("%s: right here" % one["name"])
		else:
			lines.append("%s: %d steps %s" % [one["name"], roundi(away.length() / 10.0) * 10, WAYS[posmod(roundi(away.angle() / (PI / 4.0)), 8)]])
	return "\n".join(lines) if not lines.is_empty() else "No village near here"
