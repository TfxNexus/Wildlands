class_name CargoBoat
extends Boatman
## The boat of a trade route (3.0, D-143): a sailing boat full of goods that goes after the spot where
## the route is by now (trade.gd). Without a route, in creative mode, it sails about.

const SHIP := "res://assets/art/cargo_boat.png"   # tools/draw_trade.py: the boat, and its near side
const SIZE := Vector2i(96, 88)
const PLACE := Vector2(0, -28)  # of the picture, from the water line in the middle
const HELM := Vector2(-22, -1)  # where they stand, the bow to the right
const FAST := 50.0              # px per second
const LEAD := 3.0
const LOST := 46.0              # tiles

var route := 0


func _ready() -> void:
	super()
	_rod.visible = false
	for part_of: Sprite2D in [_back, _front]:
		part_of.texture = load(SHIP)
	_show_boat()


func is_home_time() -> bool:
	return false


func _is_fishing() -> bool:
	return false


func _next() -> void:
	_stay = 0.5
	var here := _at_cell()
	if route == 0:
		_stay = randf_range(2.0, 6.0)
		for i in 14:
			var way := Vector2i(randi_range(6, 14) * (-1 if randf() < 0.5 else 1), randi_range(-3, 3))
			if is_clear(_world, here, here + way):
				_path = [here + way]
				return
		return
	var now := Trade.by_id(route)
	var goal := Trade.where(now, LEAD) if not now.is_empty() else Vector2.INF
	var far := Vector2(here).distance_to(goal)
	if now.is_empty() or far > LOST:
		if _world.wayfarers.hidden(position) and _world.talk_menu.one != self:
			queue_free()
		return
	first_words = Trade.greeting(now)
	if far < 3.0:
		return
	var best := far - 1.0
	var line := goal - Vector2(here)
	for turn: float in [0.0, 0.4, -0.4, 0.9, -0.9, 1.4, -1.4]:   # straight there, or round a corner
		for long: float in [minf(far, 14.0), 7.0, 3.0]:
			var to := here + Vector2i((line.normalized().rotated(turn) * long).round())
			if Vector2(to).distance_to(goal) < best and is_clear(_world, here, to):
				_path = [to]
				best = Vector2(to).distance_to(goal)
				break


func _walk(delta: float) -> void:
	super(delta * FAST / ROWING)


func _pose(delta: float, moving: bool) -> void:
	super(delta, moving)
	_row = 1


func _show_boat() -> void:
	_foam.queue_redraw()
	var bob := roundf(sin(_time * 1.6) * 0.8)
	_back.region_rect = Rect2(0, 0, SIZE.x, SIZE.y)
	_front.region_rect = Rect2(SIZE.x, 0, SIZE.x, SIZE.y)
	for one: Sprite2D in [_back, _front]:
		one.flip_h = _bow < 0.0
		one.position = PLACE + Vector2(0, bob)
	_sprite.position = Player.SPRITE_OFFSET + Vector2(HELM.x * _bow, HELM.y + bob)
