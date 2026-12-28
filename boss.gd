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
const ANIM_SECONDS := 0.12

var def: Dictionary

var _cooldown := 0.0
var _anim := 0.0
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
	knockback = 0.0
	_tint = Color(String(def.get("tint", "ffffff")))
	hit_radius = 5.0 * float(def.get("scale", 2))


func _ready() -> void:
	_sprite.texture = load(String(def["sprite"]))
	_sprite.region_enabled = true
	_sprite.offset = Vector2(0, 2 - int(def.get("cell", FRAME)) / 2.0)
	bar_y = float(def.get("bar_y", bar_y))
	_sprite.scale = Vector2.ONE * float(def.get("scale", 2))  # whole numbers keep pixels square
	_sprite.modulate = _tint
	body = Vector2(14, 8)
	add_child(ContactShadow.new(int(hit_radius * 2.0) + 10, 1.0))
	add_child(_sprite)
	_animate(0.0)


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
			if to_player.length() > reach * 0.6:
				_move(to_player.normalized() * float(def["speed"]) * delta)
			if _clock >= float(def["charge_every"]):
				_enter("windup")
				_charge_dir = to_player.normalized()
		"windup":  # flashes, so you can get out of the way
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
		touched_player.emit(damage, global_position)
	_animate(delta)


func _enter(phase: String) -> void:
	_phase = phase
	_clock = 0.0


func _move(step: Vector2) -> void:
	for axis in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		if axis != Vector2.ZERO and _world.bodies.creature_can_go(self, global_position + axis):
			global_position += axis


func _animate(delta: float) -> void:
	_anim += delta
	var frames: Array = def["frames"]
	var column := int(frames[int(_anim / ANIM_SECONDS) % frames.size()])
	var cell := int(def.get("cell", FRAME))
	_sprite.region_rect = Rect2(column * cell, int(def.get("row", 0)) * cell, cell, cell)


## The boss has its bar at the top of the screen instead.
func _shows_bar() -> bool:
	return false


func _on_hurt() -> void:
	if not _halved and hp > 0 and hp * 2 <= max_hp:
		_halved = true
		half_health.emit()


func _die() -> void:
	died.emit()
	queue_free()
