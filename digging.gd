class_name Digging
extends RefCounted
## Digging down with a shovel (1.9, D-045). Open ground goes through three stages, then
## becomes a hole with a ladder to the same place underground. Endless map only.
## The stages are the "dig_next" chain in data/tiles.json. The shovel also fills a hole
## again and digs out tree stumps, so the tree stays gone (A-12, A-13).

const FILL_STRIKES := 3
const STUMP_STRIKES := 3
const NOWHERE := Vector2i(1 << 30, 0)

var _world: Node2D
var _fresh := NOWHERE  # the hole you just dug, until you let go of the button


func _init(world: Node2D) -> void:
	_world = world


## One shovel strike on a cell. Returns true if the cell is something a shovel works on,
## whether or not it could dig. `quiet` leaves out the messages.
func dig(cell: Vector2i, quiet: bool = false) -> bool:
	var type: int = _world.get_tile(cell)
	var def := TileDefs.get_def(type)
	var hole: bool = type == _world.T.DUG_HOLE
	if hole and cell == _fresh:
		return true  # still holding the button that dug it: don't fill it straight away
	var next: String = def.get("dig_next", "")
	if next == "" and not hole:
		return false
	var why := "" if hole or def.has("stump") else _why_not(cell)
	if why == "" and not _world.stats.spend_stamina(Balance.num("stamina", "dig_cost")):
		why = "Too tired. Rest a moment"
	if why != "":
		if not quiet:
			_world.hud.toast(why)
		return true
	_world.audio.play("mine")
	if hole or def.has("stump"):
		if _world.effects.strike(cell, FILL_STRIKES if hole else STUMP_STRIKES):
			if hole:
				_fill(cell)
			else:
				_world.regrow_timers.erase(cell)
				_world.set_tile(cell, TileDefs.id_of(next))
				_world._gathering.give([{"item": "wood", "min": 1, "max": 1}], _world.ground.map_to_local(cell))
		return true
	_world.effects.strike(cell, 99)  # chips and a shake; the tile itself shows the progress
	_world.regrow_timers.erase(cell)
	_world.set_tile(cell, TileDefs.id_of(next))
	if next == "DUG_HOLE":
		_world.effects.clear(cell)
		_fresh = cell
		_world.hud.toast("A way down. Right click the hole", 3.0)
	return true


## The mouse button is up: the next strike on a new hole fills it.
func let_go() -> void:
	_fresh = NOWHERE


## Closes a hole and takes away the ladder below it (A-13).
func _fill(cell: Vector2i) -> void:
	_world.set_tile(cell, ground_before(cell))
	var below := cell + Vector2i(0, CaveGenerator.DEPTH)
	if _world.get_tile(below) == _world.T.CAVE_EXIT:
		_world.set_tile(below, _world.T.CAVE_FLOOR)
	_world.effects.puff(cell)
	_world.hud.toast("Filled the hole")


## Open ground like there was before digging: what grew there does not come back.
func ground_before(cell: Vector2i) -> int:
	var type: int = _world.original_tile(cell)
	for i in 3:  # at most tree, stump, bare ground
		var def := TileDefs.get_def(type)
		if def.has("stump"):
			type = TileDefs.id_of(def["dig_next"])
		elif def["walkable"]:
			return type
		elif def.has("harvest"):
			type = TileDefs.id_of(def["harvest"]["becomes"])
	return type if TileDefs.is_walkable(type) else TileDefs.id_of("GRASS")


func _why_not(cell: Vector2i) -> String:
	if _world.map == null:
		return "The ground is too hard here. New worlds can be dug"
	if CaveGenerator.is_under(cell):
		return "Solid rock. You can't dig any deeper"
	if _world.landmarks.blocks(cell):
		return "Something is in the way"
	var below := cell + Vector2i(0, CaveGenerator.DEPTH)
	_world.map.ensure(below)
	if TileDefs.get_def(_world.get_tile(below)).get("built", false):
		return "You built something right below"
	if _world.get_tile(below) == _world.T.CAVE_CHEST:
		return "Something is in the way"
	return ""
