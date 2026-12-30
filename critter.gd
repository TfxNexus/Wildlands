class_name Critter
extends Node2D
## One bird, butterfly or frog (2.8, D-131). Nothing to hunt: it only lives here and gets out of your
## way. The node is where it is over the ground, its picture is `high` above that.

const CELL := 24
const AWAY := 7                # z of what flies over the trees
const OVER := 12.0             # px high: from here on it is above them
const FLIGHT := 74.0           # px per second
const SOAR := 52.0             # px: how high birds go
const HOP := 0.28              # seconds
const FRAMES := {"stand": 0, "peck": 1, "fly": 2, "sit": 0, "croak": 1, "jump": 2, "land": 3}
const SPLASH := 0.5            # seconds

static var _sheet: Texture2D

var def := {}
var group: Array = []          # those it came with, itself too
var state := "ground"          # "come", "ground", "leave", "pass", "splash"
var high := 0.0
var goal := Vector2.ZERO

var _world: Node2D
var _sprite := Sprite2D.new()
var _shadow: ContactShadow
var _way := Vector2.RIGHT
var _time := randf() * 3.0
var _next := randf_range(0.5, 2.5)
var _hop := -1.0               # seconds into a hop, below 0 for none
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _peck := 0.0
var _left := randf_range(25.0, 70.0)   # seconds until it has seen enough


func _init(world: Node2D, kind: Dictionary) -> void:
	_world = world
	def = kind
	if _sheet == null:
		_sheet = load("res://assets/art/small_life.png")
	_sprite.texture = _sheet
	_sprite.region_enabled = true
	_shadow = ContactShadow.new({"bird": 9, "butterfly": 5, "frog": 11}[kind["does"]], 0.0)
	add_child(_shadow)
	add_child(_sprite)


## In flight to a spot on the ground.
func come(from: Vector2, to: Vector2) -> void:
	position = from
	goal = to
	high = SOAR if is_bird() else 10.0
	state = "come"


## High over the land, in one direction.
func fly_over(from: Vector2, way: Vector2) -> void:
	position = from
	_way = way
	high = SOAR + 20.0
	state = "pass"


func is_bird() -> bool:
	return def["does"] == "bird"


func is_frog() -> bool:
	return def["does"] == "frog"


## Up and away from a point, or into the water.
func leave(from: Vector2) -> void:
	if state in ["leave", "pass", "splash"]:
		return
	if is_frog() and _hop >= 0.0:
		return
	_way = (position - from).normalized().rotated(randf_range(-0.5, 0.5))
	if _way == Vector2.ZERO:
		_way = Vector2.RIGHT.rotated(randf() * TAU)
	_hop = -1.0
	if is_frog():
		var water := _water_near()
		if water == Vector2.INF:   # someone filled its pond
			_hop_to(position + _way * 14.0)
			return
		_hop_to(water)
	state = "leave"


func live(delta: float) -> void:
	_time += delta
	if state == "splash":
		_next -= delta
		queue_redraw()
		if _next <= 0.0:
			queue_free()
		return
	_left -= delta
	match def["does"]:
		"bird": _fly_or_peck(delta)
		"butterfly": _flutter(delta)
		"frog": _sit(delta)
	z_index = AWAY if high > OVER else 0
	_sprite.position = Vector2(0, roundf(-high) - (CELL / 2.0 - 4.0))
	_shadow.modulate.a = clampf(1.0 - high / (SOAR * 1.6), 0.25, 1.0)
	if absf(_way.x) > 0.1:
		_sprite.flip_h = _way.x < 0.0


func _show(column: int) -> void:
	_sprite.region_rect = Rect2(column * CELL, int(def["row"]) * CELL, CELL, CELL)


# --- Birds ----------------------------------------------------------------------------------------

func _fly_or_peck(delta: float) -> void:
	match state:
		"come":
			var left := goal - position
			_way = left.normalized()
			var step := minf(FLIGHT * delta * (0.55 if left.length() < 26.0 else 1.0), left.length())
			position += _way * step
			high = minf(high, left.length() * 0.62)
			if left.length() < 1.0:
				high = 0.0
				state = "ground"
			_flap(12.0)
		"leave":
			position += _way * FLIGHT * 1.15 * delta
			high = minf(SOAR + 14.0, high + 46.0 * delta)
			_flap(16.0)
		"pass":
			position += _way * FLIGHT * 0.8 * delta
			if fmod(_time, 3.2) < 1.3:   # it glides now and then
				_show(3)
			else:
				_flap(9.0)
		_:
			_hop_about(delta, 4.0)
			if _hop < 0.0:
				_peck -= delta
				_show(FRAMES["peck"] if _peck > 0.0 and fmod(_peck, 0.4) > 0.16 else FRAMES["stand"])
				if _next <= 0.0:
					_next = randf_range(0.6, 2.4)
					if randf() < 0.55:
						_peck = 0.8
					else:
						_hop_somewhere(randf_range(5.0, 11.0))
			else:
				_show(FRAMES["fly"] + 1)


func _flap(speed: float) -> void:
	_show(FRAMES["fly"] + int(_time * speed) % 4)


# --- Butterflies ----------------------------------------------------------------------------------

func _flutter(delta: float) -> void:
	_next -= delta
	if state != "leave" and (_next <= 0.0 or position.distance_to(goal) < 4.0):
		_next = randf_range(1.0, 2.6)
		if position.distance_to(_home()) < 50.0:
			state = "ground"   # at home, and it may leave again
		goal = _home() + Vector2.from_angle(randf() * TAU) * randf_range(10.0, 44.0)
	var wish := _way if state == "leave" else (goal - position).normalized()
	_way = _way.lerp(wish.rotated(sin(_time * 5.0) * 0.9), minf(1.0, delta * 5.0))
	position += _way * (34.0 if state == "leave" else 22.0) * delta
	high = 9.0 + sin(_time * 3.1) * 3.0 + sin(_time * 7.3) * 1.5
	_show(int(_time * 13.0) % 4)
	if state == "leave":
		modulate.a -= delta * 0.5
		if modulate.a <= 0.0:
			queue_free()


## Where it plays about.
func _home() -> Vector2:
	if _from == Vector2.ZERO:
		_from = goal if goal != Vector2.ZERO else position
	return _from


# --- Frogs ----------------------------------------------------------------------------------------

func _sit(delta: float) -> void:
	_hop_about(delta, 8.0)
	if _hop >= 0.0:
		_show(FRAMES["jump"] if _hop < HOP * 0.75 else FRAMES["land"])
		return
	if state == "leave":   # it is in the water now
		state = "splash"
		_next = SPLASH
		_sprite.visible = false
		_shadow.visible = false
		return
	state = "ground"
	_peck -= delta
	_show(FRAMES["croak"] if _peck > 0.0 and fmod(_peck, 0.5) > 0.2 else FRAMES["sit"])
	if _next <= 0.0:
		_next = randf_range(1.6, 5.0)
		if randf() < 0.6:
			_peck = 1.5
		else:
			_hop_somewhere(randf_range(9.0, 15.0))


## Out of the water onto the bank.
func climb_out(from: Vector2, to: Vector2) -> void:
	position = from
	_hop_to(to)
	state = "come"


## The middle of the closest water, or INF.
func _water_near() -> Vector2:
	var here: Vector2i = _world.cell_on(position, 0)
	var best := Vector2.INF
	for x in range(-3, 4):
		for y in range(-3, 4):
			var cell := here + Vector2i(x, y)
			if _world.get_tile(cell) == _world.T.WATER:
				var at: Vector2 = _world.cell_to_world(cell)
				if at.distance_to(position) < best.distance_to(position):
					best = at
	return best


func _draw() -> void:
	if state != "splash":
		return
	var t := 1.0 - _next / SPLASH
	for i in 14:   # a ring that widens, and drops
		var at := (Vector2.from_angle(TAU * i / 14.0) * Vector2(1.0, 0.5) * (3.0 + t * 8.0)).round()
		draw_rect(Rect2(at, Vector2.ONE), Color(0.93, 0.98, 1.0, 0.9 * (1.0 - t)))
	for x: float in [-4.0, 0.0, 4.0]:
		draw_rect(Rect2(Vector2(x * (0.6 + t), -8.0 * sin(t * PI) * (1.0 if x == 0.0 else 0.7)).round(), Vector2(1, 2)), Color(0.85, 0.95, 1.0, 1.0 - t))


# --- Hops ------------------------------------------------------------------------------------------

func _hop_to(to: Vector2) -> void:
	_from = position
	_to = to
	_way = to - position
	_hop = 0.0


## A little way, if it is open there and just as high.
func _hop_somewhere(far: float) -> void:
	var to := position + Vector2.from_angle(randf() * TAU) * far * Vector2(1.0, 0.7)
	var here: Vector2i = _world.cell_on(position, 0)
	var cell: Vector2i = _world.cell_on(to, 0)
	if _world.is_open(cell) and _world.heights.at(cell) == _world.heights.at(here) and _world.heights.slope_on(cell) == null:
		_hop_to(to)


func _hop_about(delta: float, tall: float) -> void:
	_next -= delta
	if _hop < 0.0:
		return
	_hop += delta
	var t := clampf(_hop / HOP, 0.0, 1.0)
	position = _from.lerp(_to, t)
	high = sin(t * PI) * tall
	if t >= 1.0:
		_hop = -1.0
		high = 0.0


## Whether it wants to go by itself.
func is_done() -> bool:
	return _left <= 0.0
