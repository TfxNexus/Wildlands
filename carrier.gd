class_name Carrier
extends Traveller
## Who brings the goods of a trade route over land, with a mule (3.0, D-143). Where the route is by
## now is worked out in trade.gd; they walk after that spot and stop for a talk. Out of sight they
## are gone when they can't follow or the route is over.

const REACH_OUT := 11           # tiles looked at for the next stretch
const LEAD := 3.0               # seconds ahead of where the route is
const LOST := 40.0              # tiles

var route := 0                  # its id


## Another stretch towards where the route is.
func _next() -> void:
	_stay = 0.6
	var now := Trade.by_id(route)
	if now.is_empty():
		_leave()
		return
	var goal := Trade.where(now, LEAD)
	var here := _at_cell()
	if Vector2(here).distance_to(goal) > LOST:
		_leave()
		return
	if Vector2(here).distance_to(goal) > 2.5:
		_path = towards(_world, here, goal)
	first_words = Trade.greeting(now)


func _leave() -> void:
	if _world.wayfarers.hidden(position) and _world.talk_menu.one != self:
		queue_free()


## Over open ground to the cell nearest to a spot that they can reach from here.
static func towards(world: Node2D, from: Vector2i, goal: Vector2) -> Array[Vector2i]:
	var came := {from: from}
	var queue: Array[Vector2i] = [from]
	var best := from
	var least := Vector2(from).distance_squared_to(goal)
	var i := 0
	while i < queue.size() and least > 1.0:
		var at := queue[i]
		i += 1
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := at + step
			if came.has(next) or maxi(absi(next.x - from.x), absi(next.y - from.y)) > REACH_OUT or not is_way(world, next):
				continue
			came[next] = at
			queue.append(next)
			var far := Vector2(next).distance_squared_to(goal)
			if far < least:
				least = far
				best = next
	var path: Array[Vector2i] = []
	while best != from:
		path.push_front(best)
		best = came[best]
	return path
