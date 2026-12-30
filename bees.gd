class_name Bees
extends Node2D
## Bees around a hive by day (2.9). Only a picture: they come and go in loops of their own.

const GOLD := Color("f8b82c")
const DARK := Color("3a2418")
const WING := Color(1, 1, 1, 0.75)
const MANY := 5

var _clock: DayNight
var _time := randf() * 20.0


func _init(clock: DayNight) -> void:
	_clock = clock


func _process(delta: float) -> void:
	visible = not _clock.is_night()
	if visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	for i in MANY:
		var t := _time * (0.55 + i * 0.07) + i * 1.7
		var out := 9.0 + 13.0 * (0.5 + 0.5 * sin(t * 0.63 + i))
		var at := Vector2(cos(t * 1.3) * out, -13.0 + sin(t * 2.1 + i) * 7.0).round()
		var ahead := 1.0 if sin(t * 1.3) < 0.0 else -1.0
		draw_rect(Rect2(at, Vector2(2, 2)), GOLD)
		draw_rect(Rect2(at + Vector2(-ahead if ahead > 0.0 else 2.0, 0), Vector2(1, 2)), DARK)
		if int(_time * 18.0 + i) % 2 == 0:
			draw_rect(Rect2(at + Vector2(0, -1), Vector2(2, 1)), WING)
