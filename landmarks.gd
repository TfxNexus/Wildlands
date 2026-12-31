class_name Landmarks
extends RefCounted
## Ruins, shipwrecks, cave entrances and loot chests. Their places come from the seed, so
## only the day each was emptied is saved (GameState.opened_chests). What they give: old_places.gd.
## The big ones are cut into parts (data/places.json): the picture lies flat on the ground
## and every part that stands up is drawn again on its own foot line, with its own solid
## boxes, so you can walk between and behind the stones (A-09).

const RUIN_SHEET := "res://assets/art/pack/landmarks.png"  # 112 px cells
const WRECK_SHEET := "res://assets/art/wreck.png"   # one picture of 112 px
const WAYS_SHEET := "res://assets/art/ways.png"          # 112 px cells
const WAYS_SIZE := 112
const PARTS_PATH := "res://data/places.json"
const CHEST_SHEET := "res://assets/art/pack/stations.png"  # 48 px: closed in column 2, open in 3
const CHEST_SIZE := 48
const RUIN_COLUMNS := ["grassland", "forest", "desert", "snow", "swamp", "mountains"]
const SPACING := 20.0       # tiles between landmarks
const SPAWN_CLEAR := 14.0   # tiles kept free around the start
const REGION := 4            # endless map: chunks per side of an area that may hold a site
const SITE_PERCENT := 60
const SITE_TRIES := 40
## Cells each one blocks: width, then rows going up from its foot.
const FOOTPRINT := {"ruin": Vector2i(5, 3), "cave": Vector2i(5, 2), "wreck": Vector2i(5, 2), "chest": Vector2i(1, 1),
	"sinkhole": Vector2i(5, 3), "hollow_tree": Vector2i(3, 1), "crevasse": Vector2i(5, 2), "well": Vector2i(3, 1)}
## The ways down into the caves (D-099): column in ways.png, and what is said when you use one.
## "cave" is the mine head; it stands where older worlds had a boulder with a hole.
const WAYS := {
	"cave": [0, "Down the mine shaft"],
	"sinkhole": [1, "Down the rope into the sinkhole"],
	"hollow_tree": [3, "Down between the roots"],
	"crevasse": [4, "Down into the ice"],
	"well": [5, "Down the dry well"],
}
const OPEN_TO_SKY: Array[String] = ["sinkhole", "crevasse", "well"]   # daylight falls in
const WAY_IN := {"grassland": "sinkhole", "desert": "sinkhole", "forest": "hollow_tree", "swamp": "hollow_tree",
	"snow": "crevasse", "mountains": "cave"}
const CALLED := {"cave": "mine head", "hollow_tree": "hollow tree", "hillside": "hillside cave"}
const WAYS_GEN := 10         # worlds from here on have more of them, joined to the caves
const WAY_PERCENT := 70
const WELL_PERCENT := 35     # of ruins have a well
const WAY_APART := 13.0      # tiles between two sites in one area
const HILLSIDE_PERCENT := 85
const RIVER_MOUTH := 4   # tiles: a bank, two of water, a bank
const ROOMS: Array[Vector2i] = [Vector2i(2, 8), Vector2i(1, 6)]   # hillside caves: tiles wider than the mouth on each side, tiles deep
const CAVE_ROOM := 150       # tiles you must be able to walk to from a passage
const LINK_REACH := 30       # tiles a passage goes to find the nearest cave
## Plain ground a site is cleared to.
const STONE_DEPTH := 12       # px at most: how deep a loose stone is
const FLOOR := {"beach": "SAND", "grassland": "GRASS", "forest": "FOREST_FLOOR", "desert": "DESERT",
	"snow": "SNOW", "swamp": "SWAMP", "mountains": "MOUNTAIN"}

var sites: Array[Dictionary] = []  # {"type", "cell" (bottom middle), "biome"}

var pictures: Array = []           # [Sprite2D, its site], for pointing at them

var solids := {}         # Vector2i -> Array of Rect2 in the world, for bodies.gd
var under_picture := {}  # cells a big picture lies on

var _world: Node2D
var _blocked := {}  # Vector2i -> site index
var _marks := {}    # Vector2i -> type, for the minimap
var _chests := {}   # Vector2i -> Sprite2D
var _reachable := {}  # cells you can walk to from the start (clearing trees and rocks)
var _big: Array = []  # [middle of the picture, Array of the Sprite2D parts that stand up]
var hollow := {}         # cells inside hills that never had rock in them: the hillside caves
var rivers: Rivers
var homes: Homes
var villages: Villages
var roads: Roads
var old: OldPlaces
var places: SurfacePlaces
var _planned := {}  # endless map: regions already decided
var _begun := {}    # those where a home (false) or only the river and the road (true) are still to come
var _housed := {}   # those whose home is decided, but not yet the other place
var _rained := {}   # those whose river is there, and only the road is not
var _cleared := {}  # endless map: cell -> floor tile under a site
var _drawn := false

static var _places := {}


func _init(world: Node2D) -> void:
	_world = world
	rivers = Rivers.new(world, self)
	homes = Homes.new(world, self)
	villages = Villages.new(world, self)
	roads = Roads.new(world, self)
	old = OldPlaces.new(world, self)
	places = SurfacePlaces.new(world, self)


## Chooses the sites and clears the ground under them. Changes `grid`, so call it
## straight after generating, before saved changes are applied.
func plan(grid: Dictionary, world_seed: int, spawn: Vector2i) -> void:
	_reachable = _flood(grid, spawn)
	var cells := {}  # biome -> [[random, cell]]
	for cell: Vector2i in grid:
		var biome: String = TileDefs.get_def(grid[cell]).get("biome", "")
		if FLOOR.has(biome) and Vector2(cell - spawn).length() > SPAWN_CLEAR:
			if not cells.has(biome):
				cells[biome] = []
			cells[biome].append([WorldGenerator.cell_rand(world_seed, cell, 21), cell])
	for biome: String in cells:
		cells[biome].sort()
	for biome: String in RUIN_COLUMNS:
		_try_add(grid, cells.get(biome, []), "ruin", biome, 1)
	_try_add(grid, cells.get("beach", []), "wreck", "beach", 3)
	_try_add(grid, cells.get("mountains", []), "cave", "mountains", 2)
	# a chest beside every ruin and wreck
	for site in sites.duplicate():
		if site["type"] == "cave":
			continue
		for offset: Vector2i in _chest_offsets():
			var at: Vector2i = site["cell"] + offset
			if _fits(grid, at, "chest", site["biome"]):
				_add(grid, at, "chest", site["biome"])
				break


## Spots around a site where its chest may go, nearest first.
func _chest_offsets() -> Array[Vector2i]:
	var offsets: Array[Vector2i] = [Vector2i(4, 0), Vector2i(-4, 0), Vector2i(0, 2), Vector2i(3, 2), Vector2i(-3, 2)]
	for reach in range(5, 10):
		offsets.append_array([Vector2i(reach, 0), Vector2i(-reach, 0), Vector2i(0, reach - 2),
			Vector2i(reach, 3), Vector2i(-reach, 3), Vector2i(reach, -4), Vector2i(-reach, -4)])
	return offsets


func _try_add(grid: Dictionary, candidates: Array, type: String, biome: String, count: int) -> void:
	var added := 0
	for entry: Array in candidates:
		if added >= count:
			return
		var cell: Vector2i = entry[1]
		if sites.any(func(s: Dictionary) -> bool: return Vector2(s["cell"] - cell).length() < SPACING):
			continue
		if _fits(grid, cell, type, biome):
			_add(grid, cell, type, biome)
			added += 1


static func _flood(grid: Dictionary, from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var todo: Array[Vector2i] = [from]
	while not todo.is_empty():
		var cell: Vector2i = todo.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + step
			if seen.has(next) or not grid.has(next):
				continue
			var def := TileDefs.get_def(grid[next])
			if def["walkable"] or def.has("harvest"):
				seen[next] = true
				todo.append(next)
	return seen


## The footprint and a one-tile path around it must be dry land, mostly of the right biome.
func _fits(grid: Dictionary, cell: Vector2i, type: String, biome: String) -> bool:
	# on a fixed island the path below must lead back to the start (not checked when endless)
	var size: Vector2i = FOOTPRINT[type]
	if _world.map == null and not _reachable.has(cell + Vector2i.DOWN):
		return false
	if _world.map != null:  # nor on a slope: a big picture is wider and taller than its footprint
		var around := Rect2i(cell - Vector2i(1, 1), Vector2i(3, 3)) if type == "chest" else Rect2i(cell - Vector2i(3, 6), Vector2i(7, 8))
		if not _world.map.generator.heights.is_level(around):
			return false
	var water := TileDefs.id_of("WATER")
	var total := 0
	var matching := 0
	for x in range(-size.x / 2 - 1, size.x / 2 + 2):
		for y in range(-size.y, 2):
			var at := cell + Vector2i(x, y)
			if grid.get(at, water) == water or _blocked.has(at):
				return false
			total += 1
			if TileDefs.get_def(grid[at]).get("biome", "") == biome:
				matching += 1
	# beaches are thin strips, so a wreck may rest partly on the grass behind
	return matching >= total * (0.25 if biome == "beach" else 0.6)


func _add(grid: Dictionary, cell: Vector2i, type: String, biome: String) -> void:
	var size: Vector2i = FOOTPRINT[type]
	var floor_id := TileDefs.id_of(FLOOR[biome])
	for x in range(-size.x / 2 - 1, size.x / 2 + 2):
		for y in range(-size.y, 2):
			grid[cell + Vector2i(x, y)] = floor_id
	var index := sites.size()
	sites.append({"type": type, "cell": cell, "biome": biome})
	for x in range(-size.x / 2, size.x / 2 + 1):
		for y in range(-size.y + 1, 1):
			_blocked[cell + Vector2i(x, y)] = index
			_marks[cell + Vector2i(x, y)] = type
	if type != "chest":
		_clear_above(grid, cell, size.y, floor_id)
	if type == "chest":  # one pixel is too small to see on the map
		_marks[cell + Vector2i.UP] = type


## The picture is taller than the cells it claims: no trees or rocks growing through it.
func _clear_above(grid: Dictionary, cell: Vector2i, rows: int, floor_id: int) -> void:
	for x in range(-3, 4):
		for y in range(-6, 2):
			var at := cell + Vector2i(x, y)
			under_picture[at] = true
			if y >= -rows:
				continue
			var type: int = grid.get(at, _world.map.generator.tile_at(at) if _world.map != null else floor_id)
			if not TileDefs.is_walkable(type) and not TileDefs.harvest(type).is_empty():
				grid[at] = floor_id
	if _world.map != null:
		_clear_trees(Rect2i(cell - Vector2i(5, 6), Vector2i(11, 11)))
		for x in range(-4, 5):   # and nothing smaller right beside it
			for y in range(-6, 4):
				clear_plant(cell + Vector2i(x, y))


## Endless map: no tree here, whose crown would cover what stands behind or beside it.
func _clear_trees(area: Rect2i) -> void:
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			clear_plant(Vector2i(x, y), true)


## Endless map: plain ground instead of the tree, rock or bush that would grow here.
func clear_plant(cell: Vector2i, trees_only: bool = false) -> void:
	if _cleared.has(cell):
		return
	var def := TileDefs.get_def(_world.map.generator.tile_at(cell))
	if def["walkable"] or not def.has("object") or (trees_only and def["object"].get("sheet", "") != "trees"):
		return
	_cleared[cell] = TileDefs.id_of(FLOOR.get(def.get("biome", ""), "GRASS"))


## Has the area of this chunk been decided? If not, this works out a part of its hills, so that
## deciding it is quick. Call it once a frame until it returns true.
func prepare(chunk: Vector2i) -> bool:
	chunk = Levels.flat(chunk * EndlessGenerator.CHUNK) / EndlessGenerator.CHUNK
	var region := Vector2i(floori(chunk.x / float(REGION)), floori(chunk.y / float(REGION)))
	if _planned.has(region):
		return true
	for x in REGION:
		for y in REGION:
			if not _world.map.generator.heights.prepare(region * REGION + Vector2i(x, y)):
				return false
	return GameState.world_gen < Rivers.GEN or (rivers.prepare(region) and _plan_step(region))


## Endless map: decides the site (if any) of the area this chunk is in. Everything it
## clears stays inside the area, so the answer never depends on what was explored first.
func plan_region(chunk: Vector2i) -> void:
	var region := Vector2i(floori(chunk.x / float(REGION)), floori(chunk.y / float(REGION)))
	if _planned.has(region):
		return
	if Levels.of(region * REGION * EndlessGenerator.CHUNK) != 0:  # the ways down reach below and into hills
		_planned[region] = true
		if GameState.world_gen >= WAYS_GEN:
			plan_region(Levels.flat(chunk * EndlessGenerator.CHUNK) / EndlessGenerator.CHUNK)
		return
	while not _plan_step(region):
		pass


## First the places, then the river a little at a time. True when the area is decided.
## Only as far as who lives there: rivers take much longer and can follow later.
func plan_home(region: Vector2i) -> void:
	while not _planned.has(region) and not _begun.get(region, false):
		_plan_step(region)


## Is it known yet who lives in this area?
func is_housed(region: Vector2i) -> bool:
	return _planned.has(region) or _begun.get(region, false)


func _plan_step(region: Vector2i) -> bool:
	if _begun.has(region):
		if not _begun[region]:   # someone may live here
			if not _housed.has(region):
				if homes.plan(region):
					_housed[region] = true
			elif places.plan(region):
				_begun[region] = true
				_housed.erase(region)
			return false
		if not _rained.has(region):   # it goes round everything else
			if roads.keep(region) and rivers.step(region):
				_rained[region] = true
			return false
		if roads.step(region):   # and the road over it
			_begun.erase(region)
			_rained.erase(region)
			_planned[region] = true
		return _planned.has(region)
	if Showrooms.LAND.intersects(Rect2i(region * REGION * EndlessGenerator.CHUNK, Vector2i.ONE * REGION * EndlessGenerator.CHUNK)):
		_planned[region] = true
		return true  # kept free for the test rooms of creative mode
	if WorldGenerator.cell_rand(_world.world_seed, region, 23) % 100 < SITE_PERCENT:
		_plan_site(region)
	if GameState.world_gen >= WAYS_GEN:
		_plan_way(region)
		_plan_hillside(region)
	_begun[region] = false
	return false


func _plan_site(region: Vector2i) -> void:
	var world_seed: int = _world.world_seed
	var corner := region * REGION * EndlessGenerator.CHUNK
	for i in SITE_TRIES:
		var roll := WorldGenerator.cell_rand(world_seed, region, 100 + i)
		var cell := corner + Vector2i(14 + roll % 36, 14 + (roll >> 8) % 36)
		if Vector2(cell - _world.map.spawn).length() <= SPAWN_CLEAR:
			continue
		var biome: String = TileDefs.get_def(_world.map.generator.tile_at(cell)).get("biome", "")
		if not FLOOR.has(biome):
			continue
		var type := "ruin"
		if biome == "beach":
			type = "wreck"
		elif biome == "mountains" and (roll >> 16) % 2 == 0:
			type = "cave"
		var size: Vector2i = FOOTPRINT[type]
		if not _fits(_sample(cell, size), cell, type, biome):
			continue
		_add_endless(cell, type, biome)
		if type == "ruin":
			old.set_stones(sites.back())
		if type == "ruin" and GameState.world_gen >= WAYS_GEN and roll % 100 < WELL_PERCENT:
			for offset: Vector2i in [Vector2i(-6, 1), Vector2i(6, 1), Vector2i(-6, -2), Vector2i(6, -2)]:
				if sites.back().has("stones") or sites.back()["type"] == OldPlaces.STONE:
					offset.x += signi(offset.x) * 2   # beside the stones
				if _fits(_sample(cell + offset, FOOTPRINT["well"]), cell + offset, "well", biome):
					_add_endless(cell + offset, "well", biome)
					break
		if type != "cave":
			for offset: Vector2i in _chest_offsets():
				var at: Vector2i = cell + offset
				if _fits(_sample(at, FOOTPRINT["chest"]), at, "chest", biome):
					_add_endless(at, "chest", biome)
					break
		return


## One more way down in this area, of the kind that belongs to the land there.
func _plan_way(region: Vector2i) -> void:
	var world_seed: int = _world.world_seed
	if WorldGenerator.cell_rand(world_seed, region, 24) % 100 >= WAY_PERCENT:
		return
	var corner := region * REGION * EndlessGenerator.CHUNK
	for i in SITE_TRIES:
		var roll := WorldGenerator.cell_rand(world_seed, region, 200 + i)
		var cell := corner + Vector2i(14 + roll % 36, 14 + (roll >> 8) % 36)
		var biome: String = TileDefs.get_def(_world.map.generator.tile_at(cell)).get("biome", "")
		if not WAY_IN.has(biome) or not _is_free(cell):
			continue
		var type: String = WAY_IN[biome]
		if _fits(_sample(cell, FOOTPRINT[type]), cell, type, biome):
			_add_endless(cell, type, biome)
			return


func _is_free(cell: Vector2i) -> bool:
	return Vector2(cell - _world.map.spawn).length() > SPAWN_CLEAR \
		and not sites.any(func(s: Dictionary) -> bool: return s["type"] != "waterfall" and Vector2(s["cell"] - cell).length() < WAY_APART)


## A cave that opens in the southern face of a hill: you just walk in. Steps at its end lead on
## down. The first fitting face of the area, looked for from a place that the seed chooses.
func _plan_hillside(region: Vector2i) -> void:
	var heights: Heights = _world.map.generator.heights
	var world_seed: int = _world.world_seed
	if not heights.hilly or WorldGenerator.cell_rand(world_seed, region, 25) % 100 >= HILLSIDE_PERCENT:
		return
	var corner := region * REGION * EndlessGenerator.CHUNK
	var from := WorldGenerator.cell_rand(world_seed, region, 26)
	for room in ROOMS:
		for i in 44:
			var x := corner.x + 10 + (from + i * 7) % 44
			for y in range(corner.y + 14, corner.y + 56):
				var low := Vector2i(x, y)
				if heights.at(low + Vector2i.UP) > heights.at(low) and _is_free(low) and has_hillside_room(low, room, 2):
					open_hillside(low, room)
					return


## `low`: the ground right in front of the left end of a mouth `wide` tiles wide.
func has_hillside_room(low: Vector2i, room: Vector2i, wide: int) -> bool:
	var generator: EndlessGenerator = _world.map.generator
	var heights := generator.heights
	var level := heights.at(low) + 1
	for x in range(-room.x - 1, room.x + wide + 1):   # solid hill all round, and level ground in front
		for y in range(-room.y - 1, 2):
			var top := low + Vector2i(x, y)
			if heights.slope_on(top) != null or _blocked.has(top) or under_picture.has(top) and y < 0 or hollow.has(Levels.on(top, level)):
				return false
			if (y < 0 and heights.at(top) < level) or (y >= 0 and x >= -1 and x <= wide and (heights.at(top) != level - 1 or heights.is_face(top) or generator.is_water(top))):
				return false
	return true


## `wet`: a river runs in through the middle of a wider mouth, with a bank on both sides.
func open_hillside(low: Vector2i, room: Vector2i, wet: bool = false) -> void:
	var generator: EndlessGenerator = _world.map.generator
	var level := generator.heights.at(low) + 1
	var wide := RIVER_MOUTH if wet else 2
	var floor_id := TileDefs.id_of("CAVE_FLOOR")
	for along in range(1, room.y + 1):
		for across in (range(0, wide) if along < 4 else range(-room.x, room.x + wide)):
			if room.x > 0 and along in [4, room.y] and across in [-room.x, room.x + wide - 1]:
				continue  # rounded
			var cell := Levels.on(low + Vector2i(across, -along), level)
			hollow[cell] = true
			_cleared[cell] = TileDefs.id_of("WATER") if wet and across in [1, 2] and along < room.y else floor_id
	var steps := Levels.on(low + Vector2i(wide - 1 + room.x if wet else 0, 1 - room.y), level)
	_cleared[steps] = TileDefs.id_of("CAVE_STAIRS")
	if room.x > 0:
		_cleared[Levels.on(low + Vector2i(-room.x if wet else room.x + 1, 1 - room.y), level)] = TileDefs.id_of("CRYSTAL")
	for x in range(-1, wide + 1):  # nothing grows in the doorway
		for y in 2:
			var type: int = generator.tile_at(low + Vector2i(x, y))
			if not TileDefs.is_walkable(type) or TileDefs.get_def(type).has("hazard"):
				var biome: String = TileDefs.get_def(type).get("biome", "")
				_cleared[low + Vector2i(x, y)] = TileDefs.id_of(FLOOR.get(biome, "GRASS"))
	_clear_trees(Rect2i(low - Vector2i(2, 0), Vector2i(wide + 4, 5)))   # nor hides it
	sites.append({"type": "river cave" if wet else "hillside", "cell": low + Vector2i(wide - 1 if wet else 0, 0), "biome": TileDefs.get_def(generator.tile_at(low)).get("biome", "")})
	_dig_below(Levels.flat(steps))
	if _world.inside != null:
		_world.inside.note_hollow()


func put_water(cell: Vector2i) -> void:
	_cleared[cell] = TileDefs.id_of("WATER")


## Cells in an area on the surface that something of ours needs: sites, their pictures and
## what was cleared for them, also the tops over hillside caves.
func taken_in(area: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			var cell := Vector2i(x, y)
			if _cleared.has(cell) or under_picture.has(cell) or _blocked.has(cell) or hollow.has(Levels.on(cell, 1)):
				out.append(cell)
	return out


## The room under a way down, with its ladder, and a passage to the nearest cave, so that you
## can also find your way out here from below. Stays inside the area.
func _dig_below(top: Vector2i) -> void:
	var ladder := Levels.on(top, -1)
	for x in range(-3, 4):
		for y in range(-2, 4):
			if absi(x) + absi(y) < 5:
				_hollow_out(ladder + Vector2i(x, y))
	_cleared[ladder] = TileDefs.id_of("CAVE_EXIT")
	_cleared[ladder + Vector2i.DOWN] = TileDefs.id_of("CAVE_FLOOR")
	var size := REGION * EndlessGenerator.CHUNK
	var area := Rect2i(Vector2i((Vector2(ladder) / size).floor()) * size, Vector2i.ONE * size).grow(-2)
	var at := ladder + Vector2i.DOWN
	var goal := _nearest_cave(at, area)
	var i := 0
	while at != goal:
		var left := goal - at
		i += 1
		var turn := WorldGenerator.cell_rand(_world.world_seed, at, 27) % 100
		var along: bool = turn < 100 * absi(left.x) / (absi(left.x) + absi(left.y))
		at += Vector2i(signi(left.x), 0) if along else Vector2i(0, signi(left.y))
		for step: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN]:
			_hollow_out(at + step)


## A cave with some room, or where you are if there is none.
func _nearest_cave(from: Vector2i, area: Rect2i) -> Vector2i:
	var small := {}   # what is in caves that lead nowhere
	for reach in range(5, LINK_REACH):
		for x in range(-reach, reach + 1):
			for y: int in (range(-reach, reach + 1) if absi(x) == reach else [-reach, reach]):
				var cell := from + Vector2i(x, y)
				if area.has_point(cell) and not _cleared.has(cell) and not small.has(cell) and _is_cave_floor(cell) and _goes_on(cell, small):
					return cell
	return from


func _goes_on(from: Vector2i, small: Dictionary) -> bool:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	var next := 0
	while next < queue.size():
		for way: Vector2i in _world.DIRS4:
			var cell := queue[next] + way
			if not seen.has(cell) and _is_cave_floor(cell):
				seen[cell] = true
				queue.append(cell)
		next += 1
		if queue.size() >= CAVE_ROOM:
			return true
	small.merge(seen)
	return false


func _is_cave_floor(cell: Vector2i) -> bool:
	return _world.map.generator.tile_at(cell) == _world.T.CAVE_FLOOR


func _hollow_out(cell: Vector2i) -> void:
	var type: int = _world.map.generator.tile_at(cell)
	if not _cleared.has(cell) and (TileDefs.get_def(type).get("rock", false) or type == _world.T.WATER):
		_cleared[cell] = TileDefs.id_of("CAVE_FLOOR")


## The tiles _fits() looks at, straight from the generator.
func _sample(cell: Vector2i, size: Vector2i) -> Dictionary:
	var grid := {}
	for x in range(-size.x / 2 - 1, size.x / 2 + 2):
		for y in range(-size.y, 2):
			var at := cell + Vector2i(x, y)
			grid[at] = _cleared.get(at, _world.map.generator.tile_at(at))
	return grid


func _add_endless(cell: Vector2i, type: String, biome: String) -> void:
	_add(_cleared, cell, type, biome)
	if WAYS.has(type) and GameState.world_gen >= WAYS_GEN:
		_dig_below(cell)
	if _drawn:
		_add_sprite(sites.back())


## A site of one tile that stands by itself, such as a rune stone.
func add_small(site: Dictionary) -> void:
	var cell: Vector2i = site["cell"]
	for x in range(-1, 2):
		for y in range(-1, 2):
			clear_plant(cell + Vector2i(x, y))
			under_picture[cell + Vector2i(x, y)] = true
	_blocked[cell] = sites.size()
	sites.append(site)
	if _drawn:
		_add_sprite(site)


## Endless map: applies the cleared ground to a freshly generated chunk.
func clear_ground(cells: Dictionary) -> void:
	for cell: Vector2i in cells:
		if _cleared.has(cell):
			cells[cell] = _cleared[cell]


## Puts the pictures into the world.
func draw() -> void:
	_drawn = true
	for site in sites:
		_add_sprite(site)


func _add_sprite(site: Dictionary) -> void:
	if site["type"] in ["hillside", "river cave", "waterfall", "village"] or String(site["type"]).ends_with(" home"):
		return  # drawn by interior.gd and rivers.gd, or made of tiles
	if site.has("place"):
		places.add_picture(site)
		return
	if site["type"] == OldPlaces.STONE:
		old.add_picture(site)
		return
	var s := Sprite2D.new()
	var size := CHEST_SIZE
	var column := 2
	match site["type"]:
		"ruin":
			s.texture = load(RUIN_SHEET)
			size = 112
			column = RUIN_COLUMNS.find(site["biome"])
		"wreck":
			s.texture = load(WRECK_SHEET)
			size = 112
			column = 0
		"chest":
			s.texture = load(CHEST_SHEET)
			column = 2 if old.days_left(site) == 0 else 3
			_chests[site["cell"]] = s
		_:
			s.texture = load(WAYS_SHEET)
			size = WAYS_SIZE
			column = WAYS[site["type"]][0] + int(site["type"] == "sinkhole" and site["biome"] == "desert")
	s.region_enabled = true
	s.region_rect = Rect2(column * size, 0, size, size)
	var foot: Vector2 = _world.cell_to_world(site["cell"]) + Vector2(0, 6)
	s.position = foot
	s.offset = Vector2(0, 2 - size / 2.0)
	s.visible = _world.level == 0
	_world.add_child(s)
	pictures.append([s, site])
	if site["type"] == "chest":
		s.add_child(ContactShadow.new(18, 0.0))
		_add_solid(Rect2(foot + Vector2(-8, -10), Vector2(16, 11)))
		return
	s.z_index = -1  # flat on the ground
	_stand_up(s, foot + Vector2(-size / 2.0, 2 - size), site["biome"] if site["type"] == "ruin" else site["type"])


## The picture of a small site: it can be pointed at, stops you, and turns see-through.
func stand_small(s: Sprite2D, site: Dictionary, solid: Rect2) -> void:
	pictures.append([s, site])
	_big.append([s.position, [s]])
	_add_solid(solid)


## Shows the chests that have something in them again as closed.
func refill() -> void:
	for cell: Vector2i in _chests:
		(_chests[cell] as Sprite2D).region_rect.position.x = CHEST_SIZE * (2 if old.days_left(sites[_blocked[cell]]) == 0 else 3)


## Adds the parts of a big picture that stand up. `corner` is its top left in the world.
func _stand_up(whole: Sprite2D, corner: Vector2, place: String) -> void:
	var standing: Array[Sprite2D] = []
	for part: Dictionary in parts_of(place):
		for solid: Array in part["solid"]:
			var box := _rect(solid)
			_add_solid(Rect2(corner + box.position, box.size))
		for piece: Array in part["rects"]:
			var box := _rect(piece)
			var s := Sprite2D.new()
			s.texture = whole.texture
			s.region_enabled = true
			s.region_rect = Rect2(whole.region_rect.position + box.position, box.size)
			s.position = corner + Vector2(box.get_center().x, part["foot"])
			s.offset = Vector2(0, box.get_center().y - float(part["foot"]))
			s.visible = _world.level == 0
			_world.add_child(s)
			standing.append(s)
	_big.append([corner + whole.region_rect.size / 2.0, standing])


## The standing parts of a place in data/places.json, loose stones included.
static func parts_of(place: String) -> Array:
	if _places.is_empty():
		_places = JSON.parse_string(FileAccess.get_file_as_string(PARTS_PATH))
	var parts: Array = _places[place]["parts"].duplicate()
	for stone: Array in _places[place]["stones"]:
		var depth := minf(STONE_DEPTH, (stone[3] - stone[1]) * 0.6)
		parts.append({"foot": stone[3] - 3.0, "rects": [stone],
			"solid": [[stone[0] + 1, stone[3] - 1 - depth, stone[2] - 1, stone[3] - 1]]})
	return parts


static func _rect(edges: Array) -> Rect2:
	return Rect2(edges[0], edges[1], edges[2] - edges[0], edges[3] - edges[1])


## For what isn't part of a place: works.gd.
func add_solid(box: Rect2) -> void:
	_add_solid(box)


func remove_solid(box: Rect2) -> void:
	for cell: Vector2i in solids.keys():
		(solids[cell] as Array).erase(box)


func _add_solid(box: Rect2) -> void:
	var from: Vector2i = _world.cell_on(box.position, 0)
	var to: Vector2i = _world.cell_on(box.end, 0)
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			var cell := Vector2i(x, y)
			if not solids.has(cell):
				solids[cell] = []
			solids[cell].append(box)


## True if a point is inside something solid of a ruin, wreck, cave or chest.
func is_solid_at(cell: Vector2i, at: Vector2) -> bool:
	for box: Rect2 in solids.get(cell, []):
		if box.has_point(at):
			return true
	return false


## Turns the parts of a ruin, wreck or cave that cover the player see-through.
func fade_around(pos: Vector2) -> void:
	for place: Array in _big:
		var close: bool = (place[0] as Vector2).distance_to(pos) < (place[2] if place.size() > 2 else 110.0)
		for s: Sprite2D in place[1]:
			var hides: bool = close and s.position.y > pos.y and _world.controls != null and _world.controls.aim.hides(s, pos)
			s.modulate.a = 0.45 if hides else 1.0


## Where the chests are drawn, so tree canopies over them can turn see-through.
func chest_points() -> Array[Vector2]:
	var points: Array[Vector2] = []
	for chest: Sprite2D in _chests.values():
		points.append(chest.position)
	return points


## "ruin", "wreck", "chest" or one of WAYS if one stands on this cell, else "".
func type_at(cell: Vector2i) -> String:
	return sites[_blocked[cell]]["type"] if _blocked.has(cell) else ""


## The picture of the place on a cell, or null.
func picture_at(cell: Vector2i) -> Sprite2D:
	if _blocked.has(cell):
		for place: Array in pictures:
			if is_same(place[1], sites[_blocked[cell]]):
				return place[0]
	return null


## These places are all on the surface.
func show_level(level: int) -> void:
	rivers.show_level(level)
	for place: Array in pictures:
		(place[0] as Sprite2D).visible = level == 0
	for place: Array in _big:
		for s: Sprite2D in place[1]:
			s.visible = level == 0


## The solid cell of a place that is closest to `from`.
func closest_cell(site: Dictionary, from: Vector2i) -> Vector2i:
	var best: Vector2i = site["cell"]
	var size: Vector2i = Vector2i(3, 2) if site.has("place") else FOOTPRINT.get(site["type"], Vector2i.ONE)
	for x in range(-size.x, size.x + 1):
		for y in range(-size.y, size.y + 1):
			var cell: Vector2i = site["cell"] + Vector2i(x, y)
			if _blocked.has(cell) and is_same(sites[_blocked[cell]], site) \
					and (cell - from).length_squared() < (best - from).length_squared():
				best = cell
	return best


func blocks(cell: Vector2i) -> bool:
	return _blocked.has(cell)


## Does daylight fall into the caves here?
func is_open_to_sky(cell: Vector2i) -> bool:
	return OPEN_TO_SKY.has(type_at(cell))


## The kind of place, or "".
func mark_at(cell: Vector2i) -> String:
	return _marks.get(cell, "")


## Is there something to use here? A ruin or a wreck only while it still has something.
func is_usable(cell: Vector2i) -> bool:
	var type := type_at(cell)
	if type != "" and sites[_blocked[cell]].has("place"):
		return places.is_usable(sites[_blocked[cell]])
	return type == "chest" or type == OldPlaces.STONE or WAYS.has(type) or (type != "" and old.is_waiting(sites[_blocked[cell]]))


## Use on a landmark. Returns true if there was one there.
func interact(cell: Vector2i) -> bool:
	if not _blocked.has(cell):
		return false
	var site: Dictionary = sites[_blocked[cell]]
	if site.has("place"):
		places.use(site)
		return true
	match site["type"]:
		"chest": _open(site)
		"wreck": old.search_wreck(site)
		"ruin": old.look_at_ruin(site)
		OldPlaces.STONE: old.touch(site)
		_: _world.caves.enter(site["cell"], WAYS[site["type"]][1])
	return true


func _open(site: Dictionary) -> void:
	var cell: Vector2i = site["cell"]
	if old.days_left(site) != 0:
		old.say_empty(site, "Empty")
		return
	old.empty(site)
	GameState.count("chests")
	(_chests[cell] as Sprite2D).region_rect.position.x = 3 * CHEST_SIZE
	_world.audio.play("craft")
	_world.effects.pop(_chests[cell])
	_world.effects.puff(cell)
	_world.give_loot(DropTables.roll(site.get("loot", "chest_" + String(site["biome"]))),
		_world.cell_to_world(cell))
