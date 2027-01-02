class_name Lifts
extends RefCounted
## Lifts between levels (2.7, D-124): from the surface to the caves, the Deeps and the Core, up as well
## as down. You build one from above, and it digs its own station below: LIFT is a station with
## a shaft under it, LIFT_END the lowest one. Build on that one to go a level deeper.
## You ride it by hand. With power it also takes goods: what a conveyor or hopper puts in comes out
## at the other end of the shaft (machines.gd, D-154).

const TOP := "LIFT"
const END := "LIFT_END"

var _world: Node2D
var _at := Vector2i.ZERO       # the station where you choose up or down
var _ready_to_choose := false  # the keys were let go


func _init(world: Node2D) -> void:
	_world = world
	world.tile_changed.connect(_on_tile_changed)


static func _below(cell: Vector2i) -> Vector2i:
	return Levels.on(cell, Levels.of(cell) - 1)


func _is_end(cell: Vector2i) -> bool:
	return _world.get_tile(cell) == TileDefs.id_of(END)


func _is_top(cell: Vector2i) -> bool:
	return _world.get_tile(cell) == TileDefs.id_of(TOP)


## Why there can't be one on this cell, or "".
func problem(cell: Vector2i) -> String:
	if _world.map == null:
		return "There are no caves below this island"
	if Levels.is_core(cell):
		return "The rock is too hard here"
	if Levels.of(cell) > 0:
		return "Not inside a hill or upstairs"
	var below := _below(cell)
	_world.map.ensure(below)
	var type: int = _world.get_tile(below)
	if TileDefs.get_def(type).get("built", false) or TileDefs.get_def(type).has("span") \
			or type == _world.T.CAVE_CHEST or not _world.caves.place_at(below).is_empty():
		return "Something is in the way below"
	return ""


## Where goods come out: from the top they go to the bottom, from anywhere else to the top.
## Looks at what you built, so it works where the map isn't loaded.
func far_end(cell: Vector2i) -> Vector2i:
	var above := Levels.on(cell, Levels.of(cell) + 1)
	if Levels.of(cell) < 0 and _is_built_top(above):
		while Levels.of(cell) < 0 and _is_built_top(above):
			cell = above
			above = Levels.on(cell, Levels.of(cell) + 1)
		return cell
	while _is_built_top(cell):
		cell = _below(cell)
	return cell


static func _is_built_top(cell: Vector2i) -> bool:
	return GameState.places.has(cell) and int(GameState.places[cell][WorldData.OBJECT]) == TileDefs.id_of(TOP)


## Going down from the lowest station: the only thing it can be built on.
func goes_deeper(cell: Vector2i) -> bool:
	return _is_end(cell)


func _on_tile_changed(cell: Vector2i, was: int, now: int) -> void:
	if was == now or Levels.of(cell) > 0 or _world.map == null:
		return
	if _world.creative != null and _world.creative.rooms.inside:
		return   # only on show (showrooms.gd)
	var top := TileDefs.id_of(TOP)
	var end := TileDefs.id_of(END)
	if now == top and not _is_top(_below(cell)):
		_world.caves.dig_landing(_below(cell), end)
	elif was == top:
		if _is_end(_below(cell)):
			_world.set_tile(_below(cell), _world.data.below_top(_below(cell)))
		if now != end and Levels.of(cell) < 0 and _is_top(Levels.on(cell, Levels.of(cell) + 1)):
			_world.set_tile(cell, end)   # the part above it still ends here


## Right click on a station. In the middle of a shaft you choose with the keys.
func interact(cell: Vector2i) -> bool:
	if not _is_end(cell) and not _is_top(cell):
		return false
	var up := _goes_up(cell)
	if up and _is_top(cell):
		_at = cell
		_ready_to_choose = false
		_world.player.carried = self
		_world.hud.toast("%s: up    %s: down" % [Keybinds.name_of("move_up"), Keybinds.name_of("move_down")], 6.0)
	elif up or _is_top(cell):
		_ride(cell, 1 if up else -1)
	return true


func _goes_up(cell: Vector2i) -> bool:
	return Levels.of(cell) < 0 and _is_top(Levels.on(cell, Levels.of(cell) + 1))


## Every physics frame while you choose (player.gd).
func carry(dir: Vector2, _delta: float) -> void:
	if dir == Vector2.ZERO:
		_ready_to_choose = true
	elif _ready_to_choose:
		_world.player.carried = null
		if absf(dir.y) >= absf(dir.x):
			_ride(_at, 1 if dir.y < 0.0 else -1)


func _ride(cell: Vector2i, by: int) -> void:
	var to := Levels.of(cell) + by
	_world.audio.play("chop")
	_world.caves.arrive(Levels.on(cell, to) + Vector2i.DOWN)
	var waits: bool = not GameState.machines.get(Levels.on(cell, to), {}).get("out", []).is_empty()
	_world.hud.toast(["The surface", "The caves", "The Deeps", "The Core", "A dungeon"][-to] + (". Goods wait in the lift: put a chest or conveyor beside it" if waits else ""), 3.5 if waits else 2.0)
