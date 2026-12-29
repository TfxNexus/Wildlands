class_name Slope
extends RefCounted
## One way up a hill that really climbs (D-091): a ridge of ground that runs down from the
## edge, or the stairs or ladder you put on a side. All in px of the world, because it isn't
## made of whole tiles: on the way to a side you also go down the screen by the height of the
## cliff. The top is `origin`, the corner where the crest meets its left or upper side.

const TILE := 16
const CLIFF := 32.0          # px of screen that one level is high
const STEP := 0.5            # of a level: how high a side you can step over
const RIDGE_WIDTH := 3       # tiles
## Tiles from the crest to the foot, as you see them. To the north the ridge hides itself.
const RIDGE_LONG := {Vector2i.DOWN: 4, Vector2i.RIGHT: 4, Vector2i.LEFT: 4, Vector2i.UP: 2}
## How fast you go up and down. The far side is foreshortened: a step looks shorter there.
const UP := {Vector2i.DOWN: 0.66, Vector2i.RIGHT: 0.66, Vector2i.LEFT: 0.66, Vector2i.UP: 0.45}
const DOWN := {Vector2i.DOWN: 1.2, Vector2i.RIGHT: 1.05, Vector2i.LEFT: 1.05, Vector2i.UP: 0.6}

var way: Vector2i            # down
var origin: Vector2
var width: float
var run: float
var sink: float              # px down the screen from the crest to the foot, beside the run
var level: int               # of its foot
var creatures := true
var climb := Vector2i.MAX    # the cell of the stairs or ladder, if it was built
var cells: Rect2i            # everything it covers


## A natural one. `start` is the first tile on the edge: the left or upper one, and for a
## southern side in the lowest row of the rock.
static func ridge(start: Vector2i, down: Vector2i, foot_level: int) -> Slope:
	var made := Slope.new()
	made._shape(start, down, RIDGE_WIDTH, RIDGE_LONG[down])
	made.level = foot_level
	return made


## Stairs (two tiles long) or a ladder (one) on the eastern or western edge tile `edge`.
static func built(edge: Vector2i, down: Vector2i, foot_level: int, for_creatures: bool) -> Slope:
	var made := Slope.new()
	made._shape(edge, down, 1, 2 if for_creatures else 1)
	made.level = foot_level
	made.creatures = for_creatures
	made.climb = edge
	return made


## What it would cover.
static func area(start: Vector2i, down: Vector2i, wide: int, long: int) -> Rect2i:
	match down:
		Vector2i.DOWN: return Rect2i(start + Vector2i.UP, Vector2i(wide, long))
		Vector2i.UP: return Rect2i(start + Vector2i.UP * long, Vector2i(wide, long))
		Vector2i.RIGHT: return Rect2i(start + Vector2i.RIGHT, Vector2i(long, wide + 2))
	return Rect2i(start + Vector2i.LEFT * long, Vector2i(long, wide + 2))


func _shape(start: Vector2i, down: Vector2i, wide: int, long: int) -> void:
	way = down
	cells = area(start, down, wide, long)
	origin = Vector2(cells.position * TILE)
	if down == Vector2i.LEFT:
		origin.x += long * TILE
	elif down == Vector2i.UP:
		origin.y += long * TILE
	width = wide * TILE
	run = long * TILE
	sink = CLIFF if down.x != 0 else 0.0


## 0 at the crest, 1 at the foot; less or more beyond them.
func along(at: Vector2) -> float:
	return (at - origin).dot(Vector2(way)) / run


## px from its left or upper side.
func across(at: Vector2) -> float:
	return at.y - origin.y - sink * clampf(along(at), 0.0, 1.0) if way.x != 0 else at.x - origin.x


func holds(at: Vector2) -> bool:
	var done := along(at)
	if done < 0.0 or done > 1.0:
		return false
	var side := across(at)
	return side >= 0.0 and side <= width


## The rock under a ridge to the side, or the frame of stairs.
func is_wall(at: Vector2) -> bool:
	var done := along(at)
	return way.x != 0 and done >= 0.0 and done <= 1.0 and across(at) > width and at.y < origin.y + width + sink


## How high you are there, between the two levels.
func height(at: Vector2) -> float:
	return level + 1.0 - clampf(along(at), 0.0, 1.0)


## True where its side is so low that you just step over it.
func is_low(at: Vector2) -> bool:
	return climb == Vector2i.MAX and height(at) - level <= STEP


func pace(dir: Vector2) -> float:
	var down := dir.dot(Vector2(way))
	return DOWN[way] if down > 0.3 else UP[way] if down < -0.3 else 1.0
