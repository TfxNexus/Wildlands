class_name WaterCreature
extends Creature
## A creature that lives in the water (2.0). Stats come from data/water_creatures.json.
## Shoals are something to see and to fish from. Turtles swim away from you. Jellyfish
## drift and sting a raft that bumps into them. Sharks keep to deeper water and hunt a
## raft, swimming off after each bite. None of them can leave the water, so on land
## you are safe from them. The world (parent) provides get_tile(), water_depth() and `player`.

signal killed
signal touched_player(amount: float, from: Vector2)

const HIT_COOLDOWN := 1.4
const BITE_RANGE := 14.0        # the raft is wider than a person
const RETREAT_SECONDS := 1.1    # how long a shark swims off after a bite
const FLEE_SECONDS := 2.0
const SCATTER_SECONDS := 0.6

var def: Dictionary
var _dir := Vector2.ZERO
var _think := 0.0
var _hit_cd := 0.0
var _flee := 0.0
var _retreat := 0.0


func setup(world, creature: Dictionary) -> void:
	_world = world
	def = creature
	hp = int(def["hp"])
	max_hp = hp
	damage = float(def["damage"])


func _ready() -> void:
	z_index = -1  # in the water: under the raft, the player and loot
	_dress(String(def["id"]))
	_sprite.self_modulate.a = float(def.get("fade", 1.0))  # partly under the surface
	add_child(_sprite)


func behaviour() -> String:
	return String(def["behaviour"])


## Shoals can't be hit: they only scatter.
func is_hittable() -> bool:
	return behaviour() != "shoal"


## True if this creature may swim at a point: water of its depth or more.
func can_swim(pos: Vector2) -> bool:
	var cell: Vector2i = _world.open_air(pos)
	return _world.get_tile(cell) == _world.T.WATER and _world.water_depth(cell) >= int(def.get("min_depth", 1))


func _physics_process(delta: float) -> void:
	advance(delta)


## One step of thinking and swimming (the tests call this directly).
func advance(delta: float) -> void:
	if _dying or hp <= 0:
		return
	var player: Node2D = _world.player
	var to_player: Vector2 = player.global_position - global_position
	var dist := to_player.length()
	var near := dist < float(def["range"])
	var aboard: bool = player.boating and not player.dead
	_hit_cd = maxf(0.0, _hit_cd - delta)
	_flee = maxf(0.0, _flee - delta)
	_retreat = maxf(0.0, _retreat - delta)
	_think -= delta
	var speed := float(def["wander"])
	if near and (behaviour() == "flee" or (behaviour() == "shoal" and aboard)):
		_flee = FLEE_SECONDS  # shoals only mind the raft, so you can fish from the shore
	if _flee > 0.0:
		speed = float(def["speed"])
		if _think <= 0.0:
			_think = 0.3
			_dir = (-to_player).normalized().rotated(randf_range(-0.7, 0.7))
	elif is_attacking():
		_dir = Vector2.ZERO
	elif behaviour() == "chase" and aboard and (near or _retreat > 0.0):
		speed = float(def["speed"])
		if _retreat > 0.0:
			if _think <= 0.0:
				_think = 0.4
				_dir = (-to_player).normalized().rotated(randf_range(-0.9, 0.9))
		else:
			_dir = to_player / dist if dist > _bite_range() * 0.6 else Vector2.ZERO
			if dist <= _bite_range() and _hit_cd <= 0.0:
				_hit_cd = HIT_COOLDOWN
				_face(to_player)
				_dir = Vector2.ZERO
				_start_attack()
	elif _think <= 0.0:
		_think = randf_range(1.0, 2.5)
		_dir = Vector2.ZERO if randf() < 0.35 else Vector2.from_angle(randf() * TAU)
	if behaviour() == "drift" and aboard and dist <= float(def["range"]) and _hit_cd <= 0.0:
		_hit_cd = HIT_COOLDOWN
		_start_attack()
	var struck := _attack_time < 0.0 or _landed
	if _attack_lands(delta, dist, maxf(_bite_range(), float(def["range"]) if behaviour() == "drift" else 0.0)) and aboard:
		touched_player.emit(damage, global_position)
	if not struck and _landed and behaviour() == "chase":
		_retreat = RETREAT_SECONDS   # it swims off, whether it got you or not
		_think = 0.0
	if not _move(_dir * speed * delta):
		_think = 0.0  # bumped into land or shallows: pick another way
	_face(_dir)
	_pose(delta * (0.6 if behaviour() == "drift" else 1.0), _dir != Vector2.ZERO or behaviour() == "shoal")


## A long boat can be bitten anywhere.
func _bite_range() -> float:
	return BITE_RANGE + _world.player.hull.x * 0.8 if _world.player.boating else BITE_RANGE


## Moves one axis at a time, staying in the water. False if it was blocked.
func _move(step: Vector2) -> bool:
	var clear_way := true
	for axis in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		if axis == Vector2.ZERO:
			continue
		if can_swim(global_position + axis):
			global_position += axis
		else:
			clear_way = false
	return clear_way


## Health bar on the ones that hurt, and on the others once hit.
func _shows_bar() -> bool:
	return is_hittable() and (elite or damage > 0.0 or hp < max_hp)


func _on_hurt() -> void:
	_think = 0.0
	if behaviour() != "chase":
		_flee = FLEE_SECONDS


func _die() -> void:
	killed.emit()
	_collapse()


## Fades away (a shoal that was fished, or Remove all creatures).
func scatter() -> void:
	if _dying:
		return
	_dying = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, SCATTER_SECONDS)
	tw.tween_callback(queue_free)
