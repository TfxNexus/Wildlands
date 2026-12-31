class_name Stores
extends RefCounted
## What the hammer can build with (2.6, D-114): your bag, and with the hammer in hand every chest,
## cupboard and barrel close by, on any floor of the house, and in a settlement of yours every one
## on its land (3.0). Your bag pays first.

const REACH := 8          # tiles from you
const CHESTS := "chests"  # in what was paid: rows of [cell, item id, amount] that came out of chests

var _world: Node2D
var _near: Array[Vector2i] = []
var _near_for := []


func _init(world: Node2D) -> void:
	_world = world


## The chests with something in them that are close enough.
func near() -> Array[Vector2i]:
	var me := Levels.flat(_world.world_to_cell(_world.player.position))
	var home := Settlement.at(_world.world_to_cell(_world.player.position))
	if home != Settlement.NONE and GameState.settlements[home]["rank"] < Settlement.CAMP:
		home = Settlement.NONE
	var now := [me, GameState.storage.keys(), home, _world.settlement.changes]
	if now != _near_for:   # the bar asks many times a frame
		_near_for = now
		_near = []
		for cell: Vector2i in GameState.storage:
			var away := (Levels.flat(cell) - me).abs()
			if maxi(away.x, away.y) <= REACH or (home != Settlement.NONE and Settlement.at(cell) == home):
				_near.append(cell)
	return _near


## How many of an item there are to build with.
func count(id: String) -> int:
	return _world.inventory.count(id) + in_chests(id)


func in_chests(id: String) -> int:
	var out := 0
	if _world.building.hammer.is_held():
		for cell in near():
			for slot: Variant in GameState.storage.get(cell, []):
				if slot != null and slot[0] == id:
					out += int(slot[1])
	return out


## Changes whenever there is more or less to build with.
func stamp() -> Array:
	var out: Array = [_world.inventory.all()]
	if _world.building.hammer.is_held():
		for cell in near():
			out.append(ChestSlots.totals(GameState.storage.get(cell, [])))
	return out


## Takes things out of your bag, and the rest out of the chests. Returns what Building.keep()
## needs to put them back where they were.
func take(things: Dictionary) -> Dictionary:
	var out := {}
	var rows := []
	for id: String in things:
		var left := int(things[id])
		var own := mini(left, _world.inventory.count(id))
		if own > 0:
			_world.inventory.remove(id, own)
			out[id] = own
			left -= own
		if left <= 0 or not _world.building.hammer.is_held():
			continue
		for cell: Vector2i in near().duplicate():
			var slots: Array = GameState.storage.get(cell, [])
			var got: int = ChestSlots.remove(slots, id, left)[0]
			if got == 0:
				continue
			rows.append([cell, id, got])
			left -= got
			if slots.all(func(slot: Variant) -> bool: return slot == null):
				GameState.storage.erase(cell)
	if not rows.is_empty():
		out[CHESTS] = rows
	return out


## Back into the chests they came from. Returns what doesn't fit there any more: {item id: amount}.
func put_back(rows: Array) -> Dictionary:
	var out := {}
	for row: Array in rows:
		var cell: Vector2i = row[0]
		var left := int(row[2])
		if _is_store(cell):
			var slots: Array = GameState.storage.get(cell, ChestSlots.empty())
			left -= ChestSlots.add(slots, row[1], left, 0)
			GameState.storage[cell] = slots
		if left > 0:
			out[row[1]] = int(out.get(row[1], 0)) + left
	return out


func _is_store(cell: Vector2i) -> bool:
	return _world.building.piece_at(cell) == "storage" or TileDefs.get_def(_world.get_tile(cell)).get("holds", false)
