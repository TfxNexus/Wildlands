class_name Player
extends Node2D

signal interacted
signal ate
signal placed
signal attacked

const SPEED := 80.0
const SHEET_PATH := "res://assets/art/player.png"
const FRAME := 16
const ATTACK_COOLDOWN := 0.4
const SWIPE_SECONDS := 0.12


## Short white arc shown in front of the player when attacking.
class Swipe extends Node2D:
	var angle := 0.0

	func _draw() -> void:
		draw_arc(Vector2.ZERO, 9.0, angle - 0.9, angle + 0.9, 8, Color(0, 0, 0, 0.5), 3.0)
		draw_arc(Vector2.ZERO, 9.0, angle - 0.9, angle + 0.9, 8, Color(1, 1, 1, 0.95), 1.0)


## Direction the player is facing (one of the 4 cardinal directions).
var facing := Vector2i(0, 1)
var dead := false
## True while a menu is open: no movement or actions.
var locked := false

var _sprite := AnimatedSprite2D.new()
var _swipe := Swipe.new()
var _attack_cd := 0.0
var _swipe_time := 0.0
var _hurt_tween: Tween


func _ready() -> void:
	_setup_input()
	_build_sprite()
	_swipe.visible = false
	_swipe.z_index = 5
	add_child(_swipe)
	var cam := Camera2D.new()
	cam.position_smoothing_enabled = true
	add_child(cam)


func _setup_input() -> void:
	var keys := {
		"move_left": KEY_A, "move_right": KEY_D,
		"move_up": KEY_W, "move_down": KEY_S,
		"interact": KEY_E,
		"eat": KEY_F,
		"place": KEY_Q,
		"craft": KEY_C,
		"attack": KEY_SPACE,
		"restart": KEY_R,
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var ev := InputEventKey.new()
			ev.physical_keycode = keys[action]
			InputMap.action_add_event(action, ev)


func _build_sprite() -> void:
	var tex: Texture2D = load(SHEET_PATH)
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	var dirs := ["down", "up", "side"]
	for row in dirs.size():
		var idle: String = "idle_" + dirs[row]
		frames.add_animation(idle)
		frames.set_animation_loop(idle, true)
		frames.set_animation_speed(idle, 1.0)
		frames.add_frame(idle, _frame(tex, 0, row))
		var walk: String = "walk_" + dirs[row]
		frames.add_animation(walk)
		frames.set_animation_loop(walk, true)
		frames.set_animation_speed(walk, 8.0)
		for col in [1, 0, 3, 0]:
			frames.add_frame(walk, _frame(tex, col, row))
	_sprite.sprite_frames = frames
	_sprite.position = Vector2(0, -4)  # feet land near the node's origin
	add_child(_sprite)
	_sprite.play("idle_down")


func _frame(tex: Texture2D, col: int, row: int) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = tex
	a.region = Rect2(col * FRAME, row * FRAME, FRAME, FRAME)
	return a


func _update_animation(moving: bool) -> void:
	var dir_name := "down"
	if facing.y < 0:
		dir_name = "up"
	elif facing.x != 0:
		dir_name = "side"
	_sprite.flip_h = facing.x < 0
	var anim: String = ("walk_" if moving else "idle_") + dir_name
	if _sprite.animation != anim:
		_sprite.play(anim)


## Called by the world when health reaches zero.
func set_dead() -> void:
	dead = true
	set_physics_process(false)
	_swipe.visible = false
	if _hurt_tween:
		_hurt_tween.kill()
	_sprite.stop()
	_sprite.rotation_degrees = 90
	_sprite.position = Vector2(0, 2)
	_sprite.modulate = Color(0.7, 0.7, 0.75)


func _unhandled_input(event: InputEvent) -> void:
	if dead or locked:
		return
	if event.is_action_pressed("interact"):
		interacted.emit()
	elif event.is_action_pressed("eat"):
		ate.emit()
	elif event.is_action_pressed("place"):
		placed.emit()
	elif event.is_action_pressed("attack"):
		_try_attack()


func _try_attack() -> void:
	if _attack_cd > 0.0:
		return
	_attack_cd = ATTACK_COOLDOWN
	_swipe_time = SWIPE_SECONDS
	_swipe.angle = Vector2(facing).angle()
	_swipe.position = Vector2(facing) * 10.0 + Vector2(0, -4)
	_swipe.visible = true
	_swipe.queue_redraw()
	attacked.emit()


## Red flash when an enemy hits the player.
func flash_hurt() -> void:
	if dead:
		return
	if _hurt_tween:
		_hurt_tween.kill()
	_sprite.modulate = Color(1, 0.35, 0.35)
	_hurt_tween = create_tween()
	_hurt_tween.tween_property(_sprite, "modulate", Color.WHITE, 0.25)


func _physics_process(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	if _swipe_time > 0.0:
		_swipe_time -= delta
		if _swipe_time <= 0.0:
			_swipe.visible = false
	if locked:
		_update_animation(false)
		return
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir != Vector2.ZERO:
		if absf(dir.x) > absf(dir.y):
			facing = Vector2i(int(signf(dir.x)), 0)
		else:
			facing = Vector2i(0, int(signf(dir.y)))
	_update_animation(dir != Vector2.ZERO)
	var step := dir * SPEED * delta
	var world := get_parent()
	if world.is_walkable(global_position + Vector2(step.x, 0)):
		position.x += step.x
	if world.is_walkable(global_position + Vector2(0, step.y)):
		position.y += step.y
