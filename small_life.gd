class_name SmallLife
extends Node
## Keeps birds, butterflies and frogs around the player (2.8, D-131). Which kinds live where is in
## data/small_life.json. They come from outside the view or out of the water, never out of nothing,
## and are not saved.

const PATH := "res://data/small_life.json"
const MOST := {"bird": 7, "butterfly": 4, "frog": 3}   # in the Close view; a wider one has more
const EVERY := 1.3             # seconds between two looks for a place
const TRIES := 10
const SHY := {"bird": 46.0, "butterfly": 16.0, "frog": 34.0}   # px: closer than this and it goes
const CALL := 70.0             # px: how far the others of a group see one fly up
const PASSING := [40.0, 95.0]  # seconds between flocks high in the air
const FLOCK := [5, 9]

static var _kinds: Array = []

var enabled := true
var _world: Node2D
var _all: Array[Critter] = []
var _wait := 0.0
var _flock_wait := randf_range(12.0, 40.0)


func _init(world: Node2D) -> void:
	_world = world


static func kinds() -> Array:
	if _kinds.is_empty():
		_kinds = ItemDefs.load_json(PATH)["kinds"]
	return _kinds


static func kind(id: String) -> Dictionary:
	for def: Dictionary in kinds():
		if def["id"] == id:
			return def
	return {}


## Those that live in a biome at this hour.
static func living(biome: String, night: bool) -> Array:
	return kinds().filter(func(def: Dictionary) -> bool:
		return biome in def["biomes"] and def.get("when", "") != ("day" if night else "night"))


static func picture(id: String) -> AtlasTexture:
	var made := AtlasTexture.new()
	made.atlas = load("res://assets/art/small_life.png")
	var cell := Rect2i(0, int(kind(id)["row"]) * Critter.CELL, Critter.CELL, Critter.CELL)
	var drawn := made.atlas.get_image().get_region(cell).get_used_rect()
	made.region = Rect2(cell.position + drawn.position, drawn.size)
	return made


func all() -> Array[Critter]:
	_all = _all.filter(func(one: Variant) -> bool: return is_instance_valid(one) and not (one as Critter).is_queued_for_deletion())
	return _all


func clear() -> void:
	for one in all():
		one.queue_free()


func _process(delta: float) -> void:
	if _world.level < 0:
		if not _all.is_empty():
			clear()
			_all.clear()
		return
	var player: Vector2 = _world.player.position
	var night: bool = _world.clock.is_night()
	for one in all():
		one.live(delta)
		var away := one.position.distance_to(player)
		if away > ViewZoom.far_distance():
			one.queue_free()
		elif one.state != "leave" and (away < float(SHY[one.def["does"]]) and one.high < Critter.OVER + 4.0 or one.is_done() and one.state == "ground" and not one.is_frog() \
				or night and one.def.get("when", "") == "day" and one.state != "pass"):
			startle(one, player)
	if not enabled:
		return
	_flock_wait -= delta
	if _flock_wait <= 0.0:
		_flock_wait = randf_range(PASSING[0], PASSING[1])
		if not night:
			pass_over()
	_wait -= delta
	if _wait <= 0.0:
		_wait = EVERY
		look_for_a_place()


## One gets up, and with it those of its group that are near.
func startle(one: Critter, from: Vector2) -> void:
	for other: Variant in one.group:
		if is_instance_valid(other) and (other as Critter).position.distance_to(one.position) < CALL:
			(other as Critter).leave(from)
	one.leave(from)


func _count(does: String) -> int:
	return all().filter(func(one: Critter) -> bool: return one.def["does"] == does and one.state != "pass").size()


## Somewhere in view where something could live that isn't here yet.
func look_for_a_place() -> bool:
	var half := ViewZoom.half_view() - Vector2(12, 12)
	var middle := ViewZoom.centre_of(_world)
	var missing: Array = MOST.keys().filter(func(does: String) -> bool: return _count(does) < ViewZoom.crowd(MOST[does]))
	if missing.is_empty():
		return false
	var does: String = missing.pick_random()
	for i in TRIES:
		var cell: Vector2i = _world.open_air(middle + Vector2(randf_range(-half.x, half.x), randf_range(-half.y, half.y)))
		var fitting := living(_world.biome_at(cell), _world.clock.is_night()).filter(func(def: Dictionary) -> bool: return def["does"] == does)
		if not fitting.is_empty() and _suits(cell, does):
			bring(fitting.pick_random(), cell)
			return true
	return false


func _suits(cell: Vector2i, does: String) -> bool:
	if does == "frog" and _water_beside(cell) == Vector2i.MAX or _world.cell_to_world(cell).distance_to(_world.player.position) < float(SHY[does]) + 26.0:
		return false
	return _world.can_spawn_at(cell)   # the dearest question last


func _water_beside(cell: Vector2i) -> Vector2i:
	for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if _world.get_tile(cell + way) == _world.T.WATER:
			return cell + way
	return Vector2i.MAX


## A group of a kind comes to a cell: birds from the sky outside the view, frogs out of the water.
func bring(def: Dictionary, cell: Vector2i) -> Array:
	var to: Vector2 = _world.cell_to_world(cell)
	var middle := ViewZoom.centre_of(_world)
	var side := -1.0 if to.x < middle.x else 1.0
	var from := Vector2(middle.x + side * (ViewZoom.half_view().x + 30.0), to.y + randf_range(-60.0, 20.0))
	var group: Array = []
	for i in randi_range(def["group"][0], def["group"][1]):
		var spot := to + (Vector2.from_angle(randf() * TAU) * randf_range(12.0, 30.0) * Vector2(1, 0.7) if i > 0 else Vector2.ZERO)
		var there: Vector2i = _world.open_air(spot)
		if i > 0 and (not _world.can_spawn_at(there) or _world.heights.at(there) != _world.heights.at(cell)):
			continue
		var one := Critter.new(_world, def)
		if one.is_frog():
			var water := _water_beside(there)
			if water == Vector2i.MAX:
				one.free()
				continue
			one.climb_out(_world.cell_to_world(water), spot)
		else:
			one.come(from + Vector2(side * 22.0 * i, randf_range(-16.0, 16.0)), spot)
		group.append(one)
		one.group = group
		_world.add_child(one)
		_all.append(one)
		one.live(0.0)
	return group


## One bird flies to a spot, whatever lives there (field_things.gd: crows after your crops).
func send(id: String, to: Vector2) -> Critter:
	var middle := ViewZoom.centre_of(_world)
	var one := Critter.new(_world, kind(id))
	one.group = [one]
	one.come(Vector2(middle.x + (-1.0 if to.x < middle.x else 1.0) * (ViewZoom.half_view().x + 30.0), to.y - randf_range(10.0, 60.0)), to)
	_world.add_child(one)
	_all.append(one)
	one.live(0.0)
	return one


## A flock in a V, high over the trees, on its way somewhere.
func pass_over() -> int:
	var fitting := kinds().filter(func(def: Dictionary) -> bool: return def.get("flock", false) and _world.biome_at(_world.open_air(_world.player.position)) in def["biomes"])
	var def: Dictionary = kind("gull") if fitting.is_empty() else fitting.pick_random()
	var side := -1.0 if randf() < 0.5 else 1.0
	var middle := ViewZoom.centre_of(_world)
	var way := Vector2(-side, randf_range(-0.35, 0.35)).normalized()
	var first := middle + Vector2(side * (ViewZoom.half_view().x + 30.0), randf_range(-0.5, 0.7) * ViewZoom.half_view().y - way.y * ViewZoom.half_view().x)
	var many := randi_range(FLOCK[0], FLOCK[1])
	for i in many:
		var one := Critter.new(_world, def)
		var row := (i + 1) / 2
		one.fly_over(first - way * row * 15.0 + way.orthogonal() * row * (11.0 if i % 2 == 0 else -11.0) + Vector2(randf_range(-2, 2), randf_range(-2, 2)), way)
		_world.add_child(one)
		_all.append(one)
		one.live(0.0)
	return many


## Creative mode: near you, on ground (or water) that suits it. False if there is none.
func spawn_near(id: String) -> bool:
	var def := kind(id)
	var here: Vector2i = _world.open_air(_world.player.position)
	for reach in range(3, 16):
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				if maxi(absi(x), absi(y)) == reach and _suits(here + Vector2i(x, y), def["does"]):
					return not bring(def, here + Vector2i(x, y)).is_empty()
	return false
