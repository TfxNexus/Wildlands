class_name Traveller
extends Person
## Someone on the road between two villages (2.8, D-131): goes from one end of the roads around you
## to the other and stops for a talk. Traders have a mule with them. wayfarers.gd sends them.

const APART := 25.0            # px between them and the mule
const PAUSE := [0.6, 2.5]      # seconds at the end of a stretch
const LOOK := 44               # tiles: roads further from here don't count


## Walks behind its master and carries the wares.
class Mule extends Creature:
	var master: Traveller

	func _init(world: Node2D, of: Traveller) -> void:
		_world = world
		master = of
		position = of.position + Vector2(-2, -3)

	func _ready() -> void:
		_dress("mule")
		add_child(ContactShadow.new(22, 1.0))
		add_child(_sprite)

	func _shows_bar() -> bool:
		return false

	func _physics_process(delta: float) -> void:
		var to := master.behind(APART)
		var way := to - position
		var walks := way.length() > 1.5
		if walks:
			position += way.normalized() * minf(way.length(), SPEED * 1.25 * delta)
			_face(way)
		_pose(delta, walks)


var _trail: Array[Vector2] = []   # where they walked, the latest last
var _been := {}                   # cells of the road behind them


## The way over the road that they come by, a cell after the other.
func set_out(way: Array[Vector2i]) -> void:
	_path = way
	_trail = [position]


func with_mule() -> Mule:
	return Mule.new(_world, self)


## A point this far back on the way they came.
func behind(far: float) -> Vector2:
	var at := position
	for i in range(_trail.size() - 1, -1, -1):
		var step := at.distance_to(_trail[i])
		if step >= far:
			return at.lerp(_trail[i], far / step)
		far -= step
		at = _trail[i]
	return at


func _walk(delta: float) -> void:
	if not _path.is_empty():
		_been[_path[0]] = true
	super(delta)
	if _trail.is_empty() or _trail.back().distance_to(position) > 5.0:
		_trail.append(position)
		if _trail.size() > 14:
			_trail.pop_front()


## They have no hours to keep: on to the next stretch, and back when the road ends.
func _next() -> void:
	_stay = randf_range(PAUSE[0], PAUSE[1])
	var roads: Dictionary = _world.landmarks.roads.cells
	_path = stretch(_world, _at_cell(), roads, _been)
	if _path.size() < 8:
		_been.clear()
		_path = stretch(_world, _at_cell(), roads, _been)
	if _path.is_empty():   # no road here at all (creative mode)
		super()


func place_now() -> void:
	pass


func _is_open(cell: Vector2i) -> bool:
	return is_way(_world, cell)


static func is_way(world: Node2D, cell: Vector2i) -> bool:
	return world._grid.has(cell) and world.is_open(cell) and not TileDefs.get_def(world.get_tile(cell)).has("hazard")


## The longest way over open road from a cell, leaving out where they have been.
static func stretch(world: Node2D, from: Vector2i, roads: Dictionary, been: Dictionary) -> Array[Vector2i]:
	var came := {from: from}
	var queue: Array[Vector2i] = [from]
	var i := 0
	while i < queue.size():
		var at := queue[i]
		i += 1
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := at + way
			if came.has(next) or been.has(next) or not roads.has(next) or maxi(absi(next.x - from.x), absi(next.y - from.y)) > LOOK or not is_way(world, next):
				continue
			came[next] = at
			queue.append(next)
	var path: Array[Vector2i] = []
	var at: Vector2i = queue.back()
	while at != from:
		path.push_front(at)
		at = came[at]
	return path
