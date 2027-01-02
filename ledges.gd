class_name Ledges
extends RefCounted
## Hopping down (2.5): walk against an edge for a moment and you jump to the ground below.
## Nobody can climb back up a cliff: that takes a slope, and its low half you can enter from
## the side.

const PUSH_SECONDS := 0.28   # so nobody falls off by accident
const HOP_SECONDS := 0.26
const HOP_MORE := 0.08       # for each tile beyond two
const HOP_HEIGHT := 7.0
const REACH := 100           # px looked at: a southern edge has its face in between
const SPARE := 8             # px past the first low ground, so your feet are clear of the edge
const STEP_UP := 28          # px: over the low side of a slope
const STEP_SECONDS := 0.08   # that takes less of a push

var hopping := false

var _world: Node2D
var _pushed := 0.0
var _way := Vector2i.ZERO


func _init(world: Node2D) -> void:
	_world = world


## Called while the player walks. `stuck` is true when the way is closed.
func push(way: Vector2i, stuck: bool, delta: float) -> void:
	if _world.level < 0:
		_push_into_chasm(way, stuck, delta)
		return
	if not _world.heights.hilly or hopping or _world.level != 0:
		return
	if not stuck or way == Vector2i.ZERO or way != _way:
		_way = way
		_pushed = 0.0
		return
	_pushed += delta
	var galloping: bool = _world.companions.is_riding() and _world.player.sprint_scale > 1.2   # it knows what it is doing
	var up: bool = _pushed >= STEP_SECONDS and _world.bodies.player_height() < _height_of(landing(way))
	if _pushed >= PUSH_SECONDS or galloping or up:
		_pushed = 0.0
		hop(way)


## In the caves: keep walking against a chasm and you jump. You are warned first.
func _push_into_chasm(way: Vector2i, stuck: bool, delta: float) -> void:
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	if not stuck or way == Vector2i.ZERO or way != _way or _world.player.boating \
			or _world.get_tile(here + way) != TileDefs.id_of("CHASM"):
		_way = way
		_pushed = 0.0
		return
	var before := _pushed
	_pushed += delta
	if before < PUSH_SECONDS and _pushed >= PUSH_SECONDS:
		_world.hud.toast("A long way down. Keep walking to jump" if not Levels.is_deep(here) else "You can't see the bottom")
	if _pushed >= Balance.num("chasm", "push_seconds") and not Levels.is_deep(here):
		_pushed = 0.0
		_world.caves.fall(here + way)


## Where a hop this way would land, or Vector2.INF if there is no way down. From the edge of a
## hill and from the sides of a slope you jump down; onto the low side of a slope you step up.
func landing(way: Vector2i) -> Vector2:
	var from: Vector2 = _world.player.position
	var heights: Heights = _world.heights
	var here: Vector2i = _world.world_to_cell(from)
	var on: Slope = _world.bodies.under_player()
	if _world.player.boating or (on != null and on.climb != Vector2i.MAX) or (on == null and (heights.is_face(here) or heights.way(here) != Vector2i.ZERO)):
		return Vector2.INF
	var mine: float = _world.bodies.player_height()
	if on == null:
		for px in range(4, STEP_UP, 2):
			var up := from + Vector2(way * px)
			var slope: Slope = heights.slope_at(_world.world_to_cell(up + Bodies.MIDDLE), up + Bodies.MIDDLE)
			if slope != null and slope.level == roundi(mine) and slope.is_low(up) and _world.bodies.has_room(up):
				return up
	if mine < 0.05:
		return Vector2.INF
	var high := mine - (on.level if on != null else heights.at(here) - 1)   # levels to fall
	for drop: float in [Slope.CLIFF * high, 0.0] if way.x != 0 and heights.face == 2 else [0.0]:
		var first := 0
		for px in range(4, REACH, 4):   # the nearest free spot, but not over a rock
			var place := from + Vector2(way * px) + Vector2(0, drop)
			var cell: Vector2i = _world.world_to_cell(place)
			if heights.is_cliff(cell) or heights.slope_at(cell, place + Bodies.MIDDLE) != null or (on != null and heights.slope_on(cell) == on and on.is_wall(place + Bodies.MIDDLE)):
				continue
			if heights.at(cell) >= mine:
				if first == 0:
					continue
				break
			first = px if first == 0 else first
			if px > first + SPARE:
				break
			for aside: float in [0.0, 6.0, -6.0]:
				var spot := place + Vector2(way.y, way.x).abs() * aside
				if _world.bodies.has_room(spot) and heights.at(_world.world_to_cell(spot)) < mine:
					return spot
	return Vector2.INF


func hop(way: Vector2i) -> bool:
	var to := landing(way)
	if hopping or to == Vector2.INF:
		return false
	hopping = true
	_world.player.behind = null
	_world.player.hop(to, HOP_HEIGHT, HOP_SECONDS + HOP_MORE * maxf(0.0, _world.player.position.distance_to(to) / 16.0 - 2.0))
	_world.audio.play("chop")
	return true


func _height_of(at: Vector2) -> float:
	return -1.0 if at == Vector2.INF else _world.heights.height_at(_world.world_to_cell(at), at)


func landed() -> void:
	hopping = false
	_world.effects.puff(_world.world_to_cell(_world.player.position))
