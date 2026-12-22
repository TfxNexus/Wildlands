class_name Fishing
extends Node
## One cast at a time: wait a few seconds, then maybe catch something.
## The world cancels it if the player moves or turns away.

signal finished(caught: bool)

const MIN_WAIT := 1.5
const MAX_WAIT := 3.5

var catch_chance := 0.7  # a variable so the tests can force a catch
var active := false
var cell := Vector2i.ZERO
var position := Vector2.ZERO  # where the player stood when casting

var _time_left := 0.0


func start(water_cell: Vector2i, from: Vector2) -> void:
	active = true
	cell = water_cell
	position = from
	_time_left = randf_range(MIN_WAIT, MAX_WAIT)


func cancel() -> void:
	active = false


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if not active:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		active = false
		finished.emit(randf() < catch_chance)
