class_name Landmarks
extends RefCounted
## Ruins, shipwrecks, cave entrances and loot chests. Their places come from the seed, so
## only opened chests are saved (GameState.opened_chests).

const RUIN_SHEET := "res://assets/art/pack/landmarks.png"  # 112 px cells
const BUILT_SHEET := "res://assets/art/pack/structures.png"# 96 px cells: cave, wreck
const CHEST_SHEET := "res://assets/art/pack/props.png"     # 16 px: closed in column 2, open in 3
const RUIN_COLUMNS := ["grassland", "forest", "desert", "snow", "swamp", "mountains"]
const SPACING := 20.0       # tiles between landmarks
const SPAWN_CLEAR := 14.0   # tiles kept free around the start
const REGION := 4            # endless map: chunks per side of an area that may hold a site
const SITE_PERCENT := 60
const SITE_TRIES := 40
## Cells each one blocks: width, then rows going up from its foot.
const FOOTPRINT := {"ruin": Vector2i(5, 3), "cave": Vector2i(5, 2), "wreck": Vector2i(5, 2), "chest": Vector2i(1, 1)}
## Plain ground a site is cleared to.
const FLOOR := {"beach": "SAND", "grassland": "GRASS", "forest": "FOREST_FLOOR", "desert": "DESERT",
	"snow": "SNOW", "swamp": "SWAMP", "mountains": "MOUNTAIN"}

var sites: Array[Dictionary] = []  # {"type", "cell" (bottom middle), "biome"}

var pictures: Array = []           # [Sprite2D, its site], for pointing at them

var _world: Node2D
var _blocked := {}  # Vector2i -> site index
var _marks := {}    # Vector2i -> type, for the minimap
var _chests := {}   # Vector2i -> Sprite2D
var _reachable := {}  # cells you can walk to from the start (clearing trees and rocks)
var _big: Array[Sprite2D] = []  # ruins, wrecks and caves: tall enough to hide the player
var _planned := {}  # endless map: regions already decided
var _cleared := {}  # endless map: cell -> floor tile under a site
var _drawn := false


func _init(world: Node2D) -> void:
	_world = world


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
	if type == "chest":  # one pixel is too small to see on the map
		_marks[cell + Vector2i.UP] = type


## Endless map: decides the site (if any) of the area this chunk is in. Everything it
## clears stays inside the area, so the answer never depends on what was explored first.
func plan_region(chunk: Vector2i) -> void:
	var region := Vector2i(floori(chunk.x / float(REGION)), floori(chunk.y / float(REGION)))
	if _planned.has(region):
		return
	_planned[region] = true
	if CaveGenerator.is_under(region * REGION * EndlessGenerator.CHUNK):
		return  # no ruins underground
	var world_seed: int = _world.world_seed
	if WorldGenerator.cell_rand(world_seed, region, 23) % 100 >= SITE_PERCENT:
		return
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
		if type != "cave":
			for offset: Vector2i in _chest_offsets():
				var at: Vector2i = cell + offset
				if _fits(_sample(at, FOOTPRINT["chest"]), at, "chest", biome):
					_add_endless(at, "chest", biome)
					break
		return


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
	if _drawn:
		_add_sprite(sites.back())


## Endless map: applies the cleared ground to a freshly generated chunk.
func clear_ground(cells: Dictionary) -> void:
	for cell: Vector2i in _cleared:
		if cells.has(cell):
			cells[cell] = _cleared[cell]


## Puts the pictures into the world.
func draw() -> void:
	_drawn = true
	for site in sites:
		_add_sprite(site)


func _add_sprite(site: Dictionary) -> void:
	var s := Sprite2D.new()
	var size := 16
	var column := 2
	match site["type"]:
		"ruin":
			s.texture = load(RUIN_SHEET)
			size = 112
			column = RUIN_COLUMNS.find(site["biome"])
		"cave", "wreck":
			s.texture = load(BUILT_SHEET)
			size = 96
			column = 0 if site["type"] == "cave" else 1
		"chest":
			s.texture = load(CHEST_SHEET)
			column = 3 if GameState.opened_chests.has(site["cell"]) else 2
			_chests[site["cell"]] = s
	s.region_enabled = true
	s.region_rect = Rect2(column * size, 0, size, size)
	s.position = _world.ground.map_to_local(site["cell"]) + Vector2(0, 6)
	s.offset = Vector2(0, 2 - size / 2.0)
	_world.add_child(s)
	pictures.append([s, site])
	if size > 16:
		_big.append(s)


## Turns a ruin, wreck or cave see-through while the player is behind it.
func fade_around(pos: Vector2) -> void:
	for s in _big:
		var size: float = s.region_rect.size.x
		var behind := pos.y < s.position.y and s.position.y - pos.y < size * 0.8 \
			and absf(s.position.x - pos.x) < size * 0.4
		s.modulate.a = 0.45 if behind else 1.0


## Where the chests are drawn, so tree canopies over them can turn see-through.
func chest_points() -> Array[Vector2]:
	var points: Array[Vector2] = []
	for chest: Sprite2D in _chests.values():
		points.append(chest.position)
	return points


## "ruin", "wreck", "cave" or "chest" if one stands on this cell, else "".
func type_at(cell: Vector2i) -> String:
	return sites[_blocked[cell]]["type"] if _blocked.has(cell) else ""


## The picture of the place on a cell, or null.
func picture_at(cell: Vector2i) -> Sprite2D:
	if _blocked.has(cell):
		for place: Array in pictures:
			if is_same(place[1], sites[_blocked[cell]]):
				return place[0]
	return null


## The solid cell of a place that is closest to `from`.
func closest_cell(site: Dictionary, from: Vector2i) -> Vector2i:
	var best: Vector2i = site["cell"]
	var size: Vector2i = FOOTPRINT[site["type"]]
	for x in range(-size.x, size.x + 1):
		for y in range(-size.y, size.y + 1):
			var cell: Vector2i = site["cell"] + Vector2i(x, y)
			if _blocked.has(cell) and is_same(sites[_blocked[cell]], site) \
					and (cell - from).length_squared() < (best - from).length_squared():
				best = cell
	return best


func blocks(cell: Vector2i) -> bool:
	return _blocked.has(cell)


## "ruin", "wreck", "cave", "chest" or "".
func mark_at(cell: Vector2i) -> String:
	return _marks.get(cell, "")


## Use on a landmark. Returns true if there was one there.
func interact(cell: Vector2i) -> bool:
	if not _blocked.has(cell):
		return false
	var site: Dictionary = sites[_blocked[cell]]
	match site["type"]:
		"chest": _open(site)
		"cave": _world.caves.enter(site["cell"])
		"wreck": _world.hud.toast("An old wreck, picked clean", 2.0)
		"ruin": _world.hud.toast("Ancient ruins", 2.0)
	return true


func _open(site: Dictionary) -> void:
	var cell: Vector2i = site["cell"]
	if GameState.opened_chests.has(cell):
		_world.hud.toast("Empty")
		return
	GameState.opened_chests[cell] = true
	GameState.count("chests")
	(_chests[cell] as Sprite2D).region_rect.position.x = 3 * 16
	_world.audio.play("craft")
	_world.effects.pop(_chests[cell])
	_world.effects.puff(cell)
	_world.give_loot(DropTables.roll("chest_" + String(site["biome"])),
		_world.ground.map_to_local(cell))
