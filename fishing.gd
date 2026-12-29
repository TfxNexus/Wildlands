class_name Fishing
extends Node
## One cast at a time: wait a few seconds, then maybe catch something.
## The world cancels it if the player moves or turns away.

signal finished(caught: bool)

const MIN_WAIT := 1.5
const MAX_WAIT := 3.5
const CAST_SECONDS := 0.4   # the float flying out; counts as part of the wait
const BOBBER_PATH := "res://assets/art/bobber.png"

var catch_chance := 0.7  # a variable so the tests can force a catch
var active := false
var cell := Vector2i.ZERO
var position := Vector2.ZERO  # where the player stood when casting

var _time_left := 0.0
var _age := 0.0
var _bobber := Sprite2D.new()


func _ready() -> void:
	_bobber.texture = load(BOBBER_PATH)
	_bobber.z_index = 1
	_bobber.visible = false
	add_child(_bobber)


func start(water_cell: Vector2i, from: Vector2) -> void:
	active = true
	cell = water_cell
	position = from
	_time_left = randf_range(MIN_WAIT, MAX_WAIT)
	_bobber.position = (Vector2(Levels.flat(water_cell)) + Vector2(0.5, 0.5)) * TileArt.TILE
	_bobber.visible = true
	_age = 0.0
	_fly()


## How far through the cast, 0 to 1.
func cast_share() -> float:
	return minf(1.0, _age / CAST_SECONDS)


## Where the float is drawn right now.
func bobber_point() -> Vector2:
	return _bobber.position + _bobber.offset


## Arcs out from the player, then bobs on the waves.
func _fly() -> void:
	var share := cast_share()
	if share >= 1.0:
		_bobber.offset = Vector2(0, roundf(sin(_time_left * 5.0)))
		return
	_bobber.offset = (position - _bobber.position) * (1.0 - share) + Vector2(0, -14.0 * sin(share * PI))


func cancel() -> void:
	active = false
	_bobber.visible = false


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if not active:
		return
	_time_left -= delta
	_age += delta
	_fly()
	if _time_left <= 0.0:
		cancel()
		finished.emit(randf() < catch_chance)
