class_name Companion
extends Creature
## The picture of an animal that comes along (3.4, D-163): it follows you or waits where you said, and
## does its job. What it is is in `one`, an entry of GameState.company; companions.gd makes this
## node. Nothing can hurt it and nothing hunts it.

const NEAR := 30.0         # px it stays from you, and more for each one behind it
const ROW := 15.0
const STROLL := 3          # tiles from where it waits
const WALK := 0.3          # of its speed, on its own
const LOST := 230.0        # px: further away it turns up beside you
const STUCK_SECONDS := 1.4
const WARN_SECONDS := 1.1  # its sign
const BITE_SECONDS := 1.1
const BITE_REACH := 15.0
const INK := Color("1d1626")

var one: Dictionary
var place := 0             # its place in the row behind you

var _kind: Dictionary
var _want := Vector2.ZERO
var _wait := 0.0
var _stuck := 0.0
var _bite := 0.0
var _warned := 0.0         # seconds the sign still shows
var _knows := false        # it has warned of what is near


func setup(world, entry: Dictionary) -> void:
	_world = world
	one = entry
	hp = 1
	_kind = Companions.kind(one)
	position = one["at"]
	level = one["level"]
	_want = position


func _ready() -> void:
	dress_up()
	body = Vector2(_kind["body"][0], _kind["body"][1])
	add_child(ContactShadow.new(int(_kind["shadow"]), 1.0))
	add_child(_sprite)


func dress_up() -> void:
	_dress(Companions.sheet_of(one))


func _shows_bar() -> bool:
	return false


func _physics_process(delta: float) -> void:
	var away: float = position.distance_to(_world.player.position)
	_bite = maxf(0.0, _bite - delta)
	if _warned > 0.0:
		_warned -= delta
		queue_redraw()
	if not one["stays"] and _is_lost(away) and _world.companions.bring(self):
		return
	var goal: Variant = null if one["stays"] else _job(delta)
	var near := 5.0
	var speed := float(_kind["speed"])
	if goal == null:
		if one["stays"] or _world.player.boating:
			goal = _strolls(delta)
			near = 3.0
			speed *= WALK
		else:
			goal = _world.player.position
			near = NEAR + ROW * place
			if away < near + 26.0:
				speed *= 0.7
			elif away > 120.0:
				speed *= 1.5
	var way: Vector2 = position.direction_to(goal) if position.distance_to(goal) > near else Vector2.ZERO
	var before := position
	if way != Vector2.ZERO:
		for axis: Vector2 in [Vector2(way.x, 0.0), Vector2(0.0, way.y)]:
			var target: Vector2 = _world.bodies.carry(global_position, axis * speed * delta, null, level)
			if _world.bodies.creature_can_go(self, target):
				step_to(target)
		_face(way)
	one["at"] = position
	one["level"] = level
	_stuck = _stuck + delta if way != Vector2.ZERO and position.distance_to(before) < speed * delta * 0.3 else 0.0
	_pose(delta * clampf(speed / 60.0, 0.6, 1.6), position != before)


## Too far behind, on another level, or with something in its way.
func _is_lost(away: float) -> bool:
	return away > LOST or _world.apart(level, position) or (_stuck > STUCK_SECONDS and away > NEAR + ROW * place + 20.0) \
		or (_stuck > 0.4 and _is_wedged())


## In a spot it can't take a step from, such as the face of a cliff.
func _is_wedged() -> bool:
	return [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN].all(func(way: Vector2) -> bool: return not _world.bodies.creature_can_go(self, position + way * 2.0))


## Where its job takes it now, or null.
func _job(delta: float) -> Variant:
	match _kind.get("job", ""):
		"guard":
			return _guard()
		"fetch":
			return _fetch()
	return null


## Growls once when something that hunts comes near you, and goes for it when it is close.
func _guard() -> Variant:
	var foe: Creature = _world.companions.danger()
	if foe == null:
		_knows = false
		return null
	if not _knows:
		_knows = true
		_warned = WARN_SECONDS
		_world.audio.play("growl")
	if foe.position.distance_to(_world.player.position) > Balance.num("companion", "bites_from"):
		return null
	if position.distance_to(foe.position) <= BITE_REACH + foe.hit_radius:
		if _bite <= 0.0:
			_bite = BITE_SECONDS
			_face(foe.position - position)
			_start_attack()
			foe.hurt(int(_kind["bite"]), foe.position - position)
	_attack_lands(get_physics_process_delta_time(), 0.0, 0.0)
	return foe.position


## Picks up what lies further away than you reach.
func _fetch() -> Variant:
	var best: Drops.Drop = null
	for drop: Drops.Drop in _world.drops.list():
		if drop.thrown or drop.pulled or not drop.landed() or drop.wait > 0.0 or drop.position.distance_to(_world.player.position) > Balance.num("companion", "fetches_from") \
				or _world.drops.room(drop.id) <= 0:
			continue
		if best == null or position.distance_to(drop.position) < position.distance_to(best.position):
			best = drop
	if best == null:
		return null
	if position.distance_to(best.position) < 12.0 or _stuck > 0.5:
		best.pulled = true   # and off it flies, into your bag
		_stuck = 0.0
		return null
	return best.position


## Somewhere near where you left it.
func _strolls(delta: float) -> Vector2:
	if position.distance_to(_want) < 4.0 or _stuck > 0.6:
		_want = position
		_stuck = 0.0
		_wait -= delta
		if _wait <= 0.0:
			_wait = randf_range(2.0, 6.0)
			var middle: Vector2 = one["spot"] if one["stays"] else position
			var cell: Vector2i = _world.cell_on(middle, 0) + Vector2i(randi_range(-STROLL, STROLL), randi_range(-STROLL, STROLL))
			if _world.is_open(Levels.on(cell, mini(level, 0))):
				_want = _world.cell_to_world(cell)
	return _want


## A sign above its head while it growls.
func _draw() -> void:
	if _warned <= 0.0:
		return
	var at := Vector2(-1.0, roundf(bar_y - 5.0))
	draw_rect(Rect2(at + Vector2(-1, -1), Vector2(4, 11)), INK)
	draw_rect(Rect2(at, Vector2(2, 5)), GOLD)
	draw_rect(Rect2(at + Vector2(0, 7), Vector2(2, 2)), GOLD)
