class_name Boss
extends Creature
## A summoned boss (data/bosses.json). It comes after you, and every few seconds it stops, winds up
## and does the next of its "moves" (3.3, D-160). Each can be seen coming and be avoided:
##   charge   runs straight ahead                 slam    hits all around it
##   leap     jumps to where you stand            rain    things fall on you and around you
##   volley   a fan of shots                      dive    under the ground, and up below you
##   shell    hides in its shell, then shoots all around
## Campfires don't scare it; walls still stop it. (Like foe.gd, this must not name GameState or
## anything that does.)

signal touched_player(amount: float, from: Vector2)
signal half_health
signal died

const HIT_COOLDOWN := 1.0
const WINDUP_SECONDS := 0.7
const CHARGE_SECONDS := 0.55
const TOUCH_SECONDS := 0.2     # the strike picture after it hits you
const LEAP_SECONDS := 0.75
const LEAP_HIGH := 38.0        # px
const LEAP_FAR := 170.0
const SHOW_SECONDS := 0.3      # the strike picture after a slam or volley
const SHELL_SECONDS := 1.5
const SHELL_KEEPS := 0.85      # of a hit, while it hides
const SINK_SECONDS := 0.4
const DIVE_SECONDS := 3.0      # under the ground at most
const RISE_SECONDS := 0.75     # the ring before it comes up
const SHOT_RANGE := 190.0
const CLANG := Color("fff4c0")

var def: Dictionary

var _cooldown := 0.0
var _touch := 0.0
var _clock := 0.0      # time in the current phase
## "chase", then "windup", then what its move is: "charge", "leap", "show", "shell", or for a dive
## "sink", "under" and "rise"
var _phase := "chase"
var _move_name := "charge"
var _next := 0         # of its moves
var _charge_dir := Vector2.ZERO
var _halved := false
var _leap_from := Vector2.ZERO
var _leap_to := Vector2.ZERO
var _turn_left := 0.0  # one with a shield turns slowly: get round it
var _stand := Vector2.ZERO   # the offset of its picture when it stands


func setup(world, boss: Dictionary) -> void:
	_world = world
	def = boss
	hp = int(def["hp"])
	max_hp = hp
	damage = float(def["damage"])
	night = def.get("night", false)
	knockback = 0.0
	hit_radius = float(def["hit_radius"])


func _ready() -> void:
	_dress(String(def["id"]))
	_stand = _sprite.offset
	body = Vector2(14, 8)
	add_child(ContactShadow.new(int(hit_radius * 2.0) + 10, 1.0))
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	var player: Node2D = _world.player
	if _dying or player.dead:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	_turn_left = maxf(0.0, _turn_left - delta)
	_clock += delta
	var to_player: Vector2 = player.global_position - global_position
	var reach := CONTACT_RANGE + hit_radius * 0.6
	match _phase:
		"chase":
			if to_player.length() > reach * 0.85:
				_move(to_player.normalized() * float(def["speed"]) * delta)
			if _clock >= float(def["charge_every"]) * (float(def.get("angry", 1.0)) if _halved else 1.0):
				begin(_next_move())
		"windup":  # flashes, so you can get out of the way
			if GameSettings.flashes:
				_sprite.modulate = _tint.lerp(Color(1.6, 1.2, 1.0), minf(_clock / windup_time(), 1.0))
			else:
				_sprite.modulate = Color(2, 2, 2) if fmod(_clock, 0.2) < 0.1 else _tint
			if _clock >= windup_time():
				_sprite.modulate = _tint
				_act()
		"charge":
			_move(_charge_dir * float(def["charge_speed"]) * delta)
			if _clock >= CHARGE_SECONDS:
				_enter("chase")
		"leap":
			_fly()
		"show":
			if _clock >= SHOW_SECONDS:
				_enter("chase")
		"shell":
			if _clock >= SHELL_SECONDS:
				_fan(int(_rule("shell", "shots", 12)), TAU)
				_enter("show")
		"sink", "under", "rise":
			_dig(delta, to_player)
	if not is_away() and to_player.length() <= reach and _cooldown <= 0.0 and not _world.apart(level, global_position):
		_cooldown = HIT_COOLDOWN
		_touch = TOUCH_SECONDS
		touched_player.emit(damage, global_position)
	_touch = maxf(0.0, _touch - delta)
	_face(to_player if _phase in ["chase", "show"] else _charge_dir)
	_pose(delta, _phase == "chase")
	_show_phase()


func _show_phase() -> void:
	match _phase:
		"windup": _show("windup", _clock / windup_time())
		"charge", "leap", "show": _show("strike", 0.0)
		"shell": _show("hurt", 0.0)
		"sink": _show("die", _clock / SINK_SECONDS)
		_:
			if _touch > 0.0:
				_show("strike", 0.0)


# --- Its moves -------------------------------------------------------------------------------

func moves() -> Array:
	return def.get("moves", ["charge"])


func _rule(move: String, key: String, otherwise: Variant) -> Variant:
	return def.get(move, {}).get(key, otherwise)


func _shade() -> Color:
	return Color(String(def.get("colour", "ff7a4a")))


func _next_move() -> String:
	var all := moves()
	for i in all.size():
		var move: String = all[(_next + i) % all.size()]
		if move != "leap" or _landing() != null:
			_next = (_next + i + 1) % all.size()
			return move
	return "charge"


## Gets ready for a move.
func begin(move: String) -> void:
	_move_name = move
	_charge_dir = (_world.player.global_position - global_position).normalized()
	_enter("windup")
	if move == "slam":
		_ring(global_position, float(_rule("slam", "radius", 52)), windup_time())


func windup_time() -> float:
	return float(_rule(_move_name, "windup", WINDUP_SECONDS))


func _act() -> void:
	match _move_name:
		"slam":
			_enter("show")
		"leap":
			var spot: Variant = _landing()
			if spot == null:
				_enter("charge")
				return
			_leap_from = global_position
			_leap_to = spot
			_charge_dir = (_leap_to - _leap_from).normalized()
			_ring(_leap_to, float(_rule("leap", "radius", 30)), LEAP_SECONDS)
			_enter("leap")
		"volley":
			_fan(int(_rule("volley", "shots", 3)) + (int(_rule("volley", "more", 2)) if _halved else 0), deg_to_rad(float(_rule("volley", "spread", 50))))
			_enter("show")
		"rain":
			_rain()
			_enter("show")
		"shell", "charge":
			_enter(_move_name)
		"dive":
			_enter("sink")
			_world.audio.play("mine", 0.7)


## A ring that will hit whoever still stands in it.
func _ring(at: Vector2, radius: float, seconds: float, falls: String = "", share: float = 1.0) -> BossStrike:
	var strike := BossStrike.new(self, at, radius, seconds, _shade(), falls)
	strike.share = share
	_world.add_child(strike)
	return strike


## Called by a ring when it is full.
func strike_lands(strike: BossStrike) -> void:
	_world.audio.play("mine", 1.5 if strike.thing == "icicle" else 0.8)
	_world.effects.puff(_world.cell_on(strike.position, level))
	if strike.radius > 24.0 and _world.impacts != null:
		_world.impacts.shake(2.0)
	if strike.covers(_world.player.global_position) and not _world.player.dead and not _world.apart(level, strike.position):
		touched_player.emit(damage * strike.share, strike.position)


## Where it would come down: on you, or beside you. null if there is no room or you are too far.
func _landing() -> Variant:
	var target: Vector2 = _world.player.global_position
	if target.distance_to(global_position) > LEAP_FAR or _world.apart(level, global_position):
		return null
	var cell: Vector2i = _world.cell_on(target, level)
	for step: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if _world.is_open(cell + step) and _world.heights.creatures_fit(cell + step) and _world.heights.at(cell + step) == _world.heights.at(_world.cell_of(self)):
			return target if step == Vector2i.ZERO else _world.cell_to_world(cell + step)
	return null


func _fly() -> void:
	var t := minf(_clock / LEAP_SECONDS, 1.0)
	below = t < 1.0   # nothing reaches it up there
	global_position = _leap_from.lerp(_leap_to, t)
	_sprite.offset = _stand - Vector2(0, roundf(sin(t * PI) * LEAP_HIGH))
	if t >= 1.0:
		_sprite.offset = _stand
		_enter("show")


func _fan(shots: int, spread: float) -> void:
	var first: float = (_world.player.global_position - global_position).angle()
	for i in shots:
		var turn := TAU * i / shots if spread >= TAU else lerpf(-spread / 2.0, spread / 2.0, float(i) / maxi(1, shots - 1)) if shots > 1 else 0.0
		var shot := Projectile.new(_world)
		shot.level = _world.heights.at(_world.cell_of(self))
		shot.look = "glob"
		shot.size = float(def.get("shot_size", 1.5))
		shot.colour = _shade()
		shot.from_player = false
		shot.damage = maxi(1, roundi(damage * float(def.get("shot_share", 0.6))))
		shot.venom = float(def.get("venom", 0.0))
		shot.sticky = float(def.get("sticky", 0.0))
		shot.velocity = Vector2.from_angle(first + turn) * float(def.get("shot_speed", 105))
		shot.position = global_position + shot.velocity.normalized() * hit_radius * 0.6
		shot.lifetime = SHOT_RANGE / shot.velocity.length()
		_world.add_child(shot)
	_world.audio.play("bite", 0.7)


func _rain() -> void:
	var count := int(_rule("rain", "count", 5)) + (int(_rule("rain", "more", 3)) if _halved else 0)
	for i in count:
		var at: Vector2 = _world.player.global_position
		if i > 0:
			at += Vector2.from_angle(randf() * TAU) * randf_range(26.0, 84.0) * BossStrike.FLAT
		_ring(at, float(_rule("rain", "radius", 17)), 0.95 + i * 0.13, String(_rule("rain", "thing", "boulder")), 0.8)


## Under the ground nothing hits it. It follows you, stops, and comes up with a ring as a warning.
func _dig(delta: float, to_player: Vector2) -> void:
	if _phase == "sink" and _clock >= SINK_SECONDS:
		_enter("under")
		below = true
		_sprite.visible = false
	elif _phase == "under":
		_charge_dir = to_player.normalized()
		_move(_charge_dir * minf(float(_rule("dive", "speed", 88)) * delta, to_player.length()))
		if to_player.length() < 8.0 and _clock > 0.5 or _clock >= DIVE_SECONDS:
			_enter("rise")
			_ring(global_position, float(_rule("dive", "radius", 34)), RISE_SECONDS)
			_world.audio.play("mine", 0.9)
	elif _phase == "rise" and _clock >= RISE_SECONDS:
		_surface()
		_enter("show")
	queue_redraw()


func _surface() -> void:
	below = false
	_sprite.visible = true
	_cooldown = 0.5
	_sprite.scale = Vector2(0.85, 1.25)
	create_tween().tween_property(_sprite, "scale", Vector2.ONE, 0.2)


## Under the ground or in the air: it can't be hit and doesn't touch you.
func is_away() -> bool:
	return below


func _draw() -> void:
	super()
	if _dying or _phase not in ["under", "rise"]:
		return
	var shake := roundf(sin(_clock * 50.0)) if _phase == "rise" else 0.0
	var step := int(_clock * (16.0 if _phase == "rise" else 9.0)) % 4
	draw_texture_rect_region(BossStrike.SHEET, Rect2(-24 + shake, -36, 48, 48), Rect2(step * 48, BossStrike.ROWS["mound"] * 48, 48, 48))


# --- Being hit ----------------------------------------------------------------------------------

## What you can hit of it now.
func targets() -> Array:
	return [] if is_away() else [self]


func _face(way: Vector2) -> void:
	if def.has("shield") and _turn_left > 0.0:
		return
	var was := [_row, _sprite.flip_h]
	super(way)
	if was != [_row, _sprite.flip_h]:
		_turn_left = 0.6


## Does a blow with this `push` meet its claws? Not while it winds up or hits out.
func blocks(push: Vector2) -> bool:
	return def.has("shield") and push != Vector2.ZERO and _phase == "chase" and looks_away(-push, 0.4)


func hurt(amount: int, push: Vector2 = Vector2.ZERO) -> void:
	if is_away():
		return
	var kept := SHELL_KEEPS if _phase == "shell" else float(def["shield"]) if blocks(push) else 0.0
	if kept > 0.0:
		amount = maxi(1, roundi(amount * (1.0 - kept)))
		_world.weapons.mark("cross", global_position - push.normalized() * hit_radius * 0.7 + Vector2(0, -14), 9.0, CLANG)
		_world.audio.play("mine", 1.5)
	super(amount, push)


func leave() -> void:
	queue_free()


func _enter(phase: String) -> void:
	_phase = phase
	_clock = 0.0


func _move(step: Vector2) -> void:
	for axis in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		var target: Vector2 = _world.bodies.carry(global_position, axis, null, level)
		if axis != Vector2.ZERO and _world.bodies.creature_can_go(self, target):
			step_to(target)


## The boss has its bar at the top of the screen instead.
func _shows_bar() -> bool:
	return false


func _on_hurt() -> void:
	if not _halved and hp > 0 and hp * 2 <= max_hp:
		_halved = true
		half_health.emit()


func _die() -> void:
	died.emit()
	_collapse()
