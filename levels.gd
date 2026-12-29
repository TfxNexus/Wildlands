class_name Levels
extends RefCounted
## The level of a place (2.5, D-089): 0 is the surface, -1 the caves right below it. Hills
## are part of the surface (heights.gd).
## A cell carries its level inside it: cave cells are stored DEPTH rows further on, so a
## dictionary of cells never mixes two levels up. Positions on screen are the real ones and
## the same on every level: `world.level` says which level the player and all that moves is
## on, and world.world_to_cell() and world.cell_to_world() convert between the two.
## Save files hold the real [x, y, level].

const DEPTH := 32768
const EDGE := 16384    # every row from here on is a cave


static func of(cell: Vector2i) -> int:
	return -1 if cell.y >= EDGE else 0


## The place itself, without its level.
static func flat(cell: Vector2i) -> Vector2i:
	return cell - Vector2i(0, DEPTH) if cell.y >= EDGE else cell


## The cell on another level, straight above or below.
static func on(cell: Vector2i, level: int) -> Vector2i:
	return flat(cell) - Vector2i(0, DEPTH * level)


static func to_row(cell: Vector2i) -> Array:
	var at := flat(cell)
	return [at.x, at.y, of(cell)]


static func from_row(row: Array) -> Vector2i:
	return on(Vector2i(int(row[0]), int(row[1])), clampi(int(row[2]), -1, 0))


static func is_cave(cell: Vector2i) -> bool:
	return of(cell) < 0
