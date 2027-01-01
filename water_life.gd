class_name WaterLife
extends Node
## Keeps a few creatures in the water around the player (2.0): shoals in ponds and the
## sea, turtles and jellyfish at sea, sharks in deep sea. Which kinds can appear is in
## data/water_creatures.json. Resolves hits on them. Water life is not saved.

signal killed(creature: Dictionary, elite: bool, at: Vector2)
signal touched_player(amount: float, from: Vector2)
signal poisoned(seconds: float)

const PATH := "res://data/water_creatures.json"

const MAX_CREATURES := 6         # in the Close view; a wider one has more
const SPAWN_INTERVAL := 3.0
const SURFACE_SHARE := 0.4       # how often a shoal rises from the deep in view instead
const SURFACE_MIN_DIST := 110.0
const SURFACE_MAX_DIST := 240.0
const SURFACE_SECONDS := 1.5
const SPAWN_TRIES := 6
const SHOAL_REACH := 28.0       # px: a float this close to a shoal always gets a bite
const ATTACK_REACH := 12.0
const ATTACK_RADIUS := 14.0

var _world
var _list: Array[WaterCreature] = []
var enabled := true  # creative mode can stop new ones from coming
var _timer := 0.0
var _defs := {}  # id -> entry of water_creatures.json


static func defs() -> Array:
	return ItemDefs.load_json(PATH)


## The entries that can appear in this water ("pond" or "sea") at this depth
## (tiles to land, 99 for open water, as world.water_depth() gives it).
static func options(water: String, depth: int) -> Array:
	return defs().filter(func(e: Dictionary) -> bool:
		return water in e["waters"] and depth >= int(e.get("spawn_depth", 1)))


## Picks one id from `choices` by weight. `roll` (0 to 1) is for tests.
static func pick(choices: Array, roll: float = -1.0) -> String:
	var total := 0.0
	for e: Dictionary in choices:
		total += float(e["weight"])
	var at := (randf() if roll < 0.0 else roll) * total
	for e: Dictionary in choices:
		at -= float(e["weight"])
		if at <= 0.0:
			return String(e["id"])
	return "" if choices.is_empty() else String(choices.back()["id"])


func setup(world) -> void:
	_world = world
	for entry: Dictionary in defs():
		_defs[entry["id"]] = entry


func has_kind(kind: String) -> bool:
	return _defs.has(kind)


func _process(delta: float) -> void:
	for c in all():
		if c.global_position.distance_to(_world.player.global_position) > ViewZoom.far_distance():
			c.queue_free()
	_timer += delta
	if not enabled or _timer < SPAWN_INTERVAL:
		return
	_timer = 0.0
	if _world.is_over() or all().size() >= ViewZoom.crowd(MAX_CREATURES):
		return
	if Levels.is_cave(_world.world_to_cell(_world.player.global_position)):
		return  # caves have their own life
	# creatures swim in from outside the view; shoals may also fade up from below, or a
	# pond you can see all of would never have any
	var rises := randf() < SURFACE_SHARE
	for i in SPAWN_TRIES:
		var at := ViewZoom.outside(ViewZoom.centre_of(_world))
		if rises:
			at = _world.player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(SURFACE_MIN_DIST, SURFACE_MAX_DIST)
		var cell: Vector2i = _world.open_air(at)
		if _world.get_tile(cell) != _world.T.WATER or Levels.is_cave(cell):
			continue
		# one look at the size of this water per spawn, as the search can be long
		var water := "sea" if _world._actions.reaches_open_sea(cell) else "pond"
		var choices := options(water, _world.water_depth(cell))
		if _world.beacons.shines_on(cell):   # no sharks in the light of a lighthouse
			choices = choices.filter(func(e: Dictionary) -> bool: return e["behaviour"] != "chase")
		if rises:
			choices = choices.filter(func(e: Dictionary) -> bool: return e["behaviour"] == "shoal")
		var kind := pick(choices)
		var made := spawn_at(cell, kind) if kind != "" else null
		if rises and made != null:
			made.modulate.a = 0.0
			made.create_tween().tween_property(made, "modulate:a", 1.0, SURFACE_SECONDS)
		return


## The living water creatures, shoals included (freed ones are dropped from the list).
func all() -> Array[WaterCreature]:
	var alive: Array[WaterCreature] = []
	for c in _list:
		if is_instance_valid(c) and not c.is_dying() and not c.is_queued_for_deletion():
			alive.append(c)
	_list = alive
	return _list


## The ones a swing or an arrow can hit (not shoals).
func hittable() -> Array[WaterCreature]:
	var out: Array[WaterCreature] = []
	for c in all():
		if c.is_hittable() and not c.is_dying():
			out.append(c)
	return out


## Spawns a creature on a water cell deep enough for it. Returns it, or null.
func spawn_at(cell: Vector2i, kind: String) -> WaterCreature:
	if not _defs.has(kind):
		return null
	var c := WaterCreature.new()
	c.setup(_world, _defs[kind])
	var pos: Vector2 = _world.cell_to_world(cell)
	if not c.can_swim(pos):
		c.free()
		return null
	c.position = pos
	c.killed.connect(func() -> void: killed.emit(c.def, c.elite, c.position))
	c.touched_player.connect(func(amount: float, from: Vector2) -> void:
		touched_player.emit(amount * Difficulty.damage_scale(_world.difficulty_level()), from)
		if c.def.has("poison"):
			poisoned.emit(float(c.def["poison"])))
	_world.add_child(c)
	_list.append(c)
	return c


## Creative: a creature on the closest water around the player that suits it.
func spawn_near(kind: String) -> WaterCreature:
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	for reach in range(2, 13):
		for x in range(-reach, reach + 1):
			for y in [-reach, reach]:
				for cell: Vector2i in [here + Vector2i(x, y), here + Vector2i(y, x)]:
					var made := spawn_at(cell, kind)
					if made != null:
						return made
	return null


## The shoal closest to a point, if one is within reach of it, or null.
func shoal_near(point: Vector2) -> WaterCreature:
	var best: WaterCreature = null
	var best_d := SHOAL_REACH
	for c in all():
		if c.behaviour() == "shoal" and not c.is_dying() and c.global_position.distance_to(point) <= best_d:
			best = c
			best_d = c.global_position.distance_to(point)
	return best


## Hits every water creature in front of `origin`. Returns how many were hit.
func attack(origin: Vector2, facing: Vector2i, damage: int) -> int:
	return Creature.hit_all(hittable(), origin, origin + Vector2(facing).normalized() * ATTACK_REACH, ATTACK_RADIUS, damage)


## Everything in the water fades away.
func clear() -> void:
	for c in all():
		c.scatter()
