class_name Animal
extends Node2D
## A rabbit: hops around, runs from the player, drops meat when hunted.
## The world (parent) provides is_walkable() and `player`.

signal killed

const SHEET_PATH := "res://assets/art/animals.png"
const FRAME := 16
const MAX_HP := 2
const WANDER_SPEED := 18.0
const FLEE_SPEED := 58.0      # the player walks at 80, so it can be caught
const FLEE_RANGE := 48.0
const SCARED_SECONDS := 2.0   # keeps running this long after being startled
const HOP_SECONDS := 0.11    # per frame while wandering
const HOP_FRAMES: Array[int] = [2, 3, 4, 5]  # columns of animals.png: crouch, leap, top, land
const TWITCH_EVERY := 2.6     # an ear twitch while sitting
const TWITCH_SECONDS := 0.18

var hp := MAX_HP

var _world
var _sprite := Sprite2D.new()
var _dir := Vector2.ZERO
var _think := 0.0
var _scared := 0.0
var _anim := 0.0


func setup(world) -> void:
	_world = world


func _ready() -> void:
	_sprite.texture = load(SHEET_PATH)
	_sprite.region_enabled = true
	_sprite.region_rect = Rect2(0, 0, FRAME, FRAME)
	_sprite.offset = Vector2(0, -6)  # origin = feet
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	if hp <= 0:
		return
	var away: Vector2 = global_position - _world.player.global_position
	if away.length() < FLEE_RANGE:
		_scared = SCARED_SECONDS
	_think -= delta
	var speed := WANDER_SPEED
	if _scared > 0.0:
		_scared -= delta
		speed = FLEE_SPEED
		if _think <= 0.0:
			_think = 0.3
			_dir = away.normalized().rotated(randf_range(-0.7, 0.7))
	elif _think <= 0.0:
		_think = randf_range(0.8, 2.0)
		_dir = Vector2.ZERO if randf() < 0.5 else Vector2.from_angle(randf() * TAU)
	_move(_dir * speed * delta)
	_anim += delta * (speed / WANDER_SPEED if _scared > 0.0 and _dir != Vector2.ZERO else 1.0) ** 0.5
	var frame := 0
	if _dir != Vector2.ZERO:
		frame = HOP_FRAMES[int(_anim / HOP_SECONDS) % HOP_FRAMES.size()]
	elif fmod(_anim, TWITCH_EVERY) < TWITCH_SECONDS:
		frame = 1
	_sprite.region_rect = Rect2(frame * FRAME, 0, FRAME, FRAME)
	if _dir.x != 0.0:
		_sprite.flip_h = _dir.x < 0.0


func _move(step: Vector2) -> void:
	for axis in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		if _world.is_walkable(global_position + axis):
			global_position += axis


func hurt(amount: int) -> void:
	if hp <= 0:
		return
	hp -= amount
	_scared = SCARED_SECONDS
	_think = 0.0
	_sprite.modulate = Color(2, 2, 2)
	create_tween().tween_property(_sprite, "modulate", Color.WHITE, 0.15)
	if hp <= 0:
		killed.emit()
		queue_free()
