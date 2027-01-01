class_name Furniture
extends RefCounted
## Furniture (2.6, D-109): which way a piece faces, turning it, and sitting down.
## What a piece can do is in data/tiles.json: "joins" (one with the same beside it), "turns",
## "seat", "holds" (like a chest) and "lamp". Pictures: tools/draw_joinery.py.

## The four ways, in the order of the pictures: towards you, left, away, right.
const WAYS: Array[Vector2i] = [Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT]
const WAY_NAMES: Array[String] = ["down", "left", "up", "right"]
const TABLES: Array[String] = ["table", "counter"]
const BY_ITSELF := -1

## The way for the next piece, once you pressed R. Until then each piece finds its own.
var next := BY_ITSELF

var _world: Node2D


func _init(world: Node2D) -> void:
	_world = world
	_world.tile_changed.connect(func(cell: Vector2i, old: int, new: int) -> void:
		if old != new and turns(old):
			GameState.turned.erase(cell))


## Every furniture tile that can do this, like "seat" or "lamp".
static func tiles_that(what: String) -> Array[String]:
	return TileDefs.names().filter(func(tile: String) -> bool: return TileDefs.get_def(TileDefs.id_of(tile)).has(what))


## Tables and counters of every wood.
static func tables() -> Array[String]:
	return TileDefs.names().filter(func(tile: String) -> bool: return TileDefs.get_def(TileDefs.id_of(tile)).get("furniture", "") in TABLES)


# --- Turning ------------------------------------------------------------------------

## Which picture of WAYS a piece shows.
func way_of(cell: Vector2i) -> int:
	return GameState.turned.get(cell, own_way(cell, _is_chair(_world.get_tile(cell))))


## The way of a piece that is about to go here.
func way_for(cell: Vector2i, type: int) -> int:
	return own_way(cell, _is_chair(type)) if next == BY_ITSELF else next


## Chairs look at the table beside them. Everything else has its back to a wall.
func own_way(cell: Vector2i, chair: bool) -> int:
	if chair:
		var table := table_beside(cell)
		if table >= 0:
			return table
	for way: int in [0, 3, 1, 2]:
		var behind: Vector2i = cell - WAYS[way]
		if not _world.storeys.is_gap(behind) and TileDefs.get_def(_world.get_tile(behind)).get("connects", false):
			return way
	return 0


## The way to a table, or -1.
func table_beside(cell: Vector2i) -> int:
	for way: int in [3, 1, 2, 0]:
		var beside: Vector2i = cell + WAYS[way]
		if not _world.storeys.is_gap(beside) and TileDefs.get_def(_world.get_tile(beside)).get("furniture", "") in TABLES:
			return way
	return -1


static func _is_chair(type: int) -> bool:
	return TileDefs.get_def(type).get("seat", false)


static func turns(type: int) -> bool:
	return TileDefs.get_def(type).get("turns", false)


## R: turns the piece you point at, or the one you are about to place. False if there is none.
func turn(cell: Vector2i) -> bool:
	if _world.controls.held_piece() == Hammer.PLAN:
		_world.building.hammer.plans.turn()
		return true
	var wall: Vector2i = _world.hangings.aimed()
	if wall != Hangings.NONE and _world.hangings.turn(wall):
		return true
	if _world.machines.turn(cell):
		return true
	if not _world.storeys.is_gap(cell) and turns(_world.get_tile(cell)):
		if _world.player.is_seated():
			_world.player.stand_up()
		face(cell, (way_of(cell) + 1) % WAYS.size())
		_world.effects.pop(_world._chunks.objects.get(cell))
		_world.audio.play("click")
		return true
	var id: String = _world.controls.held_piece()
	if _world.hangings.turn_next(id):
		return true
	if not Building.PIECES.has(id):
		return false
	var type := TileDefs.id_of(Building.PIECES[id])
	if not turns(type):
		return false
	next = (way_for(cell, type) + 1) % WAYS.size()
	_world.audio.play("click")
	return true


func face(cell: Vector2i, way: int) -> void:
	GameState.turned[cell] = way
	_world.redraw(cell)


## [x, y, level, way] per piece that you turned yourself.
static func to_rows(turned: Dictionary) -> Array:
	var rows := []
	for cell: Vector2i in turned:
		rows.append(Levels.to_row(cell) + [turned[cell]])
	return rows


static func from_rows(rows: Array) -> Dictionary:
	var turned := {}
	for row: Array in rows:
		turned[Levels.from_row(row)] = posmod(int(row[3]), WAYS.size())
	return turned


# --- Sitting ------------------------------------------------------------------------

## Sits down on a chair, stool or bench, looking at the table if there is one.
func sit(cell: Vector2i) -> void:
	var player: Player = _world.player
	if player.is_seated():
		player.stand_up()
		return
	var middle: Vector2 = _world.cell_to_world(cell)
	var way := table_beside(cell)
	if turns(_world.get_tile(cell)):
		way = way_of(cell)
	elif way < 0:   # you turn round and sit
		var from: Vector2 = player.position - middle
		way = (3 if from.x > 0.0 else 1) if absf(from.x) > absf(from.y) else 0 if from.y > 0.0 else 2
	player.sit_down(middle, WAYS[way], turns(_world.get_tile(cell)))
