class_name Digging
extends RefCounted
## Digging down with a shovel (1.9, D-045). Open ground goes through three stages, then
## becomes a hole with a ladder to the same place underground. Endless map only.
## The stages are the "dig_next" chain in data/tiles.json.

var _world: Node2D


func _init(world: Node2D) -> void:
	_world = world


## One shovel strike on a cell. Returns true if the cell is something a shovel works on,
## whether or not it could dig. `quiet` leaves out the messages.
func dig(cell: Vector2i, quiet: bool = false) -> bool:
	var next: String = TileDefs.get_def(_world.get_tile(cell)).get("dig_next", "")
	if next == "":
		return false
	var why := _why_not(cell)
	if why == "" and not _world.stats.spend_stamina(Balance.num("stamina", "dig_cost")):
		why = "Too tired. Rest a moment"
	if why != "":
		if not quiet:
			_world.hud.toast(why)
		return true
	_world.effects.strike(cell, 99)  # chips and a shake; the tile itself shows the progress
	_world.audio.play("mine")
	_world.regrow_timers.erase(cell)
	_world.set_tile(cell, TileDefs.id_of(next))
	if next == "DUG_HOLE":
		_world.hud.toast("A way down. Right click the hole", 3.0)
	return true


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
