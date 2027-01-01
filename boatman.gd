class_name Boatman
extends Person
## A fisher in a boat (2.8, D-131): fishes at a spot for a while, rows on to the next, and goes home
## in the evening. wayfarers.gd sends them out. You can talk and trade with them from your raft.

const SHEET := "res://assets/art/fishing_boat.png"   # tools/draw_small_life.py
const CELL := Vector2i(64, 32)
const OFFSET := Vector2(0, -7)  # of the boat, from their feet
const ROWING := 17.0            # px per second
const STROKE := 0.32            # seconds for a picture
const FISHING := [22.0, 45.0]   # seconds
const ROOM := Vector2i(2, 1)    # tiles of water on every side
const GIVE_WAY := Vector2(44, 18)   # px: closer than this your raft pushes the boat aside

var _back := Sprite2D.new()
var _front := Sprite2D.new()
var _foam := Node2D.new()
var _rod := Node2D.new()
var _bow := 1.0
var _time := randf() * 3.0
var _rowing := false


func _ready() -> void:
	super()
	_shadow.visible = false
	for part: Sprite2D in [_back, _front]:
		part.texture = load(SHEET)
		part.region_enabled = true
		add_child(part)
	_foam.draw.connect(_draw_foam)
	add_child(_foam)
	move_child(_foam, 0)
	move_child(_back, 1)
	move_child(_front, _sprite.get_index() + 1)
	_rod.draw.connect(_draw_rod)
	add_child(_rod)
	move_child(_rod, _front.get_index() + 1)
	_bow = -1.0 if randf() < 0.5 else 1.0
	place_now()   # begins with fishing
	_stay = randf_range(FISHING[0], FISHING[1])
	_show_boat()


## Is there room for a boat? Only looks at land that is there already.
static func fits(world: Node2D, cell: Vector2i) -> bool:
	for x in range(-ROOM.x, ROOM.x + 1):
		for y in range(-ROOM.y, ROOM.y + 1):
			if not world._grid.has(cell + Vector2i(x, y)) or world.get_tile(cell + Vector2i(x, y)) != world.T.WATER or world.seabed.rock_at(cell + Vector2i(x, y)) or world.seabed.blocks(world.cell_to_world(cell + Vector2i(x, y))):
				return false
	return true


static func is_clear(world: Node2D, from: Vector2i, to: Vector2i) -> bool:
	var steps := maxi(absi(to.x - from.x), absi(to.y - from.y))
	for i in range(1, steps + 1):
		if not fits(world, Vector2i((Vector2(from).lerp(Vector2(to), float(i) / steps)).round())):
			return false
	return true


func is_home_time() -> bool:
	return not part in ["morning", "work", "noon"]


func _next() -> void:
	_stay = randf_range(FISHING[0], FISHING[1])
	var here := _at_cell()
	for i in 14:
		var way := Vector2i(randi_range(4, 11) * (-1 if randf() < 0.5 else 1), randi_range(-3, 3))
		if is_home_time():   # out of your sight
			way.x = absi(way.x) * (1 if position.x > _world.player.position.x else -1) * 2
			_stay = 1.0
		if is_clear(_world, here, here + way):
			_path = [here + way]
			return


func place_now() -> void:
	part = part_at(def, _world.clock.time)


func _walk(delta: float) -> void:
	var to: Vector2 = _world.cell_to_world(_path[0])
	var way := to - position
	_bow = -1.0 if way.x < 0.0 else 1.0
	if way.length() <= ROWING * delta:
		position = to
		_path.clear()
		return
	position += way.normalized() * ROWING * delta


func _physics_process(delta: float) -> void:
	_time += delta
	super(delta)
	_make_way(delta)
	_show_boat()


## Your raft and the boat don't lie on top of each other.
func _make_way(delta: float) -> void:
	var from: Vector2 = position - _world.player.position
	if not _world.player.boating or absf(from.x) > GIVE_WAY.x + _world.player.hull.x or absf(from.y) > GIVE_WAY.y + _world.player.hull.y:
		return
	var push := Vector2(0.0, 1.0 if from.y >= 0.0 else -1.0)
	for way: Vector2 in [push, Vector2(1.0 if from.x >= 0.0 else -1.0, 0.0)]:
		if fits(_world, _world.cell_on(position + way * 8.0, 0)):
			position += way * 60.0 * delta
			return


## Sits sideways, whichever way they look.
func _turn(way: Vector2i) -> void:
	_face(Vector2(way))


func _face(way: Vector2) -> void:
	_row = 1
	if absf(way.x) > 2.0:
		_sprite.flip_h = way.x < 0.0


func _pose(delta: float, moving: bool) -> void:
	_rowing = moving
	_row = 1
	if _hail <= 0.0:
		_sprite.flip_h = _bow < 0.0
	if not moving and part != "work":
		super(delta, false)
		return
	var now := part   # sits upright, the oar and the rod are drawn here
	part = "rowing"
	super(delta, false)
	part = now


## Soft ripples behind the stern while it moves.
func _draw_foam() -> void:
	if not _rowing:
		return
	for i in 5:
		var t := fmod(_time * 0.8 + i * 0.2, 1.0)
		var wide := roundf(2.0 + 4.0 * t)
		var at := Vector2(-_bow * (24.0 + t * 20.0), 1.0 + (3.0 if i % 2 == 0 else -2.0) * (0.4 + t)).round()
		_foam.draw_rect(Rect2(at - Vector2(wide / 2.0, 0).round(), Vector2(wide, 1)), Color(0.85, 0.95, 1.0, 0.7 * (1.0 - t)))


func _is_fishing() -> bool:
	return part == "work" and not _rowing and _hail <= 0.0


## The rod over the bow, its line and the float on the water.
func _draw_rod() -> void:
	if not _is_fishing():
		return
	var bob := roundf(sin(_time * 1.9) * 0.8)
	var hand := Vector2(5.0 * _bow, -6.0 + bob)
	var tip := Vector2(31.0 * _bow, -25.0 + bob)
	for i in 28:
		var t := i / 27.0
		var at := (hand.lerp(tip, t) + Vector2(0, -3.0 * sin(t * PI))).round()
		_rod.draw_rect(Rect2(at, Vector2(1, 2 if t < 0.55 else 1)), Color("6a4028") if t < 0.2 else Color("b07c48"))
	var low := Vector2(41.0 * _bow, 5.0 + roundf(sin(_time * 2.6) * 0.9))
	for i in 24:
		var t := i / 23.0
		_rod.draw_rect(Rect2((tip.lerp(low, t) + Vector2(-4.0 * _bow * sin(t * PI), 0)).round(), Vector2.ONE), Color(0.93, 0.96, 1.0, 0.75))
	_rod.draw_rect(Rect2(low.round() + Vector2(-1, -1), Vector2(3, 2)), Color("d8483c"))
	_rod.draw_rect(Rect2(low.round() + Vector2(-1, 1), Vector2(3, 1)), Color("f4ecdc"))
	_rod.draw_rect(Rect2(low.round() + Vector2(-3, 2), Vector2(7, 1)), Color(0.8, 0.93, 1.0, 0.5))


func _show_boat() -> void:
	_rod.queue_redraw()
	_foam.queue_redraw()
	var bob := roundf(sin(_time * 1.9) * 0.8)
	var column := 1 + int(_time / STROKE) % 3 if _rowing else 0
	_back.region_rect = Rect2(0, 0, CELL.x, CELL.y)
	_front.region_rect = Rect2(column * CELL.x, CELL.y, CELL.x, CELL.y)
	for one: Sprite2D in [_back, _front]:
		one.flip_h = _bow < 0.0
		one.position = OFFSET + Vector2(0, bob)
	_sprite.position = Player.SPRITE_OFFSET + Vector2(0, bob)
