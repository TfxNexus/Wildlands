class_name Lightning
extends Node2D
## One flash of lightning (weather.gd): a ring of light on the ground, and a moment later it
## strikes there. It hurts you and every creature in the ring.

const FADE := 0.45
const HIGH := 230.0
const FLAT := Vector2(1.0, 0.8)
const GLOW := Color("bfe2ff")

var radius := 20.0
var seconds := 1.1

var _world: Node2D
var _age := 0.0
var _down := false
var _path := PackedVector2Array()
var _branch := PackedVector2Array()
var _light: PointLight2D


func _init(world: Node2D, at: Vector2) -> void:
	_world = world
	position = at
	var rules: Dictionary = Weather.data()["lightning"]
	radius = float(rules["radius"])
	seconds = float(rules["warning"])
	z_index = -1


func _physics_process(delta: float) -> void:
	advance(delta)


func covers(at: Vector2) -> bool:
	return ((at - position) / FLAT).length() <= radius


func advance(delta: float) -> void:
	_age += delta
	if not _down and _age >= seconds:
		_strike()
	if _down:
		_light.energy = 2.2 * clampf(1.0 - (_age - seconds) / FADE, 0.0, 1.0) * (0.4 if GameSettings.flashes else 1.0)
		if _age >= seconds + FADE:
			queue_free()
	queue_redraw()


func _strike() -> void:
	_down = true
	z_index = 10
	var at := Vector2.ZERO
	while at.y > -HIGH:
		_path.append(at.round())
		at += Vector2(randf_range(-11, 11), -randf_range(9, 20))
	var from: int = _path.size() / 2
	at = _path[from]
	for i in 4:
		_branch.append(at.round())
		at += Vector2(randf_range(5, 13), randf_range(4, 12))
	_light = _world.lights.make_light(150.0, 2.2, GLOW)
	add_child(_light)
	_world.audio.play("thunder", randf_range(0.85, 1.1))
	_world.impacts.shake(Impacts.HURT_SHAKE)
	var rules: Dictionary = Weather.data()["lightning"]
	if covers(_world.player.position) and _world.level >= 0 and not _world.player.diving and _world.weather.is_outside():
		_world._take_hit(float(rules["damage"]), position)
	for one: Creature in _world.creatures():
		if not one.is_dying() and one.level >= 0 and covers(one.global_position) and _world.weather.is_open(_world.cell_of(one)):
			one.hurt(int(rules["creatures"]), one.global_position - position)


func _draw() -> void:
	if not _down:
		var full := clampf(_age / seconds, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, FLAT)
		draw_circle(Vector2.ZERO, radius * full, Color(GLOW, 0.3))
		draw_arc(Vector2.ZERO, radius + 1.0, 0.0, TAU, 32, Color(0.08, 0.1, 0.25, 0.6), 3.0)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, GLOW, 1.5)
		return
	var left := clampf(1.0 - (_age - seconds) / FADE, 0.0, 1.0)
	for row: Array in [[9.0, Color(0.45, 0.65, 1.0, 0.25 * left)], [4.0, Color(0.7, 0.86, 1.0, 0.7 * left)], [2.0, Color(1, 1, 1, left)]]:
		draw_polyline(_path, row[1], row[0])
		draw_polyline(_branch, row[1], row[0] * 0.5)
	draw_set_transform(Vector2.ZERO, 0.0, FLAT)
	draw_circle(Vector2.ZERO, radius * (1.3 - 0.3 * left), Color(GLOW, 0.35 * left))
