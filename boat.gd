class_name Boat
extends Node2D
## How the raft looks under the player: which way it points, the paddle, the bob and
## the wake. The player owns it and does the moving.
## Add this node before the character's sprite and `paddle` after it.

const SHEET_PATH := "res://assets/art/raft.png"
const SAIL_PATH := "res://assets/art/sail.png"
const SAIL_CELL := Vector2i(32, 48)   # going down, up, right; the mast stands 4 px above the lower edge
const CELL := 32                 # raft.png: columns raft, 4 strokes, stowed paddle
const STROKE_COLUMN := 1         # first of the paddling frames
const STROKE_FRAMES := 4
const STOWED_COLUMN := 5
const STROKE_FPS := 6.0
const BOB_SECONDS := 1.6         # one rise and fall
const BOB_PX := 1.0
const OFFSET := Vector2(0, 2)    # the deck, relative to the player


## Foam left on the water behind the raft. It stays where it was made.
class Wake extends Node2D:
	const LIFE := 0.7
	const EVERY := 0.035
	var _marks: Array[Dictionary] = []
	var _wait := 0.0

	func _init() -> void:
		top_level = true           # world coordinates: the foam doesn't follow the raft
		z_as_relative = false
		z_index = -1               # over the water, under the raft

	func leave(at: Vector2, heading: Vector2, delta: float) -> void:
		_wait -= delta
		if _wait <= 0.0:
			_wait = EVERY
			_marks.append({"at": at, "across": heading.orthogonal(), "age": 0.0})

	func clear() -> void:
		_marks.clear()
		queue_redraw()

	func _process(delta: float) -> void:
		if _marks.is_empty():
			return
		for mark in _marks:
			mark["age"] += delta
		while not _marks.is_empty() and float(_marks[0]["age"]) >= LIFE:
			_marks.pop_front()
		queue_redraw()

	func _draw() -> void:
		for mark in _marks:
			var age: float = float(mark["age"]) / LIFE
			var at: Vector2 = mark["at"]
			var across: Vector2 = mark["across"]
			var foam := Color(0.95, 0.98, 1.0, 0.85 * (1.0 - age))
			for side: float in [-1.0, 1.0]:  # spreads into a V
				var p := (at + across * side * (5.0 + age * 12.0)).round()
				draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), foam)


## Which way the bow points (one of the 4 cardinal directions).
var heading := Vector2i(0, 1)
var paddling := false
var has_sail := false
## The paddle is drawn over the character, so the player adds it after its sprite.
var paddle := Sprite2D.new()
var _hull := Sprite2D.new()
var _sail := Sprite2D.new()   # behind the character
var _wake := Wake.new()
var _time := 0.0
var _stroke := 0.0


func _init() -> void:
	for part: Sprite2D in [_hull, paddle]:
		part.texture = load(SHEET_PATH)
		part.region_enabled = true
		part.position = OFFSET
	add_child(_wake)
	add_child(_hull)
	_sail.texture = load(SAIL_PATH)
	_sail.region_enabled = true
	_sail.offset = Vector2(0, 4 - SAIL_CELL.y / 2.0)
	add_child(_sail)
	visible = false
	paddle.visible = false
	_show(0.0)


## A raft on its own, with no one paddling (used when sailing from an old island).
static func still_sprite(toward: Vector2i) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(SHEET_PATH)
	sprite.region_enabled = true
	sprite.region_rect = Rect2(0, _row(toward) * CELL, CELL, CELL)
	sprite.flip_h = toward.x < 0
	return sprite


## Called when boarding or leaving. `toward` is the way the player faces.
func set_aboard(on: bool, toward: Vector2i) -> void:
	visible = on
	paddle.visible = on
	heading = toward
	paddling = false
	_wake.clear()
	_show(0.0)


## One frame aboard. `input` is the steering, `moved` whether the raft got anywhere.
## Returns how far down the raft has bobbed, so the character can ride with it.
func advance(input: Vector2, moved: bool, delta: float) -> float:
	_time += delta
	paddling = input != Vector2.ZERO
	if paddling:
		_stroke += delta * STROKE_FPS
		if absf(input.x) > absf(input.y):
			heading = Vector2i(int(signf(input.x)), 0)
		else:
			heading = Vector2i(0, int(signf(input.y)))
	else:
		_stroke = 0.0
	var bob := BOB_PX if fmod(_time, BOB_SECONDS) > BOB_SECONDS * 0.5 else 0.0
	_show(bob)
	if moved:
		var stern := global_position + OFFSET - Vector2(heading) * 13.0
		_wake.leave(stern, Vector2(heading), delta)
	return bob


static func _row(toward: Vector2i) -> int:
	if toward.x != 0:
		return 2
	return 1 if toward.y < 0 else 0


func _show(bob: float) -> void:
	var column := STROKE_COLUMN + int(_stroke) % STROKE_FRAMES if paddling else STOWED_COLUMN
	var row := _row(heading)
	_hull.region_rect = Rect2(0, row * CELL, CELL, CELL)
	paddle.region_rect = Rect2(column * CELL, row * CELL, CELL, CELL)
	_sail.visible = has_sail
	_sail.region_rect = Rect2(row * SAIL_CELL.x, 0, SAIL_CELL.x, SAIL_CELL.y)
	_sail.flip_h = heading.x < 0
	_sail.position = OFFSET + Vector2(heading.x * 8, bob + (2 if row == 2 else -4))
	for part: Sprite2D in [_hull, paddle]:
		part.flip_h = heading.x < 0
		part.position = OFFSET + Vector2(0, bob)
