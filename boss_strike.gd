class_name BossStrike
extends Node2D
## A ring on the ground where a boss will hit (3.3, D-160). It fills up, and when it is full
## something lands there: step out of it in time. Gone when its boss is.

const SHEET := preload("res://assets/art/boss_things.png")   # tools/draw_boss_things.py
const CELL := 48
const ROWS := {"icicle": 0, "boulder": 1, "mound": 2}
const FALLS := 0.35         # of its time: then the thing comes down
const FROM := 110.0         # px above the ground
const FADE := 0.4           # seconds it lies there in pieces
const FLAT := Vector2(1.0, 0.8)
const INK := Color(0.1, 0.05, 0.12)

var radius := 20.0
var seconds := 1.0
var colour := Color("ff7a4a")
var thing := ""             # falls out of the air, or ""
var share := 1.0            # of the damage of its boss

var _boss: Boss
var _age := 0.0
var _down := false
var _picture: Sprite2D


func _init(boss: Boss, at: Vector2, wide: float, time: float, shade: Color, falls: String = "") -> void:
	_boss = boss
	position = at
	radius = wide
	seconds = time
	colour = shade
	thing = falls
	z_index = -1


func _ready() -> void:
	if thing == "":
		return
	_picture = Sprite2D.new()
	_picture.texture = SHEET
	_picture.region_enabled = true
	_picture.region_rect = Rect2(0, ROWS[thing] * CELL, CELL, CELL)
	_picture.offset = Vector2(0, -CELL / 4.0)
	_picture.z_index = 2
	_picture.visible = false
	add_child(_picture)


func is_down() -> bool:
	return _down


## Is this spot inside the ring?
func covers(at: Vector2) -> bool:
	return ((at - position) / FLAT).length() <= radius


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if not is_instance_valid(_boss) or _boss.is_queued_for_deletion() or (_boss.is_dying() and not _down):
		queue_free()
		return
	_age += delta
	if not _down and _age >= seconds:
		_land()
	if _down and _age >= seconds + FADE:
		queue_free()
	if _picture != null:
		var left := clampf((seconds - _age) / (seconds * FALLS), 0.0, 1.0)
		_picture.visible = left < 1.0
		_picture.position.y = roundf(-FROM * left * left)
		_picture.region_rect.position.x = float(0 if not _down else 1 + mini(2, int((_age - seconds) / FADE * 3.0))) * CELL
		_picture.modulate.a = 1.0 if not _down else 1.0 - clampf((_age - seconds - FADE * 0.5) / (FADE * 0.5), 0.0, 1.0)
	queue_redraw()


func _land() -> void:
	_down = true
	_boss.strike_lands(self)


func _draw() -> void:
	if _down:
		var t := clampf((_age - seconds) / FADE, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, FLAT)
		draw_arc(Vector2.ZERO, radius * (0.8 + 0.3 * t), 0.0, TAU, 40, Color(colour.lightened(0.4), 0.8 * (1.0 - t)), 3.0)
		return
	var full := clampf(_age / seconds, 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, FLAT)
	draw_circle(Vector2.ZERO, radius, Color(INK, 0.28))
	draw_circle(Vector2.ZERO, radius * full, Color(colour, 0.35))
	draw_arc(Vector2.ZERO, radius + 1.0, 0.0, TAU, 40, Color(INK, 0.7), 3.0)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, colour, 1.5)
