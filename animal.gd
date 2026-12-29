class_name Animal
extends Creature
## A wild creature. Stats come from data/creatures.json: rabbits flee, the others
## attack if you come close. The world (parent) provides bodies, in_safe_zone() and `player`.

signal killed
signal touched_player(amount: float, from: Vector2)

const SCARED_SECONDS := 2.0   # keeps running this long after being startled
const HIT_COOLDOWN := 1.2

var def: Dictionary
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


func _ready() -> void:
	_dress(String(def["id"]))
	var size: Array = def.get("body", [10, 6])
	body = Vector2(size[0], size[1])
	add_child(ContactShadow.new(int(def.get("shadow", 14)), 1.0))
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	if hp <= 0:
		return
	var player: Node2D = _world.player
	var to_player: Vector2 = player.global_position - global_position
	# a long animal reaches further to its sides than up or down the screen
	var reach := float(def.get("reach", CONTACT_RANGE)) * lerpf(0.7, 1.0, absf(to_player.normalized().x))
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
	elif is_attacking():
		_dir = Vector2.ZERO
	elif hunts and (near or _scared > 0.0):
		_scared -= delta
		speed = float(def["speed"])
		_dir = to_player.normalized() if to_player.length() > reach * 0.8 else Vector2.ZERO
		if to_player.length() <= reach and _hit_cd <= 0.0:
			_hit_cd = HIT_COOLDOWN
			_face(to_player)
			_dir = Vector2.ZERO
			_start_attack()
	elif _think <= 0.0:
		_think = randf_range(0.8, 2.0)
		_dir = Vector2.ZERO if randf() < 0.5 else Vector2.from_angle(randf() * TAU)
	if _attack_lands(delta, to_player.length(), reach) and hunts:
		touched_player.emit(damage, global_position)
	_move(_dir * speed * delta)
	_face(_dir)
	_pose(delta, _dir != Vector2.ZERO)


func _move(step: Vector2) -> void:
	for axis in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		var target: Vector2 = _world.bodies.carry(global_position, axis, null, level)
		if _world.bodies.creature_can_go(self, target) and not (def["behaviour"] == "chase" and _world.in_safe_zone(target)):
			step_to(target)


## Health bar: always on hunters and elites, on harmless animals once hurt.
func _shows_bar() -> bool:
	return elite or def["behaviour"] == "chase" or hp < max_hp


func _on_hurt() -> void:
	_scared = SCARED_SECONDS
	_think = 0.0


func _die() -> void:
	killed.emit()
	_collapse()
