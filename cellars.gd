class_name Cellars
extends RefCounted
## Cellars (2.6, D-107): a room right below a house, on level -1 where the caves are, with stairs
## up into the house. Its stairs and the opening above them work like those of an upper floor
## (storeys.gd), which also takes a cellar back.

const NO_ROOM := "Stand in a house first: walls all round and a door"

var _world: Node2D
var _plan: Storeys.Plan
var _plan_for := []


func _init(world: Node2D) -> void:
	_world = world


## A cellar under the room around this cell, or the room you are in. `why` says what stops it.
func plan(cell: Vector2i, of: String) -> Storeys.Plan:
	var wanted := [cell, of, _world.building.changes, _world.building.stores.stamp(), Crafting.costless]
	if _plan == null or wanted != _plan_for:
		_plan_for = wanted
		_plan = _make_plan(cell, of)
	return _plan


func _make_plan(cell: Vector2i, of: String) -> Storeys.Plan:
	var out := Storeys.Plan.new()
	if _world.map == null:
		out.why = "This old world has no cellars"
		return out
	if _world.level < 0:
		out.why = "You are as deep as you can build"
		return out
	out.room = _world.storeys.room_at(cell)
	if out.room.is_empty():
		out.why = NO_ROOM
		return out
	if out.room.any(_world.landmarks.homes.is_theirs):
		out.why = Homes.THEIRS
		return out
	if Levels.of(out.room[0]) != 0:
		out.why = "Go down to the ground floor first"
		return out
	if out.room.any(_world.storeys.is_well):
		out.why = "There is a cellar already"
		return out
	var inner := {}
	for top in out.room:
		inner[top] = true
	var around := {}
	for top in out.room:
		for step in Roofs.AROUND:
			if not inner.has(top + step):
				around[top + step] = true
	for top: Vector2i in inner.keys() + around.keys():
		out.why = _problem(top)
		if out.why != "":
			out.cells = {}
			return out
		out.cells[Levels.on(top, -1)] = [Hammer.piece_of("floor", of), Hammer.piece_of("wall", of) if around.has(top) else ""]
	var spot: Vector2i = _world.storeys.spot_for_stairs(inner)
	if spot == Vector2i.MAX:
		out.why = Storeys.NO_STAIRS
		return out
	out.stairs = Levels.on(spot, -1)
	out.stair_id = Hammer.piece_of("staircase", of)
	_world.storeys.count(out)
	return out


## Why there can't be a cellar under this tile, or "".
func _problem(top: Vector2i) -> String:
	if _world.heights.at(top) != 0 or _world.heights.is_slope(top) or _world.heights.is_edge(top):
		return "A cellar needs low ground. This is a hill"
	var cell := Levels.on(top, -1)
	_world.map.ensure(cell)
	var type: int = _world.get_tile(cell)
	if TileDefs.get_def(type).get("built", false) or _world.landmarks.blocks(cell) or type in [_world.T.CAVE_EXIT, _world.T.CAVE_CHEST, _world.T.CAVE_CHEST_OPEN]:
		return "Something is down there already"
	if Crafting.costless or not is_ore(cell):
		return ""
	var rule := TileDefs.harvest(type)
	var kind: String = _world._gathering.kind_at(cell, rule)
	var tier: int = _world._gathering.tier_needed(rule, kind)
	if rule.has("tool") and _best_pick() < tier:
		return "There is ore in the rock below. Bring %s pickaxe" % ["a", "a copper", "an iron", "a steel", "an adamant"][tier]
	return ""


## Something in the rock that is worth having: it goes into your bag when the cellar is dug.
func is_ore(cell: Vector2i) -> bool:
	var type: int = _world.get_tile(cell)
	return type != _world.T.CAVE_WALL and not TileDefs.harvest(type).is_empty()


## The tier of the best pickaxe you carry, or -1.
func _best_pick() -> int:
	var best := -1
	for id: String in _world.inventory.all():
		if ItemDefs.tool_kind(id) == "mine":
			best = maxi(best, int(ItemDefs.value(id, "tier")))
	return best


## Digs and builds it. False if it did not work.
func build(cell: Vector2i, of: String) -> bool:
	_plan = null
	var what := plan(cell, of)
	_plan = null
	if what.why != "":
		_world.hud.toast(what.why, 2.5)
		return false
	var opening := Levels.flat(what.stairs)
	for low: Vector2i in what.cells:
		if is_ore(low):   # Ctrl+Z brings back the rock, but not what was in it
			_world._gathering.give(TileDefs.harvest(_world.get_tile(low))["drops"], _world.player.position)
			_world.set_tile(low, _world.T.CAVE_FLOOR)
	var step: Dictionary = _world.storeys.begin(what.cells.keys() + [opening], Hammer.CELLAR)
	if not Crafting.costless:
		step["paid"] = _world.building.stores.take(what.price)
	_world.change_together(func() -> void:
		for low: Vector2i in what.cells:
			var place: Array = what.cells[low]
			_world.set_place(low, [_world.T.CAVE_FLOOR, TileDefs.id_of(Building.PIECES[place[0]]),
				TileDefs.id_of(Building.PIECES[place[1]]) if place[1] != "" else WorldData.NOTHING])
		_world.set_tile(what.stairs, TileDefs.id_of(Building.PIECES[what.stair_id]))
		_world.set_tile(opening, TileDefs.id_of("STAIRWELL")))
	_world.building.drag.note([_world.storeys.end(step)])
	_world.effects.puff(opening)
	_world.audio.play("mine")
	_world.hud.toast("A cellar. Walk down the stairs from behind, and bring a torch", 3.5)
	return true
