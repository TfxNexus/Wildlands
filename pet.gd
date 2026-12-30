class_name Pet
extends Creature
## The picture of an animal you keep (2.9, D-135): it strolls around its house, comes to you when
## you hold something to eat, and goes in at night. What it is and needs is in `one`, an entry of
## GameState.kept; keeping.gd makes this node while you are near. Nothing can hurt it.

const STROLL := 4          # tiles from its house
const HURRY := 2.0         # times its speed then, and on the way to bed
const CLOSE := 28.0        # px it stays away from you
const AT_HOME := 12.0      # px from the door
const SEEN := 84.0         # px: you see what it is missing
const EATS := 0.9          # seconds it holds its head down

var one: Dictionary
var in_bed := false

var _kind: Dictionary
var _want := Vector2.ZERO
var _wait := 0.0
var _eating := 0.0
var _stuck := 0.0
var _sign := Sprite2D.new()


func setup(world, entry: Dictionary) -> void:
	_world = world
	one = entry
	hp = 1
	_kind = Keeping.kinds()[one["kind"]]
	position = one["at"]
	_want = position


func _ready() -> void:
	dress_up()
	add_child(ContactShadow.new(int(_kind["shadow"]) if one["age"] >= _kind["grows"] else 8, 1.0))
	add_child(_sprite)
	_sign.z_as_relative = false
	_sign.z_index = 9
	add_child(_sign)


## The sheet and size for its age.
func dress_up() -> void:
	var grown := Keeping.is_grown(one)
	_dress(Keeping.sheet_of(one))
	body = Vector2(_kind["body"][0], _kind["body"][1]) if grown else Vector2(6, 4)


## Puts its head down to eat or drink.
func eat() -> void:
	_eating = EATS


func _shows_bar() -> bool:
	return false


func _physics_process(delta: float) -> void:
	_bed()
	if in_bed:
		return
	var player: Player = _world.player
	var to_player: Vector2 = player.position - position
	var lured: bool = _world.level == level and _world.keeping.lures(position)
	var speed := float(_kind["speed"])
	var way := Vector2.ZERO
	_eating = maxf(0.0, _eating - delta)
	if _eating > 0.0:
		pass
	elif lured:
		speed *= HURRY
		way = to_player.normalized() if to_player.length() > CLOSE else Vector2.ZERO
		_want = position
		_face(to_player)
	else:
		if _to_bed():
			speed *= HURRY
			_want = _world.keeping.door(one["home"])
		elif position.distance_to(_want) < 3.0 or _stuck > 0.6:
			_want = position
			_stuck = 0.0
			_wait -= delta
			if _wait <= 0.0:
				_wait = randf_range(1.5, 6.0)
				if randf() < 0.4:
					eat()     # picks at the grass
				else:
					_want = _somewhere()
		way = position.direction_to(_want) if position.distance_to(_want) >= 3.0 else Vector2.ZERO
	var before := position
	if way != Vector2.ZERO:
		_go(way * speed * delta)
		_face(way)
		_stuck = _stuck + delta if position.distance_to(before) < speed * delta * 0.3 else 0.0
		one["at"] = position
	if _eating > 0.0:
		_show("strike" if fmod(_eating, 0.45) > 0.15 else "windup", 0.9)
	else:
		_pose(delta * speed / float(_kind["speed"]), way != Vector2.ZERO)
	_show_sign(to_player.length())


func _go(step: Vector2) -> void:
	for axis: Vector2 in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		var target: Vector2 = _world.bodies.carry(global_position, axis, null, level)
		if _world.bodies.creature_can_go(self, target):
			step_to(target)


## Somewhere around its house, or around here if it has none.
func _somewhere() -> Vector2:
	var middle: Vector2i = one["home"] if Keeping.has_home(one) else _world.cell_on(position, 0)
	for i in 8:
		var cell := middle + Vector2i(randi_range(-STROLL, STROLL), randi_range(-STROLL + 1, STROLL))
		if _world.is_open(cell):
			return _world.cell_to_world(cell) + Vector2(randf_range(-4, 4), randf_range(-4, 4))
	return position


func _to_bed() -> bool:
	return _world.clock.is_night() and Keeping.has_home(one)


## Into the house at night, out of it in the morning.
func _bed() -> void:
	var there := _to_bed() and (in_bed or position.distance_to(_world.keeping.door(one["home"])) < AT_HOME)
	if there == in_bed:
		return
	in_bed = there
	visible = not there
	if not Keeping.has_home(one):
		return
	_world.keeping.show_house(one["home"])
	if not there:
		position = _world.keeping.door(one["home"])
		_want = position


## What it is missing, or has for you, above its head.
func _show_sign(away: float) -> void:
	var need: String = _world.keeping.need(one)
	_sign.visible = need != "" and away < SEEN
	if not _sign.visible:
		return
	_sign.texture = Icons.texture(need)
	_sign.position = Vector2(0, roundf(bar_y - 6.0 + sin(Time.get_ticks_msec() * 0.004)))
