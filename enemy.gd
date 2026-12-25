class_name Enemy
extends Node2D
## A night slime. Chases the player, hurts on contact, keeps away from campfires.
## The world (parent) provides is_open_to_creatures(), in_safe_zone() and `player`.

signal touched_player(amount: float)
signal died

const SHEET_PATH := "res://assets/art/enemy.png"
const FRAME := 16
const SPEED := 28.0              # the player walks at 80
const DAMAGE := 10.0             # on day 1; see Difficulty
const HIT_COOLDOWN := 1.0
const AGGRO_RANGE := 220.0
const CONTACT_RANGE := 11.0
const KNOCKBACK := 8.0
const ANIM_SECONDS := 0.11
const HOP_FRAMES: Array[int] = [0, 0, 0, 1, 2, 3, 3, 4, 5]  # columns of enemy.png: rest, crouch, leap, fall, splat
const STUCK_CHECK_SECONDS := 1.0  # every second, check whether a wall is holding us
const STUCK_MOVE_MIN := 3.0       # moved less than this (px) while blocked = stuck
const STUCK_DETOUR_SECONDS := 1.2
const STUCK_LIMIT := 5            # this many stuck checks in a row: give up and despawn

var hp := 3              # the spawner sets these from the difficulty level
var damage := DAMAGE
var max_hp := 0

var _world
var _sprite := Sprite2D.new()
var _anim_time := 0.0
var _hit_cd := 0.0
var _dying := false
var _wall_hit := false
var _check_timer := 0.0
var _last_pos := Vector2.ZERO
var _stuck := 0
var _detour_dir := Vector2.ZERO
var _detour_time := 0.0


func setup(world) -> void:
	_world = world


func _ready() -> void:
	_sprite.texture = load(SHEET_PATH)
	_sprite.region_enabled = true
	_sprite.region_rect = Rect2(0, 0, FRAME, FRAME)
	_sprite.offset = Vector2(0, -6)  # origin = feet, same convention as the world objects
	add_child(_sprite)
	_last_pos = global_position
	_anim_time = randf() * ANIM_SECONDS * HOP_FRAMES.size()  # slimes don't hop in step


func is_dying() -> bool:
	return _dying


func _physics_process(delta: float) -> void:
	if _dying:
		return
	if _world.in_safe_zone(global_position):
		despawn()  # a campfire was placed on top of us: the slime flees
		return
	_hit_cd = maxf(0.0, _hit_cd - delta)
	_animate(delta)
	var player: Node2D = _world.player
	var to_player: Vector2 = player.global_position - global_position
	var dist := to_player.length()
	var dir := Vector2.ZERO
	if _detour_time > 0.0:
		_detour_time -= delta
		dir = _detour_dir
	elif not player.dead and dist <= AGGRO_RANGE and dist > CONTACT_RANGE * 0.6:
		dir = to_player / dist
	if dir != Vector2.ZERO:
		_move(dir * SPEED * delta)
	if not player.dead and dist <= CONTACT_RANGE and _hit_cd <= 0.0:
		_hit_cd = HIT_COOLDOWN
		touched_player.emit(damage)
	_check_stuck(delta, dir != Vector2.ZERO)


## Moves one axis at a time (so it slides along walls). Walls count as "stuck",
## campfire safe zones just stop the slime at the edge.
func _move(step: Vector2) -> void:
	for axis in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		if axis == Vector2.ZERO:
			continue
		var target: Vector2 = global_position + axis
		if not _world.is_open_to_creatures(target):
			_wall_hit = true
		elif not _world.in_safe_zone(target):
			global_position = target


func _check_stuck(delta: float, wanted_to_move: bool) -> void:
	_check_timer += delta
	if _check_timer < STUCK_CHECK_SECONDS:
		return
	_check_timer = 0.0
	var moved := global_position.distance_to(_last_pos)
	_last_pos = global_position
	if _wall_hit and wanted_to_move and moved < STUCK_MOVE_MIN:
		_stuck += 1
		if _stuck >= STUCK_LIMIT:
			despawn()
			return
		_detour_dir = Vector2.from_angle(randf() * TAU)  # wander off in a random direction
		_detour_time = STUCK_DETOUR_SECONDS
	else:
		_stuck = 0
	_wall_hit = false


func _animate(delta: float) -> void:
	_anim_time += delta
	var frame := HOP_FRAMES[int(_anim_time / ANIM_SECONDS) % HOP_FRAMES.size()]
	_sprite.region_rect = Rect2(frame * FRAME, 0, FRAME, FRAME)


## Health bar above the head.
func _draw() -> void:
	max_hp = maxi(max_hp, hp)
	draw_rect(Rect2(-8, -18, 16, 4), Color(0.07, 0.04, 0.12, 0.9))
	draw_rect(Rect2(-7, -17, 14.0 * clampf(float(hp) / maxi(max_hp, 1), 0.0, 1.0), 2), Color("ff5466"))


## Takes damage and is pushed away from `push` (a direction). Dies at 0 hp.
func hurt(amount: int, push: Vector2) -> void:
	if _dying:
		return
	max_hp = maxi(max_hp, hp)
	hp -= amount
	queue_redraw()
	var shove := push.normalized() * KNOCKBACK
	if _world.is_open_to_creatures(global_position + shove):
		global_position += shove
	_sprite.modulate = Color(2, 2, 2)
	create_tween().tween_property(_sprite, "modulate", Color.WHITE, 0.15)
	if hp <= 0:
		_dying = true
		died.emit()
		_fade(0.2)


## Fades out and disappears (used at dawn and when the slime is hopelessly stuck).
func despawn() -> void:
	if _dying:
		return
	_dying = true
	_fade(1.0)


func _fade(seconds: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, seconds)
	tw.tween_callback(queue_free)
