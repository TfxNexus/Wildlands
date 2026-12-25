class_name Animal
extends Node2D
## A wild creature. Stats come from data/creatures.json: rabbits flee, the others
## attack if you come close. The world (parent) provides is_open_to_creatures(), in_safe_zone() and `player`.

signal killed
signal touched_player(amount: float)

const SHEET_PATH := "res://assets/art/animals.png"       # the rabbit
const OTHERS_PATH := "res://assets/art/creatures.png"    # one row per other creature
const FRAME := 16
const SCARED_SECONDS := 2.0   # keeps running this long after being startled
const HOP_SECONDS := 0.11     # per frame while moving
const HOP_FRAMES: Array[int] = [2, 3, 4, 5]  # columns of animals.png: crouch, leap, top, land
const WALK_FRAMES: Array[int] = [2, 0, 3, 0] # columns of creatures.png
const TWITCH_EVERY := 2.6     # an ear twitch or look while still
const TWITCH_SECONDS := 0.18
const CONTACT_RANGE := 11.0
const HIT_COOLDOWN := 1.2

var def: Dictionary
var hp := 1

var _world
var _sprite := Sprite2D.new()
var _dir := Vector2.ZERO
var _think := 0.0
var _scared := 0.0
var _anim := 0.0
var _hit_cd := 0.0
var _row := 0


func setup(world, creature: Dictionary) -> void:
	_world = world
	def = creature
	hp = int(def["hp"])


func _ready() -> void:
	_sprite.texture = load(OTHERS_PATH if def.has("row") else SHEET_PATH)
	_row = int(def.get("row", 0))
	_sprite.region_enabled = true
	_sprite.region_rect = Rect2(0, _row * FRAME, FRAME, FRAME)
	_sprite.offset = Vector2(0, -6)  # origin = feet
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	if hp <= 0:
		return
	var player: Node2D = _world.player
	var to_player: Vector2 = player.global_position - global_position
	var near := to_player.length() < float(def["range"])
	var hunts: bool = def["behaviour"] == "chase" and not player.dead and not _world.in_safe_zone(player.global_position)
	_hit_cd = maxf(0.0, _hit_cd - delta)
	_think -= delta
	var speed := float(def["wander"])
	if def["behaviour"] == "flee" and near:
		_scared = SCARED_SECONDS
	if _scared > 0.0 and def["behaviour"] == "flee":
		_scared -= delta
		speed = float(def["speed"])
		if _think <= 0.0:
			_think = 0.3
			_dir = (-to_player).normalized().rotated(randf_range(-0.7, 0.7))
	elif hunts and (near or _scared > 0.0):
		_scared -= delta
		speed = float(def["speed"])
		_dir = to_player.normalized() if to_player.length() > CONTACT_RANGE * 0.6 else Vector2.ZERO
		if to_player.length() <= CONTACT_RANGE and _hit_cd <= 0.0:
			_hit_cd = HIT_COOLDOWN
			touched_player.emit(float(def["damage"]))
	elif _think <= 0.0:
		_think = randf_range(0.8, 2.0)
		_dir = Vector2.ZERO if randf() < 0.5 else Vector2.from_angle(randf() * TAU)
	_move(_dir * speed * delta)
	_animate(delta)


func _animate(delta: float) -> void:
	_anim += delta
	var frame := 0
	if _dir != Vector2.ZERO:
		var walk := WALK_FRAMES if def.has("row") else HOP_FRAMES
		frame = walk[int(_anim / HOP_SECONDS) % walk.size()]
	elif fmod(_anim, TWITCH_EVERY) < TWITCH_SECONDS:
		frame = 1
	_sprite.region_rect = Rect2(frame * FRAME, _row * FRAME, FRAME, FRAME)
	if _dir.x != 0.0:
		_sprite.flip_h = _dir.x < 0.0


func _move(step: Vector2) -> void:
	for axis in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		var target: Vector2 = global_position + axis
		if _world.is_open_to_creatures(target) and not (def["behaviour"] == "chase" and _world.in_safe_zone(target)):
			global_position = target


## Health bar: always on hunters, on harmless animals once hurt.
func _draw() -> void:
	var full := int(def["hp"])
	if def["behaviour"] != "chase" and hp >= full:
		return
	draw_rect(Rect2(-8, -18, 16, 4), Color(0.07, 0.04, 0.12, 0.9))
	draw_rect(Rect2(-7, -17, 14.0 * clampf(float(hp) / full, 0.0, 1.0), 2), Color("ff5466"))


func hurt(amount: int) -> void:
	if hp <= 0:
		return
	hp -= amount
	queue_redraw()
	_scared = SCARED_SECONDS
	_think = 0.0
	_sprite.modulate = Color(2, 2, 2)
	create_tween().tween_property(_sprite, "modulate", Color.WHITE, 0.15)
	if hp <= 0:
		killed.emit()
		queue_free()
