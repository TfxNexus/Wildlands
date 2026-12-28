class_name Player
extends Node2D

signal interacted
signal ate
signal placed
signal attacked
signal healed
signal drank
signal walked(tiles: float)
signal changed_clothes
signal cycled_piece
signal dropped(whole_stack: bool)

const SPEED := 80.0
const SLIP := 6.0         # px: how far off centre you may be and still get through a gap
const BOAT_SPEED := 1.4   # times walking speed
const SHEET_PATH := "res://assets/art/player.png"
const FRAME := 16
const FRAME_HEIGHT := 20
const SPRITE_OFFSET := Vector2(0, -6)  # feet land near the node's origin
const ATTACK_COOLDOWN := 0.4
const SWIPE_SECONDS := 0.12
const SWING_SECONDS := 0.22
const BLINK_SECONDS := 0.1   # one off and on while invulnerable
# columns of player.png
const IDLE_COLUMNS: Array[int] = [0, 0, 0, 1, 1, 1, 0, 0, 0, 1, 1, 2]
const WALK_COLUMNS: Array[int] = [3, 4, 5, 6, 7, 8]
const RAISE_COLUMN := 9
const STRIKE_COLUMN := 10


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
## Below 1 on dangerous ground (see hazards.gd).
var speed_scale := 1.0
## Above 1 while sprinting (see survival.gd).
var sprint_scale := 1.0
## True on the raft: moves over water only (see run_flow.gd).
var boating := false
## Creative mode cheats (creative.gd).
var noclip := false
var cheat_speed := 1.0
## Set by the mouse (hand_controls.gd): overrides the walking direction. Zero = not aiming.
var aim := Vector2i.ZERO
## Public so impacts.gd can shake it.
var camera := Camera2D.new()
## What is in your hand, and whether an action is using your hands (world.gd sets both).
var held_item := ""
var equipment := {}
var hands_busy := false
## True while the shield is up (shield.gd): slower, no sprinting.
var guarding := false
## True while the bow is being drawn (archery.gd): slower, no sprinting.
var drawing := false
var _look := PlayerLook.new()
var _boat := Boat.new()
var _shadow := ContactShadow.new(14, 3.0)
var _sprite := AnimatedSprite2D.new()
var _swipe := Swipe.new()
var _attack_cd := 0.0
var _swipe_time := 0.0
var _swing_time := 0.0  # the arm animation for chopping and attacking
var _hurt_tween: Tween
var _invulnerable := 0.0       # seconds left in which creature hits are ignored (D-042)
var _knock_time := 0.0
var _knock_velocity := Vector2.ZERO


func _ready() -> void:
	_setup_input()
	add_child(_shadow)
	add_child(_boat)  # before the sprite, so the raft is drawn underneath
	_build_sprite()
	add_child(_boat.paddle)  # after it, so the paddle is drawn in front
	_boat.set_aboard(boating, facing)
	_shadow.visible = not boating
	_swipe.visible = false
	_swipe.z_index = 5
	add_child(_swipe)
	camera.position_smoothing_enabled = true
	add_child(camera)


func _setup_input() -> void:
	Keybinds.apply()


func _build_sprite() -> void:
	var tex: Texture2D = _look.sheet
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	var dirs := ["down", "up", "side"]
	for row in dirs.size():
		_add_animation(frames, tex, "idle_" + dirs[row], row, IDLE_COLUMNS, 5.0)
		_add_animation(frames, tex, "walk_" + dirs[row], row, WALK_COLUMNS, 12.0)
		var swing: String = "swing_" + dirs[row]
		frames.add_animation(swing)
		frames.set_animation_loop(swing, false)
		frames.set_animation_speed(swing, 10.0)
		frames.add_frame(swing, _frame(tex, RAISE_COLUMN, row), 0.8)
		frames.add_frame(swing, _frame(tex, STRIKE_COLUMN, row), 1.4)
	_sprite.sprite_frames = frames
	_sprite.position = SPRITE_OFFSET
	add_child(_sprite)
	_sprite.add_child(_look)
	_sprite.play("idle_down")


## The character standing and facing you, for the inventory screen.
func portrait() -> SpriteFrames:
	return _sprite.sprite_frames


func _add_animation(frames: SpriteFrames, tex: Texture2D, anim: String, row: int, columns: Array[int], fps: float) -> void:
	frames.add_animation(anim)
	frames.set_animation_loop(anim, true)
	frames.set_animation_speed(anim, fps)
	for col in columns:
		frames.add_frame(anim, _frame(tex, col, row))


func _frame(tex: Texture2D, col: int, row: int) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = tex
	a.region = Rect2(col * FRAME, row * FRAME_HEIGHT, FRAME, FRAME_HEIGHT)
	return a


func _update_animation(moving: bool) -> void:
	# paddling, you look where the raft goes; otherwise where you face
	var look := _boat.heading if boating and _boat.paddling and _swing_time <= 0.0 else facing
	var dir_name := "down"
	if look.y < 0:
		dir_name = "up"
	elif look.x != 0:
		dir_name = "side"
	_sprite.flip_h = look.x < 0
	var anim: String = ("walk_" if moving else "idle_") + dir_name
	if _swing_time > 0.0:
		anim = "swing_" + dir_name
	if _sprite.animation != anim:
		_sprite.play(anim)


func set_boating(on: bool) -> void:
	boating = on
	_shadow.visible = not on
	_boat.set_aboard(on, facing)
	_sprite.position = SPRITE_OFFSET


## Called by the world when health reaches zero.
func set_dead() -> void:
	dead = true
	set_physics_process(false)
	_invulnerable = 0.0
	_knock_time = 0.0
	_sprite.self_modulate.a = 1.0
	_swipe.visible = false
	if _hurt_tween:
		_hurt_tween.kill()
	_sprite.stop()
	_sprite.offset = Vector2.ZERO
	_sprite.scale = Vector2.ONE
	# a hop, then topple over and fade to grey
	var fall := create_tween()
	fall.tween_property(_sprite, "position", SPRITE_OFFSET + Vector2(0, -6), 0.15)
	fall.tween_property(_sprite, "rotation_degrees", 90.0, 0.3).set_ease(Tween.EASE_IN)
	fall.parallel().tween_property(_sprite, "position", Vector2(0, 2), 0.3).set_ease(Tween.EASE_IN)
	fall.parallel().tween_property(_sprite, "modulate", Color(0.7, 0.7, 0.75), 0.3)


func _unhandled_input(event: InputEvent) -> void:
	if dead or locked:
		return
	if event.is_action_pressed("interact"):
		play_swing()
		interacted.emit()
	elif event.is_action_pressed("eat"):
		ate.emit()
	elif event.is_action_pressed("heal"):
		healed.emit()
	elif event.is_action_pressed("drink"):
		drank.emit()
	elif event.is_action_pressed("clothes"):
		changed_clothes.emit()
	elif event.is_action_pressed("place"):
		placed.emit()
	elif event.is_action_pressed("cycle"):
		cycled_piece.emit()
	elif event.is_action_pressed("drop"):
		var key := event as InputEventWithModifiers
		dropped.emit(key != null and key.ctrl_pressed)
	elif event.is_action_pressed("attack"):
		_try_attack()


## True while Shift is held and the player is trying to move.
func wants_sprint() -> bool:
	return not dead and not locked and not boating and not guarding and not drawing and Input.is_action_pressed("sprint") \
		and Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO


## Keeps the worn armour and the held item up to date.
func _process(_delta: float) -> void:
	var shown_gear := equipment
	if guarding:  # shield.gd draws it held up instead
		shown_gear = equipment.duplicate()
		shown_gear.erase("off")
	_look.dress(shown_gear)
	var frames := _sprite.sprite_frames
	var shown := frames.get_frame_texture(_sprite.animation, _sprite.frame) as AtlasTexture
	var empty := hands_busy or dead or boating or _swing_time > 0.0
	_look.hold("" if empty or held_item == equipment.get("off", "") else held_item, String(_sprite.animation).get_slice("_", 1),
		int(shown.region.position.x) / FRAME, _sprite.flip_h)
	_look.position += _sprite.offset   # leaning carries the item along


## Shifts the picture only, so collisions and the raft are unaffected.
func lean(by: Vector2) -> void:
	_sprite.offset = by


func is_swinging() -> bool:
	return _swing_time > 0.0


## Turns the slash that Space shows to the direction of the swing (one of eight).
func point_swipe(way: Vector2i) -> void:
	var to := Vector2(way).normalized()
	_swipe.angle = to.angle()
	_swipe.position = to * 10.0 + Vector2(0, -4)
	_swipe.queue_redraw()


## Raises and brings down the arm.
func play_swing() -> void:
	_swing_time = SWING_SECONDS
	_sprite.stop()  # restart from the first frame even if a swing is already showing
	_update_animation(false)
	_sprite.play()


func _try_attack() -> void:
	if held_item == "bow":
		attacked.emit()  # no swing: the key draws the bow
		return
	if _attack_cd > 0.0:
		return
	_attack_cd = ATTACK_COOLDOWN
	_swipe_time = SWIPE_SECONDS
	_swipe.angle = Vector2(facing).angle()
	_swipe.position = Vector2(facing) * 10.0 + Vector2(0, -4)
	_swipe.visible = true
	_swipe.queue_redraw()
	play_swing()
	attacked.emit()


func is_invulnerable() -> bool:
	return _invulnerable > 0.0


## Called after a creature's hit: starts the safe window and shoves the player away
## from `from`, where the attacker stands.
func start_hit_recovery(from: Vector2) -> void:
	_invulnerable = Balance.num("combat", "invulnerable_seconds")
	var away := (global_position - from).normalized()
	if away == Vector2.ZERO:
		away = -Vector2(facing)
	_knock_time = Balance.num("combat", "knockback_seconds")
	_knock_velocity = away * Balance.num("combat", "knockback_px") / _knock_time


## Counts the safe window down, blinking the sprite, and slides any knockback.
func _update_hit_recovery(delta: float) -> void:
	_invulnerable = maxf(0.0, _invulnerable - delta)
	var hidden := _invulnerable > 0.0 and fmod(_invulnerable, BLINK_SECONDS) > BLINK_SECONDS * 0.5
	_sprite.self_modulate.a = 0.25 if hidden else 1.0
	if _knock_time <= 0.0:
		return
	var step := _knock_velocity * minf(delta, _knock_time)
	_knock_time = maxf(0.0, _knock_time - delta)
	if noclip:
		position += step
		return
	var world := get_parent()
	if world.can_move_to(global_position + Vector2(step.x, 0)):
		position.x += step.x
	if world.can_move_to(global_position + Vector2(0, step.y)):
		position.y += step.y


## Red flash when an enemy hits the player.
func flash_hurt() -> void:
	if dead:
		return
	if _hurt_tween:
		_hurt_tween.kill()
	_sprite.modulate = Color(1, 0.35, 0.35)
	_hurt_tween = create_tween()
	_hurt_tween.tween_property(_sprite, "modulate", Color.WHITE, 0.25)
	_sprite.scale = Vector2(1.3, 0.75)   # flinch
	_hurt_tween.parallel().tween_property(_sprite, "scale", Vector2.ONE, 0.2)


func _physics_process(delta: float) -> void:
	_update_hit_recovery(delta)  # before the lock check: open menus don't stop it
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_swing_time = maxf(0.0, _swing_time - delta)
	if _swipe_time > 0.0:
		_swipe_time -= delta
		if _swipe_time <= 0.0:
			_swipe.visible = false
	if locked:
		if boating:
			_ride(Vector2.ZERO, false, delta)  # keeps bobbing behind open menus
		_update_animation(false)
		return
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir != Vector2.ZERO:
		if absf(dir.x) > absf(dir.y):
			facing = Vector2i(int(signf(dir.x)), 0)
		else:
			facing = Vector2i(0, int(signf(dir.y)))
	_update_animation(dir != Vector2.ZERO and not boating)
	var step := dir * SPEED * speed_scale * (BOAT_SPEED if boating else sprint_scale) * (Balance.num("combat", "block_speed") if guarding or drawing else 1.0) * cheat_speed * delta
	var world := get_parent()
	if aim != Vector2i.ZERO and not dead and not locked:
		facing = aim
	var before := position
	if noclip:
		position += step
		step = Vector2.ZERO
	if world.can_move_to(global_position + Vector2(step.x, 0)):
		position.x += step.x
	if world.can_move_to(global_position + Vector2(0, step.y)):
		position.y += step.y
	if position == before and step != Vector2.ZERO and not boating:
		_slip_round(step, world)
	if boating:
		_ride(dir, position != before, delta)
	elif position != before:
		walked.emit(position.distance_to(before) / 16.0)


## Walking straight into a corner slides you round it, so doors and gaps between trees
## don't need exact aim.
func _slip_round(step: Vector2, world: Node) -> void:
	if step.x != 0.0 and step.y != 0.0:
		return
	var side := Vector2(step.y, step.x).abs()
	for way: Vector2 in [side, -side]:
		if world.can_move_to(global_position + way.normalized() * SLIP + step) and world.can_move_to(global_position + way):
			position += way
			return


## Moves the raft's picture on one frame and keeps the character riding on it.
func _ride(input: Vector2, moved: bool, delta: float) -> void:
	_sprite.position = SPRITE_OFFSET + Vector2(0, _boat.advance(input, moved, delta))
	_boat.paddle.visible = _swing_time <= 0.0  # hands are busy during a swing
