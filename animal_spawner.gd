class_name AnimalSpawner
extends Node
## Keeps a few creatures around the player (which kind depends on the biome) and resolves
## attacks on them. Wildlife is not saved.

signal animal_killed(creature: Dictionary, elite: bool, at: Vector2)
signal animal_touched_player(amount: float, from: Vector2)
signal animal_poisoned(seconds: float)

const PATH := "res://data/creatures.json"

const MAX_ANIMALS := 5
const SPAWN_INTERVAL := 4.0
const SPAWN_MIN_DIST := 170.0
const SPAWN_MAX_DIST := 260.0
const CAVE_MIN_DIST := 130.0
const FAR_DISTANCE := 420.0
const ATTACK_REACH := 12.0
const ATTACK_RADIUS := 14.0

var _world
var _animals: Array[Animal] = []
var _timer := 0.0
var _defs := {}  # id -> entry of creatures.json


func setup(world) -> void:
	_world = world
	for entry: Dictionary in ItemDefs.load_json(PATH):
		_defs[entry["id"]] = entry


## The creature that lives in a biome, or "" if none does.
func kind_for(biome: String) -> String:
	var kinds: Array = _defs.keys().filter(func(id: String) -> bool: return _defs[id]["biome"] == biome)
	return "" if kinds.is_empty() else String(kinds.pick_random())


func _process(delta: float) -> void:
	for a in animals():
		if a.global_position.distance_to(_world.player.global_position) > FAR_DISTANCE:
			a.queue_free()
	_timer += delta
	if _timer < SPAWN_INTERVAL or _animals.size() >= MAX_ANIMALS:
		return
	_timer = 0.0
	var under: bool = CaveGenerator.is_under(_world.world_to_cell(_world.player.global_position))
	var cell := Vector2i.ZERO
	for attempt in (8 if under else 1):  # much of a cave is rock, so look harder
		var offset := Vector2.from_angle(randf() * TAU) \
			* randf_range(CAVE_MIN_DIST if under else SPAWN_MIN_DIST, SPAWN_MAX_DIST)
		cell = _world.world_to_cell(_world.player.global_position + offset)
		if not under or (_world.can_spawn_at(cell) and not _world.lights.torch_lit(_world.ground.map_to_local(cell))):
			break
		cell = _world.world_to_cell(_world.player.global_position)  # a cell nothing can spawn on
	if under and _world.lights.torch_lit(_world.ground.map_to_local(cell)):
		return
	var kind := kind_for(TileDefs.get_def(_world.get_tile(cell)).get("biome", ""))
	if kind != "":
		# only hunters come as elites
		var elite: bool = _defs[kind]["behaviour"] == "chase" and Creature.roll_elite(_world.difficulty_level())
		spawn_at(cell, kind, elite)


## The living animals (freed ones are dropped from the list).
func animals() -> Array[Animal]:
	var alive: Array[Animal] = []
	for a in _animals:
		if is_instance_valid(a) and not a.is_queued_for_deletion():
			alive.append(a)
	_animals = alive
	return _animals


## Spawns a creature on a walkable cell outside any safe zone. Returns it, or null.
func spawn_at(cell: Vector2i, kind: String = "rabbit", elite: bool = false) -> Animal:
	var pos: Vector2 = _world.ground.map_to_local(cell)
	if not _world.can_spawn_at(cell) or cell == _world.world_to_cell(_world.player.position):
		return null
	var a := Animal.new()
	a.setup(_world, _defs[kind])
	a.position = pos
	a.killed.connect(func() -> void: animal_killed.emit(a.def, a.elite, a.position))
	a.touched_player.connect(func(amount: float, from: Vector2) -> void:
		animal_touched_player.emit(amount * Difficulty.damage_scale(_world.difficulty_level()), from)
		if a.def.has("poison"):
			animal_poisoned.emit(float(a.def["poison"])))
	if elite:
		a.make_elite()
	_world.add_child(a)
	_animals.append(a)
	return a


## Hits every animal in front of `origin`. Returns how many were hit.
func attack(origin: Vector2, facing: Vector2i, damage: int) -> int:
	return Creature.hit_all(animals(), origin, origin + Vector2(facing) * ATTACK_REACH, ATTACK_RADIUS, damage)
