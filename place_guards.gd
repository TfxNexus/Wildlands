class_name PlaceGuards
extends RefCounted
## Who lives in a place underground (cave_places.gd): they are there when you come near, until its
## chest has been opened. Come back from far away and there are new ones.

const NEAR := 30       # tiles: outside the view, so nobody appears out of nothing
const FAR := 64
const SECONDS := 0.5

var _world: Node2D
var _awake := {}       # corner of a place -> true: its guards have come
var _wait := 0.0


func _init(world: Node2D) -> void:
	_world = world


func update(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _world.map == null or not _world.animals.enabled:
		return
	_wait = SECONDS
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	for corner: Vector2i in _awake.keys():
		if (corner - here).length() > FAR:
			_awake.erase(corner)
	var places: CavePlaces = _world.map.generator.places_of(here)
	var area := CavePlaces.area_of(here)
	for x in range(-1, 2):
		for y in range(-1, 2):
			var place := places.in_area(area + Vector2i(x, y))
			if not place.is_empty() and not _awake.has(place["at"]) and _is_near(place, here):
				_awake[place["at"]] = true
				_call_up(place)


func _is_near(place: Dictionary, here: Vector2i) -> bool:
	var away: Vector2i = place["at"] + CavePlaces.size_of(place["def"]) / 2 - here
	return maxi(absi(away.x), absi(away.y)) <= NEAR


func _call_up(place: Dictionary) -> void:
	var chests := CavePlaces.cells_of(place, CavePlaces.CHEST)
	for cell in chests:
		_world.map.ensure(cell)
	if not chests.any(func(cell: Vector2i) -> bool: return _world.get_tile(cell) == _world.T.CAVE_CHEST):
		return
	for cell in CavePlaces.cells_of(place, CavePlaces.GUARD):
		_world.map.ensure(cell)
		_world.animals.spawn_at(cell, place["def"]["guard"], false, true)
