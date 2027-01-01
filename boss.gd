class_name Boss
extends Creature
## A summoned boss (data/bosses.json). It chases you, stops to wind up, then charges.
## Campfires don't scare it; walls still stop it.

signal touched_player(amount: float, from: Vector2)
signal half_health
signal died

const HIT_COOLDOWN := 1.0
const WINDUP_SECONDS := 0.7
const CHARGE_SECONDS := 0.55
const TOUCH_SECONDS := 0.2   # the strike picture after it hits you

var def: Dictionary

var _cooldown := 0.0
var _touch := 0.0
var _clock := 0.0     # time in the current phase
var _phase := "chase"  # "chase", "windup" or "charge"
var _charge_dir := Vector2.ZERO
var _halved := false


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
	body = Vector2(14, 8)
	add_child(ContactShadow.new(int(hit_radius * 2.0) + 10, 1.0))
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	var player: Node2D = _world.player
	if _dying or player.dead:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	_clock += delta
	var to_player: Vector2 = player.global_position - global_position
	var reach := CONTACT_RANGE + hit_radius * 0.6
	match _phase:
		"chase":
			if to_player.length() > reach * 0.85:
				_move(to_player.normalized() * float(def["speed"]) * delta)
			if _clock >= float(def["charge_every"]):
				_enter("windup")
				_charge_dir = to_player.normalized()
		"windup":  # flashes, so you can get out of the way
			if GameSettings.flashes:
				_sprite.modulate = _tint.lerp(Color(1.6, 1.2, 1.0), minf(_clock / WINDUP_SECONDS, 1.0))
			else:
				_sprite.modulate = Color(2, 2, 2) if fmod(_clock, 0.2) < 0.1 else _tint
			if _clock >= WINDUP_SECONDS:
				_sprite.modulate = _tint
				_enter("charge")
		"charge":
			_move(_charge_dir * float(def["charge_speed"]) * delta)
			if _clock >= CHARGE_SECONDS:
				_enter("chase")
	if to_player.length() <= reach and _cooldown <= 0.0:
		_cooldown = HIT_COOLDOWN
		_touch = TOUCH_SECONDS
		touched_player.emit(damage, global_position)
	_touch = maxf(0.0, _touch - delta)
	_face(to_player if _phase == "chase" else _charge_dir)
	_pose(delta, _phase != "windup")
	if _phase == "windup":
		_show("windup", _clock / WINDUP_SECONDS)
	elif _phase == "charge" or _touch > 0.0:
		_show("strike", 0.0)


## What you can hit of it now.
func targets() -> Array:
	return [self]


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
