class_name Levels
extends RefCounted
## The level of a place (2.5, D-089): 0 is the surface, -1 the caves right below it, -2 the
## Deeps below those (D-116) and -3 the Core (D-165). -4 holds the dungeons (D-167): it is not really
## below the Core, as their entrances lie anywhere, but there they are in nobody's way. Hills
## are part of the surface (heights.gd). 1 to 3 are the insides of hills (D-097): on level 1
## you walk on ground of height 0, on level 2 of height 1, and so on. There only the cells
## under a higher top are places of their own; any other is the surface: Heights.real().
## The deck of a bridge is such a place too, above lower ground (D-098, Heights.decks).
## A cell carries its level inside it: cave cells are stored DEPTH rows further on and those
## inside hills DEPTH rows back, so a dictionary of cells never mixes two levels up. Positions on screen are the real ones and
## the same on every level: `world.level` says which level the player and all that moves is
## on, and world.world_to_cell() and world.cell_to_world() convert between the two.
## Save files hold the real [x, y, level].

const DEPTH := 32768
const EDGE := 16384    # every row from here on is a cave, and before -EDGE inside a hill
const CAVES := -1
const DEEPS := -2
const CORE := -3
const DUNGEONS := -4
const LOWEST := -4
const HIGHEST := 4     # one above Heights.TOP: a bridge between two peaks


static func of(cell: Vector2i) -> int:
	var level := -((cell.y + EDGE) >> 15)
	return level if level <= HIGHEST else 0   # far beyond any level: GameState.NO_BED


## The place itself, without its level.
static func flat(cell: Vector2i) -> Vector2i:
	return cell + Vector2i(0, DEPTH * of(cell))


## The cell on another level, straight above or below.
static func on(cell: Vector2i, level: int) -> Vector2i:
	return flat(cell) - Vector2i(0, DEPTH * level)


static func to_row(cell: Vector2i) -> Array:
	var at := flat(cell)
	return [at.x, at.y, of(cell)]


static func from_row(row: Array) -> Vector2i:
	return on(Vector2i(int(row[0]), int(row[1])), clampi(int(row[2]), LOWEST, HIGHEST))


## Under the ground: in the caves, the Deeps or the Core.
static func is_cave(cell: Vector2i) -> bool:
	return cell.y >= EDGE


## Below the caves: in the Deeps or the Core.
static func is_deep(cell: Vector2i) -> bool:
	return cell.y >= EDGE + DEPTH


## In the Core, or in a dungeon: ask is_dungeon() first where that matters.
static func is_core(cell: Vector2i) -> bool:
	return cell.y >= EDGE + DEPTH * 2


static func is_dungeon(cell: Vector2i) -> bool:
	return cell.y >= EDGE + DEPTH * 3


## Which of the maps a place is on: the surface with its hills (0), the caves, the Deeps, the Core or the dungeons.
static func layer(cell: Vector2i) -> int:
	return mini(of(cell), 0)


## Inside a hill, or the surface as seen from there.
static func is_inside(cell: Vector2i) -> bool:
	return cell.y < -EDGE and cell.y >= -EDGE - DEPTH * HIGHEST
