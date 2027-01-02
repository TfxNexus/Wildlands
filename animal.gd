class_name Animal
extends Creature
## A wild creature. Stats come from data/creatures.json. "behaviour": "flee" runs from you,
## "chase" attacks if you come close, "spit" keeps its distance and shoots. One that "sleeps"
## looks like a part of the cave until you are that near. The world (parent) provides bodies,
## in_safe_zone() and `player`.

signal killed
signal touched_player(amount: float, from: Vector2)

const SCARED_SECONDS := 2.0   # keeps running this long after being startled
const HIT_COOLDOWN := 1.2
const GLOW := 0.35            # more bleaches the creature itself
const WAKE_SECONDS := 0.5
const HEAVY_KNOCKBACK := 2.0
const STRAY := 46.0           # px from its leader before one of a herd goes back
const HEARS := 130.0
const LURED_SPEED := 32.0
const CLOSE := 20.0           # px from you when it follows what you hold

var def: Dictionary
var asleep := false
var trust := 0             # meals it took from your hand (companions.gd)
var chews := 0.0           # seconds until it wants more
var look_id := 0           # which of its looks it has
var herd: Array = []       # all of them, the leader first; shared by the whole herd
var travels := Vector2.ZERO   # the way its herd goes today (world_events.gd)
var trek := 1.0            # and how fast, in times its walk
var _trek_from := Vector2.ZERO
var _trek_wait := 0.0
var _around := 0.0         # seconds it still walks round something
var _waking := 0.0         # seconds until it is up
var _dir := Vector2.ZERO
var _think := 0.0
var _scared := 0.0
var _hit_cd := 0.0


func setup(world, creature: Dictionary) -> void:
	_world = world
	def = creature
	hp = int(def["hp"])
	max_hp = hp
	damage = float(def["damage"])
	night = def.get("night", false)
	asleep = def.has("sleeps")
	if def.get("heavy", false):
		knockback = HEAVY_KNOCKBACK


func _ready() -> void:
	var looks: Array = _world.companions.kinds()[def["comes"]]["looks"] if def.has("comes") else [def["id"]]
	look_id = randi() % looks.size()
	_dress(String(looks[look_id]))
	var size: Array = def.get("body", [10, 6])
	body = Vector2(size[0], size[1])
	add_child(ContactShadow.new(int(def.get("shadow", 14)), 1.0))
	add_child(_sprite)
	if def.has("glow"):   # [radius, colour]
		add_child(_world.lights.make_light(float(def["glow"][0]), GLOW, Color(def["glow"][1])))
	if asleep:
		_show("die", 1.0)


## Whether it means harm.
func hunts() -> bool:
	return def["behaviour"] != "flee"


func _physics_process(delta: float) -> void:
	if hp <= 0:
		return
	var player: Node2D = _world.player
	var to_player: Vector2 = player.global_position - global_position
	# a long animal reaches further to its sides than up or down the screen
	var reach := float(def.get("reach", CONTACT_RANGE)) * lerpf(0.7, 1.0, absf(to_player.normalized().x))
	var near: bool = to_player.length() < float(def["range"]) * _world.weather.here("sight")
	chews = maxf(0.0, chews - delta)
	var lured: bool = hp == max_hp and (def.has("tame") and _world.keeping.lures(position) or def.has("comes") and _world.companions.lures(self))
	var calm := lured or trust > 0
	if calm:
		_scared = 0.0
	var hunting: bool = hunts() and not calm and not player.dead and not _world.in_safe_zone(player.global_position)
	if _rests(delta, hunting and to_player.length() < float(def.get("sleeps", 0.0)) and not _world.apart(level, global_position)):
		return
	_hit_cd = maxf(0.0, _hit_cd - delta)
	_think -= delta
	var speed := float(def["wander"])
	if def["behaviour"] == "flee" and near and not calm:
		_startle()
	if _scared > 0.0 and def["behaviour"] == "flee":
		_scared -= delta
		speed = float(def["speed"])
		if _think <= 0.0:
			_think = 0.3
			_dir = (-to_player).normalized().rotated(randf_range(-0.7, 0.7))
	elif is_attacking():
		_dir = Vector2.ZERO
	elif hunting and def["behaviour"] == "spit" and (near or _scared > 0.0):
		_scared -= delta
		speed = float(def["speed"])
		_dir = _shooting_place(to_player)
		if _hit_cd <= 0.0 and near and _clear_shot():
			_hit_cd = Balance.num("spitter", "cooldown")
			_face(to_player)
			_dir = Vector2.ZERO
			_start_attack()
	elif hunting and (near or _scared > 0.0):
		_scared -= delta
		speed = float(def["speed"])
		_dir = to_player.normalized() if to_player.length() > reach * 0.8 else Vector2.ZERO
		if to_player.length() <= reach and _hit_cd <= 0.0:
			_hit_cd = HIT_COOLDOWN
			_face(to_player)
			_dir = Vector2.ZERO
			_start_attack()
	elif chews > 0.0:
		_dir = Vector2.ZERO
	elif lured:   # comes to what you hold, see keeping.gd
		speed = maxf(speed, LURED_SPEED)
		_dir = to_player.normalized() if to_player.length() > CLOSE else Vector2.ZERO
		_face(to_player)
	elif travels != Vector2.ZERO and trust == 0:
		speed *= trek
		_travel(delta)
	elif _think <= 0.0:
		_think = randf_range(0.8, 2.0)
		_dir = Vector2.ZERO if randf() < 0.5 else Vector2.from_angle(randf() * TAU)
		var leader: Variant = herd[0] if not herd.is_empty() else null
		if is_instance_valid(leader) and leader != self and position.distance_to(leader.position) > STRAY:
			_dir = position.direction_to(leader.position)
	var spits: bool = def["behaviour"] == "spit"
	if _attack_lands(delta, to_player.length(), INF if spits else reach) and hunting:
		if spits:
			_shoot(damage * Difficulty.damage_scale(_world.difficulty_level()), float(def["range"]), Color(def["shot"]))
		else:
			touched_player.emit(damage, global_position)
	_move(_dir * speed * delta)
	_face(_dir)
	if chews > 0.0 and not is_attacking():
		_show("windup", 0.3 if fmod(chews, 0.5) > 0.25 else 0.9)   # its head goes up and down
	else:
		_pose(delta, _dir != Vector2.ZERO)


## On its way with the herd. Where it can't go on, it walks round.
func _travel(delta: float) -> void:
	_around -= delta
	_trek_wait -= delta
	if _trek_wait <= 0.0:
		if position.distance_to(_trek_from) < 5.0:
			_around = randf_range(0.6, 1.4)
			_dir = travels.orthogonal() * (1.0 if randf() < 0.5 else -1.0)
		_trek_from = position
		_trek_wait = 0.5
	if _around <= 0.0:
		_dir = travels


## Sleeps until something wakes it, and then takes a moment to get up. True meanwhile.
func _rests(delta: float, disturbed: bool) -> bool:
	if asleep and disturbed:
		_wake()
	if asleep:
		return true
	if _waking <= 0.0:
		return false
	_waking -= delta
	_show("die", clampf(_waking / WAKE_SECONDS, 0.0, 1.0))
	return true


func _wake() -> void:
	asleep = false
	_waking = WAKE_SECONDS
	queue_redraw()


## Which way one that shoots goes: back when crowded, closer without a clear shot.
func _shooting_place(to_player: Vector2) -> Vector2:
	if to_player.length() < Balance.num("spitter", "keep_away"):
		return -to_player.normalized()
	return Vector2.ZERO if _clear_shot() else to_player.normalized()


func _move(step: Vector2) -> void:
	for axis in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		var target: Vector2 = _world.bodies.carry(global_position, axis, null, level)
		if _world.bodies.creature_can_go(self, target) and not (hunts() and _world.in_safe_zone(target)):
			step_to(target)


## Health bar: always on hunters and elites, on harmless animals once hurt.
func _shows_bar() -> bool:
	return not asleep and (elite or hunts() or hp < max_hp)


func _on_hurt() -> void:
	if asleep:
		_wake()
	trust = 0   # and you start again
	_startle()
	_think = 0.0


## When one runs, all run.
func _startle() -> void:
	_scared = SCARED_SECONDS
	for one: Variant in herd:
		if is_instance_valid(one) and position.distance_to(one.position) < HEARS:
			one._scared = SCARED_SECONDS


func _die() -> void:
	killed.emit()
	_collapse()
