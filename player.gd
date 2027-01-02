class_name Player
extends Node2D

signal hooked        # the use or swing key while fishing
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
signal dived

const SPEED := 80.0
const SLIP := 6.0         # px: how far off centre you may be and still get through a gap
const SAIL_SPEED := 1.45  # times that with a sail in your bag
const BOAT_SPEED := 1.4   # times walking speed
const FRAME := CharacterArt.CELL
const FLY_HEIGHT := 7.0
const SWIM_HEIGHT := 6.0     # px over the bottom of the sea
const SEAT_LIFT := -4.0       # px: a seat is higher than the floor
const SPRITE_OFFSET := Vector2(0, -13)  # feet land near the node's origin
const CHEST := Vector2(0, -9)           # where swings and shots come from
const PORTRAIT := Rect2(10, 5, 28, 36)  # the part of a standing frame with the body in it
const ATTACK_COOLDOWN := 0.4
const SWIPE_SECONDS := 0.12
const SWING_SECONDS := 0.24
const HURT_SECONDS := 0.18
const DASH_SECONDS := 0.16
const FALL_SECONDS := 0.6
const BLINK_SECONDS := 0.1   # one off and on while invulnerable
## Poses that repeat by themselves; the others are stepped by act().
const POSE_FPS := {"idle": 4.0, "walk": 11.0, "run": 14.0, "hold": 4.0, "holdwalk": 11.0, "holdrun": 14.0,
	"guard": 4.0, "guardwalk": 8.0,
	"carry": 4.0, "carrywalk": 10.0, "carryrun": 13.0}
const AIM_STEPS := 3         # how far the string is back, in pictures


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
var climb_scale := 1.0   # slower on a ladder
## Above 1 while sprinting (see survival.gd).
var sprint_scale := 1.0
## True on the raft: moves over water only (see run_flow.gd).
var boating := false
## Half the length and width of your boat, nothing on the raft.
var hull := Vector2.ZERO
var _drift := Vector2.ZERO     # a boat takes time to get going and to stop
## Under water (diving.gd). You are `boating` too, as all that needs dry land is out of the question.
var diving := false
var swim_scale := 1.0
var _swim_time := 0.0
var _swim_way := Vector2i.ZERO
## Creative mode cheats (creative.gd).
var noclip := false:       # flying: over and through everything
	set(value):
		noclip = value
		z_index = 5 if value else 0
		if not boating:
			_sprite.position = _rest()
var cheat_speed := 1.0
## The slope you are hidden behind (bodies.gd), or null. You show through it, as through a tree.
var _running := false        # with GameSettings.run_toggle: until you stand still
## On the back of an animal (companions.gd): how fast it is, its pictures, and where it is going.
var riding := false:
	set(value):
		riding = value
		heading = facing
		_sit_cut.set_shader_parameter("ahead", 0.0)
		_sprite.material = _sit_cut if value else null
		_shadow.visible = not value and not boating
		_sprite.position = _rest()
var pace := 1.0
var ridden: Array[CanvasItem] = []
var heading := Vector2i(0, 1)
var was_at := Vector2.ZERO     # at the start of this step
var behind: Slope = null:
	set(value):
		if value == behind:
			return
		behind = value
		if value != null:
			_veil.set_shader_parameter("line", Vector4(value.origin.x, value.origin.y, value.way.x * value.sink / value.run, 0.0))
		for part: CanvasItem in [_sprite, _shadow] + ridden:
			part.material = _veil if value != null else _sit_cut if riding and part == _sprite else null
var _veil := _make_veil()
var _sit_cut := _make_sit_cut()
var _hop_from := Vector2.ZERO   # jumping down a ledge (ledges.gd)
var _hop_to := Vector2.ZERO
var _hop_height := 0.0
var _hop_time := 0.0
var _hop_left := 0.0
var _seat := Vector2.INF       # where you sit (furniture.gd), INF when you don't
var _rose_from := Vector2.ZERO # and where you stood before
## What moves you instead of your legs: a mine cart (carts.gd) or a lift that waits (lifts.gd).
var raised := 0.0          # px off the ground: the floor of the cart
var carried: RefCounted = null:
	set(value):
		carried = value
		_shadow.visible = value == null and not boating
		_sprite.position = _rest()
var rooted := false        # the keys move the free camera instead
## Set by the mouse (hand_controls.gd): overrides the walking direction. Zero = not aiming.
var aim := Vector2i.ZERO
## Public so impacts.gd can shake it.
var camera := Camera2D.new()
## What is in your hand, and whether an action is using your hands (world.gd sets both).
var held_item := ""
## True while a special move gets ready (weapons.gd): slower, no sprinting.
var charging := false
## How the weapon in your hand points right now: {"angle", "out"}, or empty (hand_effects.gd).
var wielding := {}
var equipment := {}
## How the character looks (see character_art.gd).
var look := {}
## True while the line is out: the rod is held forward.
var fishing := false
var hands_busy := false
## True while the shield is up (shield.gd): slower, no sprinting.
var guarding := false
## True while the bow is being drawn (archery.gd): slower, no sprinting.
var drawing := false
var draw_power := 0.0       # 0 to 1: how far the string is back
var _aim_time := 0.0
var _look := PlayerLook.new()
var _boat := Boat.new()
var _shadow := ContactShadow.new(14, 3.0)
var _sprite := AnimatedSprite2D.new()
var _swipe := Swipe.new()
var _attack_cd := 0.0
var _swipe_time := 0.0
var _pose := "punch"       # what the arms are doing, while _pose_left is above 0
var _pose_time := 1.0
var _pose_left := 0.0
var _hurt_tween: Tween
var _invulnerable := 0.0       # seconds left in which creature hits are ignored (D-042)
var _knock_time := 0.0
var _knock_velocity := Vector2.ZERO


func _ready() -> void:
	_setup_input()
	add_child(_shadow)
	add_child(_boat)  # before the sprite, so the raft is drawn underneath
	_build_sprite()
	add_child(_boat.front)
	add_child(_boat.paddle)  # after it, so the paddle is drawn in front
	_boat.set_aboard(boating, facing)
	_shadow.visible = not boating
	_swipe.visible = false
	_swipe.z_index = 5
	add_child(_swipe)
	camera.position_smoothing_enabled = true
	add_child(camera)


## Fades what is below the upper line of the slope in front of you.
static func _make_veil() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform vec4 line;   // a point of it and how much it falls per px
varying vec2 at;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	if (floor(at.y) > line.y + (floor(at.x) + 0.5 - line.x) * line.z) {
		COLOR.a *= 0.38;
	}
}
"""
	var veil := ShaderMaterial.new()
	veil.shader = shader
	return veil


## One step to a spot that is free (bodies.gd): notes whether you are behind a slope there.
func step_to(to: Vector2) -> void:
	var world := get_parent()
	behind = world.bodies.behind_at(to)
	var level: int = world.level if boating else world.bodies.level_after(world.level, position, to)
	position = to
	if level != world.level and mini(level, world.level) < 0:
		world.caves.walk(level)   # cellar stairs
	else:
		world.level = level


func _setup_input() -> void:
	Keybinds.apply()


func _build_sprite() -> void:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	var poses: Dictionary = CharacterArt.poses()["poses"]
	for row in CharacterArt.DIRS.size():
		for pose: String in poses:
			var anim := pose + "_" + CharacterArt.DIRS[row]
			frames.add_animation(anim)
			frames.set_animation_loop(anim, POSE_FPS.has(pose))
			frames.set_animation_speed(anim, POSE_FPS.get(pose, 10.0))
			for i in int(poses[pose][1]):
				frames.add_frame(anim, _frame(int(poses[pose][0]) + i, row))
	_sprite.sprite_frames = frames
	_sprite.position = SPRITE_OFFSET
	add_child(_sprite)
	_sprite.add_child(_look)
	for part: Node in [_look] + _look.get_children():
		if part is CanvasItem:
			part.use_parent_material = true
	_sprite.play("idle_down")


## The character standing and facing you, for the inventory screen: one picture per step
## of breathing, cut close around the body.
func portrait(step: int) -> AtlasTexture:
	var frame := _frame(portrait_column(step), 0)
	frame.region = Rect2(frame.region.position + PORTRAIT.position, PORTRAIT.size)
	return frame


## The pose of that picture: standing with something in the hand, or empty handed.
func portrait_column(step: int) -> int:
	var pose: Array = CharacterArt.poses()["poses"]["hold" if held_item != "" or equipment.has("off") else "idle"]
	return int(pose[0]) + step % int(pose[1])


func _frame(column: int, row: int) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = _look.sheet
	a.region = Rect2(column * FRAME, row * FRAME, FRAME, FRAME)
	return a


## Takes a pose for a while: "chop", "mine", "dig", "punch", "pick", "fill", "eat", "drink", "hurt" or "fish".
func act(pose: String, seconds: float) -> void:
	_pose = pose
	_pose_time = seconds
	_pose_left = seconds
	_update_animation(false)


## Which frame of a pose shows, `t` of the way through it. Swings wind up, strike fast and
## then hold; the others step evenly. Eating goes to the mouth twice.
static func pose_frame(pose: String, t: float, count: int) -> int:
	if pose == "dig":   # raise, push in, press, lift
		return 0 if t < 0.2 else (1 if t < 0.4 else (2 if t < 0.65 else 3))
	if pose in PlayerLook.TOOL_POSES:
		return 0 if t < 0.3 else (1 if t < 0.6 else (2 if t < 0.85 else 3))
	if pose in ["eat", "drink"]:
		return 0 if t < 0.2 or (pose == "eat" and t > 0.45 and t < 0.55) else count - 1
	return mini(int(t * count), count - 1)


func _update_animation(moving: bool) -> void:
	moving = moving and not riding   # its legs do the walking
	# paddling, you look where the raft goes; otherwise where you face
	var look := _swim_way if _swim_way != Vector2i.ZERO and _pose_left <= 0.0 else _boat.looks() if boating and _boat.paddling and _pose_left <= 0.0 else facing
	var dir_name := "down"
	if look.y < 0:
		dir_name = "up"
	elif look.x != 0:
		dir_name = "side"
	_sprite.flip_h = look.x < 0
	if _pose_left > 0.0 or fishing:
		var pose := _pose if _pose_left > 0.0 else "fish"
		var count: int = CharacterArt.poses()["poses"][pose][1]
		_sprite.animation = pose + "_" + dir_name
		_sprite.stop()
		_sprite.frame = pose_frame(pose, 1.0 - _pose_left / _pose_time, count) if _pose_left > 0.0 else count - 1
		return
	if drawing:   # the arms follow the string, the legs keep walking
		var step := mini(int(draw_power * AIM_STEPS), AIM_STEPS - 1)
		_sprite.animation = ("aimwalk_" if moving else "aim_") + dir_name
		_sprite.stop()
		_sprite.frame = step * 6 + int(_aim_time * 8.0) % 6 if moving else step
		return
	var stance := ""
	if guarding:
		stance = "guard"
	elif is_seated():
		pass
	elif not boating and not hands_busy and PlayerLook.is_big(held_item):
		stance = "carry"
	elif not boating and (held_item != "" or equipment.has("off")):
		stance = "hold"
	var anim := stance + ("" if stance != "" else "idle")
	_sprite.speed_scale = 1.0
	if diving:   # kicking, or treading water
		anim = "walk"
		_sprite.speed_scale = 0.4 if _swim_way == Vector2i.ZERO else 0.9
	elif moving:
		anim = stance + ("run" if sprint_scale > 1.2 and not guarding else "walk")
	anim += "_" + dir_name
	if _sprite.animation != anim or not _sprite.is_playing():
		_sprite.play(anim)


# --- Sitting -------------------------------------------------------------------------------

func is_seated() -> bool:
	return _seat != Vector2.INF and position == _seat


## On a chair, stool or bench: `middle` of its tile. Any step gets you up again.
func sit_down(middle: Vector2, way: Vector2i, has_back: bool) -> void:
	if riding:
		get_parent().companions.get_off()
	_rose_from = position
	facing = way
	# seen from behind, the back of a chair is in front of you
	var at := Vector2(way.x, 1.0) if way.y == 0 or not has_back else Vector2(0, 7 if way.y > 0 else -1)
	_seat = middle + (at if has_back else Vector2(0, 7))
	position = _seat
	behind = null
	_sit_cut.set_shader_parameter("ahead", 0.0 if way.x == 0 else 3.0)
	_sprite.material = _sit_cut
	_shadow.visible = false
	_sprite.position = _rest() + Vector2(0, SEAT_LIFT)


func stand_up() -> void:
	if _seat == Vector2.INF:
		return
	if position == _seat:
		position = _rose_from
	_seat = Vector2.INF
	_sprite.material = null
	_shadow.visible = not boating
	_sprite.position = _rest()


## Where your feet belong: beside the chair while you sit.
func standing_at() -> Vector2:
	return _rose_from if is_seated() else position


## Sitting: the hips are lower, the shins as they were, and from the side the feet are out in front.
static func _make_sit_cut() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform float ahead = 0.0;
const float CELL = 48.0;
const float KNEE = 33.0;   // rows of a cell
const float LOWER = 3.0;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec2 at = floor(UV / TEXTURE_PIXEL_SIZE);
	float row = mod(at.y, CELL);
	vec2 from = at;
	if (row < KNEE) {
		from.y -= LOWER;
	} else {
		from.x -= ahead;
	}
	bool out_of_cell = row < LOWER || floor(from.x / CELL) != floor(at.x / CELL);
	COLOR = out_of_cell ? vec4(0.0) : tint * texture(TEXTURE, (from + 0.5) * TEXTURE_PIXEL_SIZE);
}
"""
	var cut := ShaderMaterial.new()
	cut.shader = shader
	return cut


## The boat of yours you are on (boats.gd), {} for the raft.
func set_boat(boat: Dictionary) -> void:
	_boat.dress(boat)
	hull = _boat.half
	_drift = Vector2.ZERO
	_boat.set_aboard(boating and not diving, facing)


func boat_way() -> Vector2i:
	return _boat.heading


func set_boating(on: bool) -> void:
	boating = on
	diving = false
	_swim_way = Vector2i.ZERO
	_sprite.rotation = 0.0
	_shadow.visible = not on
	_boat.set_aboard(on, facing)
	_sprite.position = _rest()


## Off the raft and under it, or back on.
func set_diving(on: bool) -> void:
	set_boating(true)
	diving = on
	if on:
		_boat.set_aboard(false, facing)
		_shadow.visible = true


## Going sideways you lie flat in the water.
func _swim(dir: Vector2, delta: float) -> void:
	_swim_time += delta
	_sprite.position = SPRITE_OFFSET - Vector2(0, SWIM_HEIGHT + roundf(sin(_swim_time * 2.4) * 1.6))
	_sprite.rotation = PI / 2.0 * _swim_way.x if _pose_left <= 0.0 else 0.0


## Where the picture hangs from the feet: a little higher while you fly.
func _rest() -> Vector2:
	return SPRITE_OFFSET + (Vector2(0, -FLY_HEIGHT) if noclip else Vector2(0, -raised))


## Called by the world when health reaches zero.
func set_dead() -> void:
	stand_up()
	_sprite.rotation = 0.0
	dead = true
	set_physics_process(false)
	_invulnerable = 0.0
	_knock_time = 0.0
	_sprite.self_modulate.a = 1.0
	_swipe.visible = false
	if _hurt_tween:
		_hurt_tween.kill()
	_sprite.stop()
	_sprite.scale = Vector2.ONE
	# down on the knees, then flat, fading to grey
	_pose_left = 0.0
	_sprite.animation = "fall_side"
	_sprite.frame = 0
	var fall := create_tween()
	fall.tween_property(_sprite, "frame", _sprite.sprite_frames.get_frame_count("fall_side") - 1, FALL_SECONDS)
	fall.parallel().tween_property(_sprite, "modulate", Color(0.7, 0.7, 0.75), FALL_SECONDS)


func _unhandled_input(event: InputEvent) -> void:
	if dead or locked:
		return
	if fishing and (event.is_action_pressed("interact") or event.is_action_pressed("attack")):
		hooked.emit()
	elif event.is_action_pressed("interact"):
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
	elif event.is_action_pressed("dive"):
		dived.emit()
	elif event.is_action_pressed("drop"):
		var key := event as InputEventWithModifiers
		dropped.emit(key != null and key.ctrl_pressed)
	elif event.is_action_pressed("attack"):
		_try_attack()
	elif event.is_action_pressed("sprint"):
		_running = not _running


## True while Shift is held and the player is trying to move.
func wants_sprint() -> bool:
	return not dead and not locked and not boating and carried == null and not guarding and not drawing and not charging \
		and (_running if GameSettings.run_toggle else Input.is_action_pressed("sprint")) \
		and Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO


## Keeps the worn armour and the held item up to date.
func _process(delta: float) -> void:
	_aim_time += delta
	if _running and Input.get_vector("move_left", "move_right", "move_up", "move_down") == Vector2.ZERO:
		_running = false
	_look.dress(look, equipment)
	var frames := _sprite.sprite_frames
	var shown := frames.get_frame_texture(_sprite.animation, _sprite.frame) as AtlasTexture
	var pose := String(_sprite.animation).get_slice("_", 0)
	var empty := dead or (pose not in PlayerLook.TOOL_POSES and (hands_busy or boating or is_seated() or _pose_left > 0.0))
	_look.hold("" if empty or held_item == equipment.get("off", "") else held_item, pose,
		String(_sprite.animation).get_slice("_", 1), int(shown.region.position.x) / FRAME, _sprite.flip_h)
	if not wielding.is_empty() and not empty and not pose.begins_with("aim"):
		_look.wield(held_item, wielding["angle"], wielding["out"], String(_sprite.animation).get_slice("_", 1), int(shown.region.position.x) / FRAME, _sprite.flip_h)


## Where the hand with the item is right now, from the player node.
func hand_point() -> Vector2:
	var shown := _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame) as AtlasTexture
	var at := PlayerLook.hand(String(_sprite.animation).get_slice("_", 1), int(shown.region.position.x) / FRAME)
	return _sprite.position + Vector2(-at.x if _sprite.flip_h else at.x, at.y)


## The fingers of that hand, on the character's sheet.
func fist_region() -> Rect2:
	var shown := _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame) as AtlasTexture
	return PlayerLook.fist_region(String(_sprite.animation).get_slice("_", 1), int(shown.region.position.x) / FRAME)


## True while a drink is at the mouth.
func is_tipping() -> bool:
	return String(_sprite.animation).begins_with("drink") and _sprite.frame > 0


func sheet() -> Texture2D:
	return _look.sheet


## Where the shield is right now, as [middle from the player node, view on shields.png].
func shield_point() -> Array:
	var shown := _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame) as AtlasTexture
	var at: Array = CharacterArt.poses()["shield"][String(_sprite.animation).get_slice("_", 1)][int(shown.region.position.x) / FRAME]
	if at.is_empty():
		return []
	return [_sprite.position + Vector2(-at[0] if _sprite.flip_h else at[0], at[1]), int(at[2])]


func is_swinging() -> bool:
	return _pose_left > 0.0 and _pose in PlayerLook.TOOL_POSES


## Turns the slash that Space shows to the direction of the swing (one of eight).
func point_swipe(way: Vector2i) -> void:
	var to := Vector2(way).normalized()
	_swipe.angle = to.angle()
	_swipe.position = to * 12.0 + CHEST
	_swipe.queue_redraw()


## A swing of the arm. The mouse and Space replace it with the tool's own (hand_effects.gd).
func play_swing() -> void:
	act("punch", SWING_SECONDS)


func _try_attack() -> void:
	if held_item == "bow":
		attacked.emit()  # no swing: the key draws the bow
		return
	if _attack_cd > 0.0:
		return
	_attack_cd = WeaponDefs.wait(held_item) if WeaponDefs.kind(held_item) != "" else ATTACK_COOLDOWN
	_swipe_time = SWIPE_SECONDS
	_swipe.angle = Vector2(facing).angle()
	_swipe.position = Vector2(facing) * 12.0 + CHEST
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
	stand_up()
	_knock_velocity = away * Balance.num("combat", "knockback_px") / _knock_time


## A quick move of your own. Walls and edges stop it.
func dash(way: Vector2) -> void:
	stand_up()
	_knock_time = DASH_SECONDS
	_knock_velocity = way / DASH_SECONDS


## Counts the safe window down, blinking the sprite, and slides any knockback.
func _update_hit_recovery(delta: float) -> void:
	_invulnerable = maxf(0.0, _invulnerable - delta)
	var hidden := _invulnerable > 0.0 and fmod(_invulnerable, BLINK_SECONDS) > BLINK_SECONDS * 0.5
	_sprite.self_modulate.a = 0.25 if hidden else 1.0
	if carried != null:
		_knock_time = 0.0   # a cart keeps to its rails
	if _knock_time <= 0.0:
		return
	var step := _knock_velocity * minf(delta, _knock_time)
	_knock_time = maxf(0.0, _knock_time - delta)
	if noclip:
		position += step
		return
	var world := get_parent()
	for part: Vector2 in [Vector2(step.x, 0), Vector2(0, step.y)]:
		var to: Vector2 = world.bodies.carry(position, part, behind)
		if world.can_move_to(to):
			step_to(to)


## Red flash when an enemy hits the player.
## Your boat was hit, not you.
func flash_boat() -> void:
	for part: CanvasItem in [_boat, _boat.front]:
		part.modulate = Color(1, 0.75, 0.75) if GameSettings.flashes else Color(1, 0.45, 0.45)
		create_tween().tween_property(part, "modulate", Color.WHITE, 0.3)


func flash_hurt() -> void:
	if dead:
		return
	if _hurt_tween:
		_hurt_tween.kill()
	_sprite.modulate = Color(1, 0.75, 0.75) if GameSettings.flashes else Color(1, 0.35, 0.35)
	_hurt_tween = create_tween()
	_hurt_tween.tween_property(_sprite, "modulate", Color.WHITE, 0.25)
	_sprite.scale = Vector2(1.3, 0.75)   # flinch
	_hurt_tween.parallel().tween_property(_sprite, "scale", Vector2.ONE, 0.2)
	if _pose_left <= 0.0:
		act("hurt", HURT_SECONDS)


func _physics_process(delta: float) -> void:
	was_at = position
	_update_hit_recovery(delta)  # before the lock check: open menus don't stop it
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_pose_left = maxf(0.0, _pose_left - delta)
	if _swipe_time > 0.0:
		_swipe_time -= delta
		if _swipe_time <= 0.0:
			_swipe.visible = false
	if _hop_left > 0.0:
		_fly_on(delta)
		return
	if carried != null:
		var steer := Vector2.ZERO if locked or rooted else Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if aim != Vector2i.ZERO and not locked:
			facing = aim
		elif steer != Vector2.ZERO:
			facing = Vector2i(int(signf(steer.x)), 0) if absf(steer.x) > absf(steer.y) else Vector2i(0, int(signf(steer.y)))
		_update_animation(false)
		carried.carry(steer, delta)
		return
	if locked:
		if diving:
			_swim_way = Vector2i.ZERO
			_swim(Vector2.ZERO, delta)
		elif boating:
			_drift = Vector2.ZERO
			_ride(Vector2.ZERO, false, delta)  # keeps bobbing behind open menus
		_update_animation(false)
		return
	if _seat != Vector2.INF:
		var moves := not rooted and Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO
		if position == _seat and not moves and not noclip:
			_update_animation(false)
			return
		stand_up()   # or something else moved you away
	var dir := Vector2.ZERO if rooted else Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir != Vector2.ZERO:
		if absf(dir.x) > absf(dir.y):
			facing = Vector2i(int(signf(dir.x)), 0)
		else:
			facing = Vector2i(0, int(signf(dir.y)))
	if dir != Vector2.ZERO:
		heading = facing
	if diving:
		_swim_way = Vector2i.ZERO if dir == Vector2.ZERO else Vector2i(int(signf(dir.x)), 0) if absf(dir.x) > absf(dir.y) else Vector2i(0, int(signf(dir.y)))
	_update_animation(dir != Vector2.ZERO and not boating)
	var step: Vector2 = dir * SPEED * speed_scale * climb_scale * (swim_scale if diving else BOAT_SPEED * (SAIL_SPEED * get_parent().weather.sail(dir) if _boat.has_sail else 1.0) if boating else sprint_scale * pace) * (Balance.num("combat", "block_speed") if guarding or drawing else float(WeaponDefs.data()["charge_speed"]) if charging else 1.0) * cheat_speed * delta
	if boating and not diving and _boat.kind != "":
		_drift = _drift.move_toward(dir * SPEED * _boat.pace * (get_parent().weather.sail(dir) if _boat.kind != "canoe" else 1.0) * speed_scale * cheat_speed, SPEED * _boat.grip * cheat_speed * delta)
		step = _drift * delta
	var world := get_parent()
	if boating and not noclip and not dead:
		step += (world.currents.push() + world.weather.push()) * SPEED * cheat_speed * delta
	elif not boating and not noclip and not dead:
		step += world.machines.push(position) * delta
	if aim != Vector2i.ZERO and not dead and not locked:
		facing = aim
	var before := position
	if not noclip and not boating:
		step *= world.bodies.pace(position, dir) if behind == null else 1.0
	if noclip:
		position += step
		step = Vector2.ZERO
		behind = null
	for part: Vector2 in [Vector2(step.x, 0), Vector2(0, step.y)]:
		var to: Vector2 = world.bodies.carry(position, part, behind)
		if world.can_move_to(to):
			step_to(to)
		elif hull != Vector2.ZERO and boating and part != Vector2.ZERO:
			world.boats.bump(to, absf(_drift.dot(part.normalized())) / SPEED)
			_drift -= _drift * part.sign().abs() * 1.4   # a little back
	if position == before and step != Vector2.ZERO and not boating:
		if (step.x != 0.0 and step.y != 0.0) or not world.carts.push(Vector2i(step.sign()), delta):
			_slip_round(step, world)
	if step != Vector2.ZERO and (step.x == 0.0 or step.y == 0.0):
		var way := Vector2i(step.sign())
		world.ledges.push(way, Vector2(way).dot(position - before) <= 0.0, delta)
	else:
		world.ledges.push(Vector2i.ZERO, false, delta)
	if diving:
		_swim(dir, delta)
	elif boating:
		_ride(dir, position != before and (dir != Vector2.ZERO or _drift.length() > 4.0), delta)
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
			step_to(position + way)
			return


## Jumps to a spot in a small arc. Nothing stops you on the way.
func hop(to: Vector2, height: float, seconds: float) -> void:
	_hop_from = position
	_hop_to = to
	_hop_height = height
	_hop_time = seconds
	_hop_left = seconds


## How high you are in a jump, in px.
func in_the_air() -> float:
	return maxf(0.0, _rest().y - _sprite.position.y)


func _fly_on(delta: float) -> void:
	_hop_left = maxf(0.0, _hop_left - delta)
	var done := 1.0 - _hop_left / _hop_time
	position = _hop_from.lerp(_hop_to, done)
	_sprite.position = _rest() - Vector2(0, sin(done * PI) * _hop_height)
	if _hop_left == 0.0:
		_sprite.position = _rest()
		_sprite.scale = Vector2(1.2, 0.8)  # knees bend
		create_tween().tween_property(_sprite, "scale", Vector2.ONE, 0.16)
		get_parent().ledges.landed()


## Moves the raft's picture on one frame and keeps the character riding on it.
func _ride(input: Vector2, moved: bool, delta: float) -> void:
	_boat.has_sail = get_parent().inventory.count("sail") > 0
	_sprite.position = SPRITE_OFFSET + Vector2(0, _boat.advance(input, moved, delta)) + _boat.seat()
	_boat.paddle.visible = _boat.has_paddle() and _pose_left <= 0.0  # hands are busy during a swing
