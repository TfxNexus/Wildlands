class_name WorldMap
extends RefCounted
## The endless map's data (world_gen 4 and up). Chunks are generated when first asked for
## and dropped when far away: your changes live in GameState, so they come back the same.

const CHUNK := EndlessGenerator.CHUNK
const PREFETCH := Vector2i(2, 2)  # chunks made ready beyond the drawn ones, one per frame
const KEEP := 8                   # chunks further than this are forgotten
const SPAWN_ROOM := 1200          # tiles you must be able to reach from the start

var spawn := Vector2i.ZERO
var generator: EndlessGenerator

var loads := 0   # how many chunks were made so far

var _world: Node2D
var _loaded := {}  # chunk -> true
var _lamps := {}   # cell -> true: those that came with a room underground
var _center := Vector2i(2147483647, 0)


func _init(world: Node2D) -> void:
	_world = world
	generator = EndlessGenerator.new(world.world_seed, GameState.world_gen)


static func chunk_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(cell.x / float(CHUNK)), floori(cell.y / float(CHUNK)))


func ensure(cell: Vector2i) -> void:
	var chunk := chunk_of(cell)
	if not _loaded.has(chunk):
		_load(chunk)


func is_loaded(chunk: Vector2i) -> bool:
	return _loaded.has(chunk)


## Call every frame with the player's cell: prepares a chunk ahead (or a part
## of one) and drops far ones.
func update(cell: Vector2i) -> void:
	var center := chunk_of(cell)
	if center != _center:
		_center = center
		for chunk: Vector2i in _loaded.keys():
			var away := (Levels.flat(chunk * CHUNK) / CHUNK if Levels.is_inside(chunk * CHUNK) else chunk) - center
			if absi(away.x) > KEEP or absi(away.y) > KEEP:
				_unload(chunk)
	var reach := ViewZoom.load_radius() + PREFETCH
	for x in range(-reach.x, reach.x + 1):
		for y in range(-reach.y, reach.y + 1):
			if not _loaded.has(center + Vector2i(x, y)):
				if _world.landmarks.prepare(center + Vector2i(x, y)) and generator.heights.prepare(center + Vector2i(x, y)):
					_load(center + Vector2i(x, y))
				return


func _load(chunk: Vector2i) -> void:
	_loaded[chunk] = true
	loads += 1
	_world.landmarks.plan_region(chunk)  # may clear ground for a site in this area
	var cells := generator.generate_chunk(chunk)
	_world.landmarks.clear_ground(cells)
	_world._base.merge(cells, true)
	WorldData.apply_changes(cells, GameState.places)
	_world._grid.merge(cells, true)
	if Levels.is_cave(chunk * CHUNK):
		_furnish(chunk)
		for cell: Vector2i in cells:   # the track of an old mine, also under its cart
			if int(_world._base[cell]) in [TileDefs.id_of("RAILS"), TileDefs.id_of("MINE_CART")]:
				_world.data.floors[cell] = TileDefs.id_of("RAILS")
	_world.landmarks.rivers.loaded(chunk)


## Floors and lamps of the rooms underground (cave_places.gd).
func _furnish(chunk: Vector2i) -> void:
	var box := Rect2i(chunk * CHUNK, Vector2i.ONE * CHUNK)
	for place: Dictionary in generator.places_of(box.position).built_in(box):
		var plan := CavePlaces.plan_of(place["def"])
		for spot: Vector2i in plan["covers"]:
			if box.has_point(place["at"] + spot):
				_world.data.floors[place["at"] + spot] = plan["covers"][spot]
		for spot: Vector2i in plan["tops"]:
			if box.has_point(place["at"] + spot) and TileDefs.get_def(TileDefs.id_of(plan["tops"][spot])).has("lamp"):
				_lamps[place["at"] + spot] = true
				_light(place["at"] + spot)


## Not if you took it away.
func _light(cell: Vector2i) -> void:
	if _world.lights != null and TileDefs.get_def(int(_world._grid.get(cell, 0))).has("lamp"):
		_world.lights.add_torch(cell)


## The first part of the map is loaded before there are lights.
func light_all() -> void:
	for cell: Vector2i in _lamps:
		_light(cell)


func _unload(chunk: Vector2i) -> void:
	_loaded.erase(chunk)
	for x in range(chunk.x * CHUNK, (chunk.x + 1) * CHUNK):
		for y in range(chunk.y * CHUNK, (chunk.y + 1) * CHUNK):
			var cell := Vector2i(x, y)
			_world._grid.erase(cell)
			_world._base.erase(cell)
			_world._depth.erase(cell)
			_world.data.floors.erase(cell)
			if _lamps.erase(cell) and not GameState.places.has(cell):   # your own stay
				_world.lights.remove_torch(cell)


## Grass near the middle of the world with room to walk (not a tiny island).
func find_spawn() -> Vector2i:
	var grass := TileDefs.id_of("GRASS")
	var tried := {}  # cells already known to be in a pocket that is too small
	for ring in range(0, 200):
		var reach := ring * 6
		for i in maxi(1, ring * 8):
			var cell := Vector2i((Vector2.from_angle(TAU * i / maxi(1, ring * 8)) * reach).round())
			if not tried.has(cell) and generator.tile_at(cell) == grass \
					and (not generator.heights.ridges or generator.heights.at(cell) == 0) \
					and generator.heights.is_level(Rect2i(cell - Vector2i.ONE * 2, Vector2i.ONE * 5)) and _has_room(cell, tried):
				return cell
	return Vector2i.ZERO


func _has_room(from: Vector2i, tried: Dictionary) -> bool:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	var i := 0
	while i < queue.size():
		var cell := queue[i]
		i += 1
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + step
			if seen.has(next):
				continue
			if not generator.heights.joined(cell, next):
				continue
			var def := TileDefs.get_def(generator.tile_at(next))
			if def["walkable"] or def.has("harvest"):
				seen[next] = true
				queue.append(next)
		if queue.size() >= SPAWN_ROOM:
			return true
	tried.merge(seen)
	return false
