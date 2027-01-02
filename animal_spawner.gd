class_name AnimalSpawner
extends Node
## Keeps a few creatures around the player (which kind depends on the biome) and resolves
## attacks on them. Wildlife is not saved.

signal animal_killed(creature: Dictionary, elite: bool, at: Vector2)
signal animal_touched_player(amount: float, from: Vector2)
signal animal_poisoned(seconds: float)

const PATH := "res://data/creatures.json"

const MAX_ANIMALS := 5  # in the Close view; a wider one has more
const SPAWN_INTERVAL := 4.0
const ATTACK_REACH := 12.0
const ATTACK_RADIUS := 14.0

var _world
var _animals: Array[Animal] = []
var enabled := true  # creative mode can stop new ones from coming
var _timer := 0.0
var _defs := {}  # id -> entry of creatures.json


func setup(world) -> void:
	_world = world
	for entry: Dictionary in ItemDefs.load_json(PATH):
		_defs[entry["id"]] = entry


## A creature that lives in a biome, or "" if none does. In the caves and the Deeps every region
## has its own (D-121); caves without regions, as on old islands, have those marked "old_caves".
## So has every kind of island chain (D-150).
func kind_for(biome: String, region: String = "", isle: String = "") -> String:
	var kinds: Array = _defs.keys().filter(func(id: String) -> bool:
		var def: Dictionary = _defs[id]
		if isle != "":
			return def.get("isle", "") == isle
		return (def["biome"] == biome or biome in def.get("also", [])) and (not def.has("region") or (def["region"] == region if region != "" else def.has("old_caves"))))
	var all := 0.0
	for id: String in kinds:
		all += float(_defs[id].get("often", 1.0))   # some are rarer than others
	var at := randf() * all
	for id: String in kinds:
		at -= float(_defs[id].get("often", 1.0))
		if at <= 0.0:
			return id
	return ""


## Some never come alone: "herd" says how many follow, and which kind leads them.
func _bring_herd(first: Animal, cell: Vector2i) -> void:
	var of: Dictionary = first.def.get("herd", {})
	if of.is_empty():
		return
	first.herd = [first]
	for i in randi_range(of["size"][0], of["size"][1]):
		for attempt in 5:
			var one := spawn_at(cell + Vector2i(randi_range(-3, 3), randi_range(-2, 2)), of["kind"])
			if one != null:
				first.herd.append(one)
				one.herd = first.herd
				break


## The name of the region of the caves or the Deeps a cell is in, or "".
func region_at(cell: Vector2i) -> String:
	var regions: CaveRegions = _world.regions_of(cell)
	if regions == null:
		return ""
	return (CaveRegions.DEEP_NAMES if Levels.is_deep(cell) else CaveRegions.NAMES)[regions.at(cell)]


func _process(delta: float) -> void:
	for a in animals():
		if a.global_position.distance_to(_world.player.global_position) > ViewZoom.far_distance():
			a.queue_free()
	_timer += delta
	if not enabled or _timer < SPAWN_INTERVAL or _crowd() >= ViewZoom.crowd(MAX_ANIMALS):
		return
	_timer = 0.0
	var under: bool = Levels.is_cave(_world.world_to_cell(_world.player.global_position))
	var cell := Vector2i.ZERO
	for attempt in (8 if under else 1):  # much of a cave is rock, so look harder
		cell = _world.open_air(ViewZoom.outside(ViewZoom.centre_of(_world)))
		if not under or (_world.can_spawn_at(cell) and not _world.lights.torch_lit(_world.cell_to_world(cell))):
			break
		cell = _world.world_to_cell(_world.player.global_position)  # a cell nothing can spawn on
	if under and _world.lights.torch_lit(_world.cell_to_world(cell)):
		return
	var kind := kind_for(_world.biome_at(cell), region_at(cell), _world.isles.kind_at(cell))
	if kind != "":
		# only hunters come as elites
		var elite: bool = _defs[kind]["behaviour"] != "flee" and Creature.roll_elite(_world.difficulty_level())
		var made := spawn_at(cell, kind, elite)
		if made != null:
			_bring_herd(made, cell)


## How many there are for the limit. A herd counts as two, or it would leave no room for others.
func _crowd() -> int:
	return _animals.filter(func(one: Animal) -> bool: return one.herd.find(one) < 2).size()


## The living animals (freed ones are dropped from the list).
func animals() -> Array[Animal]:
	var alive: Array[Animal] = []
	for a in _animals:
		if is_instance_valid(a) and not a.is_dying() and not a.is_queued_for_deletion():
			alive.append(a)
	_animals = alive
	return _animals


## Spawns a creature on a walkable cell outside any safe zone. Returns it, or null.
func spawn_at(cell: Vector2i, kind: String = "rabbit", elite: bool = false, lives_there: bool = false) -> Animal:
	var pos: Vector2 = _world.cell_to_world(cell)
	cell = _world.heights.real(cell)
	if not (_world.can_spawn_at(cell) or lives_there and _world.is_open(cell)) or cell == _world.world_to_cell(_world.player.position):
		return null
	var a := Animal.new()
	a.setup(_world, _defs[kind])
	a.position = pos
	a.level = Levels.of(cell)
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
	return Creature.hit_all(animals(), origin, origin + Vector2(facing).normalized() * ATTACK_REACH, ATTACK_RADIUS, damage)
