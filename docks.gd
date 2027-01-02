class_name Docks
extends RefCounted
## Docks (3.1, D-149): boards on posts over the water. They lie on it like a floor lies on the
## ground, so a chest or a lamp can stand on them, and boats can lie beside them. A dock begins at
## the shore or at another one. Pictures: tools/draw_docks.py.

const ITEM := "dock"
const TOO_HEAVY: Array[String] = ["mine_shaft", "lift", "portal", "rails", "electric_rails", "mine_cart", "chest_cart"]
const BOAT_ROOM := 9.0           # px between the middle of a board and a boat

static var _tile := TileDefs.id_of("DOCK")


static func is_dock(world: Node2D, cell: Vector2i) -> bool:
	return Levels.of(cell) == 0 and world.cover_at(cell) == _tile


## Why a board can't go on a cell, or "". `also`: cells where others are about to go.
static func problem(world: Node2D, cell: Vector2i, also: Dictionary = {}) -> String:
	if Levels.of(cell) != 0:
		return "It belongs under the open sky"
	if is_dock(world, cell):
		return "That is there already"
	if world.get_tile(cell) != world.T.WATER:
		return "A dock goes on the water"
	var at: Vector2 = world.cell_to_world(cell)
	if world.heights.is_cliff(cell) or world.landmarks.blocks(cell) or world.seabed.blocks(at):
		return "Something is in the way"
	if not world.boats.near(at, BOAT_ROOM).is_empty():
		return "A boat lies there"
	for step: Vector2i in world.DIRS4:
		if also.has(cell + step) or is_dock(world, cell + step) or (world.heights.at(cell + step) == 0 and world.is_open(cell + step)):
			return ""
	return "Begin at the shore, or at another dock"


## Why something can't stand on the boards, or "".
static func holds(id: String) -> String:
	if Building.is_cover(id):
		return "The boards of the dock are floor enough"
	return "A dock can't carry that" if id in TOO_HEAVY or Storeys.is_stairs(id) else ""


## Where its picture is in docks.png: the sides where it goes on, and one of four looks.
static func picture(world: Node2D, cell: Vector2i) -> Vector2i:
	var mask := 0
	for i in 4:
		var next: Vector2i = cell + world.DIRS4[i]
		if is_dock(world, next) or world.get_tile(next) != world.T.WATER:
			mask |= 1 << i
	return Vector2i(mask, posmod(cell.x, 2) + 2 * posmod(cell.y, 2))
