class_name AnimalSpawner
extends Node
## Keeps a few rabbits around the player and resolves attacks on them. Wildlife is not saved.

signal animal_killed

const MAX_ANIMALS := 5
const SPAWN_INTERVAL := 4.0
const SPAWN_MIN_DIST := 170.0
const SPAWN_MAX_DIST := 260.0
const FAR_DISTANCE := 420.0
const ATTACK_REACH := 12.0
const ATTACK_RADIUS := 14.0

var _world
var _animals: Array[Animal] = []
var _timer := 0.0


func setup(world) -> void:
	_world = world


func _process(delta: float) -> void:
	for a in animals():
		if a.global_position.distance_to(_world.player.global_position) > FAR_DISTANCE:
			a.queue_free()
	_timer += delta
	if _timer < SPAWN_INTERVAL or _animals.size() >= MAX_ANIMALS:
		return
	_timer = 0.0
	var offset := Vector2.from_angle(randf() * TAU) * randf_range(SPAWN_MIN_DIST, SPAWN_MAX_DIST)
	spawn_at(_world.world_to_cell(_world.player.global_position + offset))


## The living animals (freed ones are dropped from the list).
func animals() -> Array[Animal]:
	var alive: Array[Animal] = []
	for a in _animals:
		if is_instance_valid(a) and not a.is_queued_for_deletion():
			alive.append(a)
	_animals = alive
	return _animals


## Spawns a rabbit on a walkable cell. Returns it, or null.
func spawn_at(cell: Vector2i) -> Animal:
	var pos: Vector2 = _world.ground.map_to_local(cell)
	if not _world.is_walkable(pos):
		return null
	var a := Animal.new()
	a.setup(_world)
	a.position = pos
	a.killed.connect(func() -> void: animal_killed.emit())
	_world.add_child(a)
	_animals.append(a)
	return a


## Hits every animal in front of `origin`. Returns how many were hit.
func attack(origin: Vector2, facing: Vector2i, damage: int) -> int:
	var hits := 0
	var center := origin + Vector2(facing) * ATTACK_REACH
	for a in animals():
		if a.global_position.distance_to(center) <= ATTACK_RADIUS:
			a.hurt(damage)
			hits += 1
	return hits
