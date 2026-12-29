class_name Ledges
extends RefCounted
## Hopping down (2.5): walk against an edge for a moment and you jump to the ground below.
## Nobody can climb back up a cliff: that takes a ramp.

const PUSH_SECONDS := 0.28   # so nobody falls off by accident
const HOP_SECONDS := 0.26
const HOP_MORE := 0.08       # for each tile beyond two
const HOP_HEIGHT := 7.0
const REACH := 4             # cells looked at: a southern edge has its face in between

var hopping := false

var _world: Node2D
var _pushed := 0.0
var _way := Vector2i.ZERO


func _init(world: Node2D) -> void:
	_world = world


## Called while the player walks. `stuck` is true when the way is closed.
func push(way: Vector2i, stuck: bool, delta: float) -> void:
	if not _world.heights.hilly or hopping:
		return
	if not stuck or way == Vector2i.ZERO or way != _way:
		_way = way
		_pushed = 0.0
		return
	_pushed += delta
	if _pushed >= PUSH_SECONDS:
		_pushed = 0.0
		hop(way)


## Where a hop this way would land, or Vector2.INF if there is no way down.
func landing(way: Vector2i) -> Vector2:
	var from: Vector2 = _world.player.position
	var here: Vector2i = _world.world_to_cell(from)
	if _world.heights.is_face(here) or _world.heights.way(here) != Vector2i.ZERO or _world.player.boating:
		return Vector2.INF
	var middle: Vector2 = _world.cell_to_world(here)
	for i in range(1, REACH):
		var cell := here + way * i
		if _world.heights.is_cliff(cell):
			continue
		if _world.heights.way(cell) != Vector2i.ZERO or _world.heights.at(cell) >= _world.heights.at(here):
			return Vector2.INF
		var spot := middle + Vector2(way * i) * 16.0
		var beside := Vector2(from.x if way.x == 0 else spot.x, from.y if way.y == 0 else spot.y)
		var drop := Vector2(0, Slope.CLIFF if way.x != 0 and _world.heights.face == 2 else 0.0)
		for place: Vector2 in [beside + drop, spot + drop, beside, spot]:  # beside a tall cliff you land lower
			if _world.heights.at(_world.world_to_cell(place)) == _world.heights.at(cell) and _world.is_walkable(place) and _world.can_move_to(place):
				return place
		return Vector2.INF
	return Vector2.INF


func hop(way: Vector2i) -> bool:
	var to := landing(way)
	if hopping or to == Vector2.INF:
		return false
	hopping = true
	_world.player.hop(to, HOP_HEIGHT, HOP_SECONDS + HOP_MORE * maxf(0.0, _world.player.position.distance_to(to) / 16.0 - 2.0))
	_world.audio.play("chop")
	return true


func landed() -> void:
	hopping = false
	_world.effects.puff(_world.world_to_cell(_world.player.position))
