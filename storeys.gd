class_name Storeys
extends Node2D
## Upper floors (2.6, D-106). A floor of a house is a level of its own, like the deck of a bridge
## (D-098): on level k you walk at height k - 1, and a house that stands at height h has its next
## floor on level h + 2. Heights.decks knows every tile of them, GameState.places keeps them.
## From outside each floor stands a wall higher than the one below. Upstairs you see only the
## floor you are on, and in a house the floors above you are taken away.

const HIGH := Roofs.WALL    # px from one floor to the next
const HOLD := 4             # tiles that a floor reaches from the nearest wall or pillar below
const FADE := 5.0           # per second
const RISE := 130.0         # px per second that a floor comes down to you when you go up
const NEAR := 44            # tiles: further ones are not drawn
const DIM := 0.62           # of the land outside while you are upstairs
const VEIL_ROOM := 14       # tiles around the house
const TOO_HIGH := "That is as high as you can build"
const NO_STAIRS := "No room for stairs: they need three free tiles behind each other"
const THICK := 4            # px of a floor's edge
const EDGE := 0.5           # px: half of how thick the sides of a staircase are
const BESIDE: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

## A house, as far as it is above its ground floor.
class House:
	var cells := {}          # Vector2i -> true
	var spots := {}          # the same without their level -> true
	var box := Rect2i()      # of the spots
	var base := 0            # the level that its ground floor would have
	var solid := 1.0
	var drop := 0.0          # px that all of it has come down, because you are up there
	var drawn := false
	var floors := {}         # cell -> [flat on the ground, in the air]

## What one more floor would be: `why` says what stops it.
class Plan:
	var why := ""
	var cells := {}          # cell -> [floor, piece on it or ""]
	var stairs := Vector2i.MAX   # where the staircase goes, on the floor below
	var stair_id := ""
	var roof := {}           # cell of the old roof -> its new cell
	var new_roof: Array[Vector2i] = []
	var roof_id := ""
	var roof_shape := 0
	var room: Array[Vector2i] = []
	var price := {}

var houses: Array[House] = []

var cellars: Cellars

var _world: Node2D
var _dirty := true
var _built := 0              # how often anything here changed
var _under := Node2D.new()   # floors that you stand on: below everything
var _veil := Polygon2D.new()
var _veil_for: House
var _shown := 0.0
var _covered := []           # what the hidden things on the ground were worked out for
var _hidden := {}            # cells below you whose pictures are out of sight
var _plan: Plan
var _plan_for := []


func _init(world: Node2D) -> void:
	_world = world
	cellars = Cellars.new(world)
	y_sort_enabled = true
	_veil.z_index = 7
	_veil.visible = false
	_veil.polygon = PackedVector2Array([Vector2(-2048, -2048), Vector2(2048, -2048), Vector2(2048, 2048), Vector2(-2048, 2048)])
	_veil.material = ShaderMaterial.new()
	(_veil.material as ShaderMaterial).shader = load("res://veil.gdshader")


## Call once the ground is there: this goes over it.
func start() -> void:
	_under.z_index = -1
	_world.add_child(_under)
	_world.add_child(_veil)


# --- Asking ------------------------------------------------------------------------------

## A tile of an upper floor?
func has(cell: Vector2i) -> bool:
	return _world.heights.decks.has(cell) and not Bridges.is_deck(_world.heights.decks[cell])


## Nothing but air on this level.
func is_gap(cell: Vector2i) -> bool:
	return Levels.is_inside(cell) and not _world.heights.decks.has(cell) and _world.heights.at(Levels.flat(cell)) < Levels.of(cell) - 1


## Something built that would hang in the air here is an upper floor. For saves and set_tile().
func is_place_for(cell: Vector2i, type: int) -> bool:
	return Levels.is_inside(cell) and type != WorldData.NOTHING and TileDefs.get_def(type).get("built", false) \
		and _world.heights.at(Levels.flat(cell)) < Levels.of(cell) - 1


func player_is_up() -> bool:
	return _world.level > 1 and has(_world.world_to_cell(_world.player.position))


## The cell one floor lower: another upper floor, the ground or a cellar.
func below(cell: Vector2i) -> Vector2i:
	return _world.heights.real(Levels.on(cell, Levels.of(cell) - 1))


## The same place one floor higher, whether there is anything or not.
func above(cell: Vector2i) -> Vector2i:
	return Levels.on(cell, _world.heights.at(cell) + 2 if not Levels.is_cave(cell) else Levels.of(cell) + 1)


## Is there a floor above this cell?
func is_covered(cell: Vector2i) -> bool:
	return Levels.of(cell) >= 0 and not _is_top(cell) and has(above(cell))


## No level is left above this one.
func _is_top(cell: Vector2i) -> bool:
	return _world.heights.at(cell) + 2 > Levels.HIGHEST


static func is_stairs(id: String) -> bool:
	return id == "staircase" or id.ends_with("_staircase")


func _is_steps(cell: Vector2i) -> bool:
	return TileDefs.get_def(_world.get_tile(cell)).get("steps", false)


## Stairs in a cellar.
func is_way_down(cell: Vector2i) -> bool:
	return Levels.is_cave(cell) and _is_steps(cell) and is_well(above(cell))


func is_well(cell: Vector2i) -> bool:
	return not is_gap(cell) and TileDefs.get_def(_world.get_tile(cell)).get("well", false)


# --- Rules -------------------------------------------------------------------------------

## A wall, window, door, pillar or rock near enough below this cell. `without`: a cell to leave out.
func is_held(cell: Vector2i, without: Vector2i = Vector2i.MAX) -> bool:
	for x in range(-HOLD, HOLD + 1):
		for y in range(-HOLD, HOLD + 1):
			var low := below(cell + Vector2i(x, y))
			if low == without or _world.heights.at(low) != Levels.of(cell) - 2:
				continue
			if _world.building.is_wall(low) or _is_pillar(low):
				return true
	return false


func _is_pillar(cell: Vector2i) -> bool:
	return _world.building.piece_at(cell).ends_with("pillar")


## Why there can't be a floor on this level here, or "". Whoever builds it still has to pay.
func floor_problem(cell: Vector2i) -> String:
	if _world.map == null:
		return "This old world has no upper floors"
	var spot := Levels.flat(cell)
	if _world.heights.at(spot) >= Levels.of(cell) - 1 or _world.heights.is_slope(spot) or _world.heights.is_edge(spot):
		return "The hill is in the way"
	if _world.landmarks.blocks(spot):
		return "Something is in the way"
	if _world.heights.decks.has(cell) or _world.heights.decks.has(Levels.on(cell, Levels.of(cell) - 1)) and not has(Levels.on(cell, Levels.of(cell) - 1)):
		return "A bridge is in the way" if not has(cell) else "There is a floor already"
	return "" if is_held(cell) else "Too far out: a floor needs a wall or pillar within %d tiles below" % HOLD


## Would some floor above lose its last support without the piece on this cell?
func holds_up(cell: Vector2i) -> bool:
	if _world.heights.decks.is_empty() or _is_top(cell) or not (_world.building.is_wall(cell) or _is_pillar(cell)):
		return false
	var up := above(cell)
	for x in range(-HOLD, HOLD + 1):
		for y in range(-HOLD, HOLD + 1):
			if has(up + Vector2i(x, y)) and not is_held(up + Vector2i(x, y), cell):
				return true
	return false


## Why this piece can't be taken down, or "".
func keeps(cell: Vector2i, id: String) -> String:
	if holds_up(cell):
		return "It holds up the floor above"
	if is_well(cell):
		return "Take the stairs down from below"
	if has(cell) and Building.is_cover(id) and _world.world_to_cell(_world.player.position) == cell:
		return "Step off it first"
	return ""


# --- Stairs ------------------------------------------------------------------------------

## Why stairs can't go on this cell, or "". They rise up the screen, to the tile behind them.
func stairs_problem(cell: Vector2i, id: String) -> String:
	var up := above(cell)
	var landing := up + Vector2i.UP
	var ground: int = _world.heights.at(cell)
	if Levels.is_inside(cell) and not has(cell):
		return "Not under the ground"
	if _is_top(cell):
		return TOO_HIGH
	if _world.heights.real(cell + Vector2i.DOWN) == cell or _world.heights.at(_world.heights.real(cell + Vector2i.DOWN)) != ground or is_gap(cell + Vector2i.DOWN) or not _world.is_open(cell + Vector2i.DOWN):
		return "Leave a free tile in front of the stairs"
	if Levels.is_deep(cell):
		return "Too deep for stairs. A mine shaft leads down here"
	if Levels.is_cave(cell):   # out of the caves, to wherever this is
		if _world.map == null or _world.heights.at(up) != 0 or _world.heights.is_slope(up) or _world.heights.is_edge(up):
			return "There is a hill above"
		return "" if _world.building.why_not("torch", up) == "" and _world.is_open(landing) and _world.heights.at(landing) == 0 else "Something stands in the way above"
	if has(up) and (_world.get_tile(up) != _world.cover_at(up) or not _world.building.is_free(up)):
		return "Something stands in the way upstairs"
	if has(landing) and not _world.is_open(landing):
		return "Something stands in the way upstairs"
	for spot: Vector2i in [up, landing]:
		if not has(spot):
			var why := floor_problem(spot)
			if why != "" and not why.begins_with("Too far"):   # the stairs hold these two
				return why
	var price := stairs_price(cell, id)
	if not Crafting.costless and _world.building.stores.count(id) == 0:
		for raw: String in price:
			if _world.building.stores.count(raw) < int(price[raw]):
				return "Needs %d %s with the floor above" % [price[raw], ItemDefs.display_name(raw).to_lower()]
	return ""


## With the two tiles of floor that they lead to.
func stairs_price(cell: Vector2i, id: String) -> Dictionary:
	var out := Hammer.worth(id)
	if Levels.is_cave(cell):
		return out
	var missing := [above(cell), above(cell) + Vector2i.UP].filter(func(spot: Vector2i) -> bool: return not has(spot)).size()
	var laid := Hammer.worth(Hammer.piece_of("floor", Hammer.parts(id)[1]), missing) if missing > 0 else {}
	for raw: String in laid:
		out[raw] = int(out.get(raw, 0)) + int(laid[raw])
	return out


## Builds stairs and the opening above them. Returns what Ctrl+Z needs.
func put_stairs(id: String, cell: Vector2i) -> Dictionary:
	var up := above(cell)
	var laid := Hammer.piece_of("floor", Hammer.parts(id)[1])
	var price := stairs_price(cell, id)
	var step := begin([cell, up, up + Vector2i.UP], id)
	if not Crafting.costless:
		step["paid"] = _world.building.stores.take({id: 1} if _world.building.stores.count(id) > 0 else price)   # one from before goes first
	for spot: Vector2i in [up, up + Vector2i.UP]:
		if not has(spot) and Levels.of(spot) > 0:
			_world.set_tile(spot, TileDefs.id_of(Building.PIECES[laid]))
	_world.set_tile(up, TileDefs.id_of("STAIRWELL"))
	_world.set_tile(cell, TileDefs.id_of(Building.PIECES[id]))
	return end(step)


## The stairs on this cell are gone: the opening above closes.
func close_well(cell: Vector2i) -> void:
	var up := above(cell)
	if is_well(up):
		_world.set_tile(up, _world.data.below_top(up))


## The level after a step to this spot: in the middle of a staircase you change floors.
func level_after(level: int, to: Vector2) -> int:
	if _world.map == null:
		return level
	var at := to + Bodies.MIDDLE
	var cell: Vector2i = _world.heights.real(_world.cell_on(at, level))
	var upper: bool = at.y < _world.cell_to_world(cell).y
	if upper and _is_steps(cell) and is_well(above(cell)):
		return Levels.of(above(cell))
	if not upper and is_well(cell):
		return Levels.of(below(cell))
	return level


## Stairs have two sides and one end: you go up from the south and come out in the north.
func blocks(cell: Vector2i, box: Rect2, creature: bool) -> bool:
	var steps := _is_steps(cell)
	if not steps and not is_well(cell):
		return false
	var corner: Vector2 = _world.cell_to_world(cell) - Vector2(8, 8)
	if creature:
		return box.intersects(Rect2(corner, Vector2(16, 16)))
	return box.intersects(Rect2(corner - Vector2(EDGE, 0), Vector2(EDGE * 2.0, 16))) \
		or box.intersects(Rect2(corner + Vector2(16.0 - EDGE, 0), Vector2(EDGE * 2.0, 16))) \
		or box.intersects(Rect2(corner + Vector2(0, 0.0 if steps else 12.0), Vector2(16, 4)))


# --- A whole floor at once ----------------------------------------------------------------

## One more floor on the room around this cell, or the room you are in.
func plan(cell: Vector2i, of: String) -> Plan:
	var wanted := [cell, of, _world.building.changes, _world.building.stores.stamp(), GameState.roofs.size(), Crafting.costless]
	if _plan == null or wanted != _plan_for:
		_plan_for = wanted
		_plan = _make_plan(cell, of)
	return _plan


func room_at(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if is_gap(cell):
		return out
	out = _world.building.room(cell)
	for step in Roofs.AROUND:   # you may point at a wall from outside
		if out.is_empty() and _world.building.is_wall(cell):
			out = _world.building.room(cell + step)
	if out.is_empty():
		out = _world.building.room(_world.heights.real(_world.world_to_cell(_world.player.position)))
	return out


func _make_plan(cell: Vector2i, of: String) -> Plan:
	var out := Plan.new()
	out.room = room_at(cell)
	if out.room.is_empty():
		out.why = "Stand in a house first: walls all round and a door"
		return out
	if out.room.any(_world.landmarks.homes.is_theirs):
		out.why = Homes.THEIRS
		return out
	if _world.level < 0 or (Levels.is_inside(out.room[0]) and not has(out.room[0])):
		out.why = "Not under the ground"
		return out
	if _is_top(out.room[0]):
		out.why = TOO_HIGH
		return out
	var inner := {}
	for low in out.room:
		inner[low] = true
	var around := {}
	for low in out.room:
		for step in Roofs.AROUND:
			if not inner.has(low + step):
				around[low + step] = true
	if out.room.all(is_covered):
		out.why = "There is a floor above already. Go up to build on"
		return out
	var laid := Hammer.piece_of("floor", of)
	for low: Vector2i in inner.keys() + around.keys():
		var up := above(low)
		if has(up):
			continue
		var why := floor_problem(up)
		if why != "":
			out.why = "Too wide: put a pillar in the middle first" if why.begins_with("Too far") else why
			return out
		var piece := ""
		if around.has(low):
			var def := TileDefs.get_def(_world.get_tile(low))
			var hole: bool = def.has("door") or _world.building.piece_at(low).ends_with("window")
			piece = Hammer.piece_of("window" if hole else "wall", of)
		out.cells[up] = [laid, piece]
	if not out.room.any(_is_steps):
		out.stairs = spot_for_stairs(inner)
		if out.stairs == Vector2i.MAX:
			out.why = NO_STAIRS
			return out
		out.stair_id = Hammer.piece_of("staircase", of)
	_plan_roof(out, inner, around, of)
	count(out)
	return out


## In a corner at the back, not in front of a door.
func spot_for_stairs(room: Dictionary) -> Vector2i:
	var best := Vector2i.MAX
	var least := INF
	var me: Vector2i = _world.world_to_cell(_world.player.position)
	for low: Vector2i in room:
		if not (room.has(low + Vector2i.UP) and room.has(low + Vector2i.DOWN)) or low == me or not _world.building.is_free(low):
			continue
		if _world.get_tile(low) != _world.cover_at(low) and TileDefs.get_def(_world.get_tile(low)).get("built", false):
			continue   # furniture
		if not _world.is_open(low) or not _world.is_open(low + Vector2i.DOWN) or not _world.is_open(low + Vector2i.UP):
			continue
		if _is_steps(low + Vector2i.UP) or is_well(low + Vector2i.DOWN):
			continue   # the way to other stairs
		var cost := float(low.y) * 2.0
		for step in BESIDE:
			var next := low + step
			if TileDefs.is_door(_world.get_tile(next)) or TileDefs.is_door(_world.get_tile(next + step)):
				cost += 40.0
		if room.has(low + Vector2i.LEFT) and room.has(low + Vector2i.RIGHT):
			cost += 15.0          # against a side wall
		if room.has(low + Vector2i.RIGHT):
			cost += 1.0
		if cost < least:
			least = cost
			best = low
	return best


## The roof moves up. Without one the new floor gets its own.
func _plan_roof(out: Plan, inner: Dictionary, around: Dictionary, of: String) -> void:
	var roofs: Dictionary = GameState.roofs
	for low: Vector2i in inner.keys() + around.keys():
		if not roofs.has(low):
			continue
		var shared: bool = around.has(low) and Roofs.AROUND.any(func(step: Vector2i) -> bool:
			return not inner.has(low + step) and roofs.get(low + step, ["", 0, false])[2])
		if not shared:
			out.roof[low] = above(low)
	var kept := out.room.filter(func(low: Vector2i) -> bool: return roofs.has(low))
	if kept.size() == out.room.size():
		out.roof_id = roofs[kept[0]][0]
		out.roof_shape = roofs[kept[0]][1]
		for low: Vector2i in around:
			if not out.roof.has(low):
				out.new_roof.append(above(low))
		return
	out.roof_id = Hammer.piece_of("roof", of)
	var spots := {}
	for low: Vector2i in inner.keys() + around.keys():
		spots[low] = true
		if not out.roof.has(low):
			out.new_roof.append(above(low))
	out.roof_shape = Hammer.house_roof(Roofs.box_of(spots))


## Adds up the price, and says what you lack.
func count(out: Plan) -> void:
	var pieces := []
	for up: Vector2i in out.cells:
		pieces.append_array(out.cells[up].filter(func(id: String) -> bool: return id != ""))
	if out.stair_id != "":
		pieces.append(out.stair_id)
	for low in out.room:
		if out.new_roof.has(above(low)):
			pieces.append(out.roof_id)
	for id: String in pieces:
		for raw: String in Hammer.worth(id):
			out.price[raw] = int(out.price.get(raw, 0)) + int(Hammer.worth(id)[raw])
	if not Crafting.costless:
		for raw: String in out.price:
			if _world.building.stores.count(raw) < int(out.price[raw]):
				out.why = "Needs %d %s, you have %d" % [out.price[raw], ItemDefs.display_name(raw).to_lower(), _world.building.stores.count(raw)]


## What the hammer would add to a house here: one more floor or a cellar. Null for other shapes.
func plan_of(shape: String, cell: Vector2i, of: String) -> Plan:
	return cellars.plan(cell, of) if shape == Hammer.CELLAR else plan(cell, of) if shape == Hammer.STOREY else null


## Builds it. False if it did not work.
func build(cell: Vector2i, of: String) -> bool:
	_plan = null
	var what := plan(cell, of)
	_plan = null
	if what.why != "":
		_world.hud.toast(what.why, 2.5)
		return false
	var touched: Array = what.cells.keys()
	if what.stairs != Vector2i.MAX:
		touched.append(what.stairs)
	var step := begin(touched, Hammer.STOREY)
	if not Crafting.costless:
		step["paid"] = _world.building.stores.take(what.price)
	for up: Vector2i in what.cells:
		var place: Array = what.cells[up]
		_world.set_place(up, [WorldData.NOTHING, TileDefs.id_of(Building.PIECES[place[0]]),
			TileDefs.id_of(Building.PIECES[place[1]]) if place[1] != "" else WorldData.NOTHING])
	if what.stairs != Vector2i.MAX:
		_world.set_tile(above(what.stairs), TileDefs.id_of("STAIRWELL"))
		_world.set_tile(what.stairs, TileDefs.id_of(Building.PIECES[what.stair_id]))
	var paid := {}
	for low in what.room:
		paid[above(low)] = true
	for low: Vector2i in what.roof:
		step["roofs"][low] = GameState.roofs[low]
		step["roofs"][what.roof[low]] = null
		GameState.roofs[what.roof[low]] = GameState.roofs[low]
		GameState.roofs.erase(low)
	for up in what.new_roof:
		step["roofs"][up] = null
		GameState.roofs[up] = [what.roof_id, what.roof_shape, paid.has(up)]
	_world.roofs.changed()
	_world.building.drag.note([end(step)])
	for i in mini(what.room.size(), 6):
		_world.effects.puff(what.room[i * what.room.size() / mini(what.room.size(), 6)])
	_world.audio.play(_world.building.best_tool(Hammer.piece_of("wall", of)))
	_world.hud.toast("One floor more. Walk up the stairs from below" if what.stairs != Vector2i.MAX else "One floor more", 3.5)
	return true


# --- Taking back ----------------------------------------------------------------------------

func begin(cells: Array, id: String) -> Dictionary:
	var before := {}
	for cell: Vector2i in cells:
		before[cell] = _world.data.at(cell) if not is_gap(cell) else []
	return {"id": id, "storey": before, "after": {}, "paid": {}, "roofs": {}}


func end(step: Dictionary) -> Dictionary:
	for cell: Vector2i in step["storey"]:
		step["after"][cell] = _world.data.at(cell)
	return step


## Ctrl+Z (build_drag.gd). False if you are up there, or something changed since.
func undo(step: Dictionary) -> bool:
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	for drop: Drops.Drop in _world.drops.all():
		if step["after"].has(_world.cell_on(drop.position, drop.level)) and drop.level < 0:
			return false
	for cell: Vector2i in step["after"]:
		if Levels.is_cave(cell) and Levels.is_cave(here):
			return false
		if cell == here or _world.data.at(cell) != step["after"][cell] or GameState.storage.has(cell):
			return false
		if step["storey"][cell] == [] and (Levels.of(here) == Levels.of(cell) or is_covered(cell)):
			return false
	for cell: Vector2i in step["roofs"]:
		if step["roofs"][cell] == null and not GameState.roofs.has(cell):
			return false
	for cell: Vector2i in step["roofs"]:
		if step["roofs"][cell] == null:
			GameState.roofs.erase(cell)
	for cell: Vector2i in step["roofs"]:
		if step["roofs"][cell] != null:
			GameState.roofs[cell] = step["roofs"][cell]
	_world.roofs.changed()
	for cell: Vector2i in step["storey"]:
		if step["storey"][cell] == []:
			_world.set_tile(cell, _world.original_tile(cell))
		else:
			_world.set_place(cell, step["storey"][cell])
	_world.building.keep(step["paid"], here)
	return true


# --- Changes ---------------------------------------------------------------------------------

## A tile of an upper floor is different now, or gone.
func changed(cell: Vector2i) -> void:
	_built += 1
	_dirty = true
	for house in houses:
		if house.cells.has(cell) or BESIDE.any(func(step: Vector2i) -> bool: return house.cells.has(cell + step)):
			_undress(house)


func _regroup() -> void:
	_dirty = false
	var old := {}
	for house in houses:
		old[house.cells.hash()] = house
	houses = []
	var seen := {}
	for start: Vector2i in _world.heights.decks:
		if seen.has(start) or not has(start):
			continue
		var house := House.new()
		var queue: Array[Vector2i] = [start]
		seen[start] = true
		house.base = Levels.HIGHEST
		while not queue.is_empty():
			var cell: Vector2i = queue.pop_back()
			house.cells[cell] = true
			house.spots[Levels.flat(cell)] = true
			house.base = mini(house.base, Levels.of(cell) - 1)
			for next: Vector2i in BESIDE.map(func(step: Vector2i) -> Vector2i: return cell + step) + [Levels.on(cell, Levels.of(cell) + 1), Levels.on(cell, Levels.of(cell) - 1)]:
				if Levels.of(next) > 0 and has(next) and not seen.has(next):
					seen[next] = true
					queue.append(next)
		house.box = Roofs.box_of(house.spots)
		var before: House = old.get(house.cells.hash())
		if before != null and before.cells == house.cells:
			house = before
			old.erase(house.cells.hash())
		else:
			for other: House in old.values():   # it grew: no jump
				if other.cells.keys().any(func(cell: Vector2i) -> bool: return house.cells.has(cell)):
					house.solid = other.solid
					house.drop = other.drop
		houses.append(house)
	for house: House in old.values():
		_undress(house)


func house_of(spot: Vector2i) -> House:
	for house in houses:
		if house.spots.has(spot):
			return house
	return null


# --- Seeing it --------------------------------------------------------------------------------

## The level that the ground or floor under the player would have in a house.
func _my_level() -> int:
	if _world.level < 0:
		return -1
	var ground: int = _world.bodies.floor_of(_world.level, _world.player.position)
	return ground + 1 if ground != Bodies.NONE else 0


func _is_in(house: House) -> bool:
	return _world.level >= 0 and house.spots.has(_world.cell_on(_world.player.position, 0))


## Is this cell out of sight, because you are on a floor above it?
func hides(cell: Vector2i) -> bool:
	if houses.is_empty() or not player_is_up() or Levels.of(cell) < 0:
		return false
	var house := house_of(_world.cell_on(_world.player.position, 0))
	return house != null and house.spots.has(Levels.flat(cell)) and _world.heights.at(cell) < _world.level - 1


## Can you see what lies or stands on this upper floor? Only from the floor itself.
func shows(cell: Vector2i) -> bool:
	return Levels.of(cell) == _world.level


## How a piece on an upper floor looks now: how solid, and how many px higher than its tile.
func look(cell: Vector2i) -> Vector2:
	var house := house_of(Levels.flat(cell))
	return Vector2(1.0, HIGH) if house == null else Vector2(_solid(house, cell), _lift(house, cell))


func _solid(house: House, cell: Vector2i) -> float:
	if _is_in(house):
		if Levels.of(cell) == _my_level():
			return 1.0
		if Levels.of(cell) < _my_level():
			return 0.0
	return house.solid


func _lift(house: House, cell: Vector2i) -> float:
	return maxf(0.0, (Levels.of(cell) - house.base) * HIGH - house.drop)


func update(delta: float) -> void:
	if _dirty:
		_regroup()
	_hide_below()
	var up := player_is_up()
	var mine: House = house_of(_world.cell_on(_world.player.position, 0)) if up else null
	if mine != null and _veil_for != mine:
		_veil_for = mine
		_draw_veil(mine)
	_shown = move_toward(_shown, DIM if mine != null else 0.0, FADE * delta)
	_veil.visible = _shown > 0.0
	(_veil.material as ShaderMaterial).set_shader_parameter("shown", _shown)
	_veil.position = _world.player.position.floor()
	var looking: Vector2i = _world.open_air(_world.player.position + _world.creative.away)
	for house in houses:
		var near: bool = _world.level >= 0 and house.box.grow(NEAR).has_point(looking) and not (_world.in_hill() and house.spots.keys().any(_world.inside.hides))
		if not near:
			_undress(house)
			continue
		var fresh := not house.drawn
		if fresh:
			_dress(house)
		var solid := _wanted(house)
		var drop := float((_world.level - house.base) * HIGH) if house == mine else 0.0
		var before := [house.solid, house.drop]
		house.solid = solid if fresh else move_toward(house.solid, solid, FADE * delta)
		house.drop = move_toward(house.drop, drop, RISE * delta)
		if fresh or before != [house.solid, house.drop] or _world.building.changes != _last_changes or _last_level != _my_level():
			_show(house)
	_last_changes = _world.building.changes
	_last_level = _my_level()


var _last_changes := -1
var _last_level := -1


## In the house you are in, what is above you is gone. In front of someone it is see-through.
func _wanted(house: House) -> float:
	if _world.roofs.unseen or _is_in(house):
		return 0.0
	if _covers(house, _world.player.position):
		return Roofs.BEHIND
	for one: Creature in _world.creatures():
		if not house.spots.has(_world.cell_on(one.position, 0)) and _covers(house, one.position):
			return Roofs.BEHIND
	return 1.0


func _covers(house: House, at: Vector2) -> bool:
	if not Rect2(house.box.position * 16, house.box.size * 16).grow(HIGH * Levels.HIGHEST + 16.0).has_point(at):
		return false
	for cell: Vector2i in house.cells:
		var s: Sprite2D = _world._chunks.objects.get(cell)
		if s != null and s.position.y > at.y and absf(s.position.x - at.x) < 24.0 and _world.controls.aim.hides(s, at):
			return true
	return false


func _dress(house: House) -> void:
	house.drawn = true
	for cell: Vector2i in house.cells:
		var def := TileDefs.get_def(_world.get_tile(cell))
		_world._chunks.draw_upstairs(cell, def)
		if not def.get("connects", false):
			house.floors[cell] = [_floor(cell, _under), _floor(cell, self)]


func _undress(house: House) -> void:
	if not house.drawn:
		return
	house.drawn = false
	for pair: Array in house.floors.values():
		for part: Sprite2D in pair:
			part.queue_free()
	house.floors = {}
	for cell: Vector2i in house.cells:
		_world._chunks._remove_object(cell)


## A tile of floor, or the opening over the stairs.
func _floor(cell: Vector2i, onto: Node2D) -> Sprite2D:
	var part := Sprite2D.new()
	part.region_enabled = true
	if is_well(cell):
		part.texture = load("res://assets/art/steps.png")
		part.region_rect = Rect2(48 + 4, _row_of(cell) * 34 + 18, 16, 16)
	else:
		var look_of: Dictionary = _world._chunks.cover_picture(cell)
		part.texture = look_of["texture"]
		part.region_rect = look_of["region"]
	part.position = _world.cell_to_world(cell)
	onto.add_child(part)
	if not has(cell + Vector2i.DOWN):   # you see how thick it is
		var front := Sprite2D.new()
		front.texture = part.texture
		front.region_enabled = true
		front.region_rect = Rect2(part.region_rect.position, Vector2(16, THICK))
		front.modulate = Color(0.5, 0.45, 0.5)
		front.position.y = 8.0 + THICK / 2.0
		front.name = "Front"
		part.add_child(front)
	return part


## The material of the stairs below an opening.
func _row_of(cell: Vector2i) -> int:
	var def := TileDefs.get_def(_world.get_tile(below(cell)))
	return int(def["object"]["row"]) if def.has("steps") else 0


func _show(house: House) -> void:
	for cell: Vector2i in house.cells:
		var solid := _solid(house, cell)
		var lift := _lift(house, cell)
		var s: Sprite2D = _world._chunks.objects.get(cell)
		if s != null:
			place(cell, s, solid, lift)
		if house.floors.has(cell):
			var on_it: bool = _is_in(house) and Levels.of(cell) == _my_level()
			var flat: Sprite2D = house.floors[cell][0]
			var high: Sprite2D = house.floors[cell][1]
			flat.visible = on_it
			_raise(flat, lift)
			high.visible = not on_it and solid > 0.0
			high.modulate.a = solid
			# over what stands on the tile below, under what stands on this one
			var order := 6.0 + Levels.of(cell) - 1 - 0.5
			high.position.y = _world.cell_to_world(cell).y + order
			_raise(high, order + lift)


func _raise(part: Sprite2D, px: float) -> void:
	part.offset.y = -px
	if part.has_node("Front"):
		(part.get_node("Front") as Node2D).position.y = 8.0 + THICK / 2.0 - px


## Moves a picture to its floor. The point that it is sorted by stays on the ground.
func place(cell: Vector2i, s: Sprite2D, solid: float, lift: float) -> void:
	var was: Vector2 = s.get_meta("storey", Vector2.ZERO)   # px up, px of sorting
	var order := float(Levels.of(cell) - 1)
	s.position.y += order - was.y
	s.offset.y += was.x - lift + was.y - order
	for part: Node2D in s.get_children():
		part.position.y += was.x - lift + was.y - order
	s.set_meta("storey", Vector2(lift, order))
	s.modulate.a = solid
	s.visible = solid > 0.0


## Called for every picture that is put on an upper floor.
func dress(cell: Vector2i, s: Sprite2D) -> void:
	if is_well(cell):
		s.region_rect.position.y = _row_of(cell) * s.region_rect.size.y
	var now := look(cell)
	place(cell, s, now.x, now.y)


## The opening over a cellar: the hole in the floor under its railing.
func open(cell: Vector2i, s: Sprite2D) -> void:
	s.region_rect.position.y = _row_of(cell) * s.region_rect.size.y
	var hole := Sprite2D.new()
	hole.texture = s.texture
	hole.region_enabled = true
	hole.region_rect = Rect2(48 + 4, _row_of(cell) * 34 + 18, 16, 16)
	hole.position = _world.cell_to_world(cell) - s.position
	hole.z_as_relative = false
	hole.z_index = -1
	s.add_child(hole)


## Upstairs, the things on the floors below go out of sight.
func _hide_below() -> void:
	var house: House = house_of(_world.cell_on(_world.player.position, 0)) if player_is_up() else null
	var now := [house, _world.level if house != null else 0, _world.building.changes]
	if now == _covered:
		return
	_covered = now
	var hidden := {}
	if house != null:
		for spot: Vector2i in house.spots:
			if _world.heights.at(spot) < _world.level - 1:
				hidden[spot] = true
	for spot: Vector2i in _hidden:
		if not hidden.has(spot) and _world._chunks.objects.has(spot):
			_world._chunks.objects[spot].show()
	for spot: Vector2i in hidden:
		if _world._chunks.objects.has(spot):
			_world._chunks.objects[spot].hide()
	_hidden = hidden
	_world.show_things()


## The land outside lies lower: it gets darker further away from the house.
func _draw_veil(house: House) -> void:
	var area := house.box.grow(VEIL_ROOM)
	var picture := Image.create_empty(area.size.x, area.size.y, false, Image.FORMAT_R8)
	picture.fill(Color.WHITE)
	for x in area.size.x:
		for y in area.size.y:
			var spot := area.position + Vector2i(x, y)
			if range(2).any(func(down: int) -> bool: return house.spots.has(spot + Vector2i(0, down))):   # the wall at the back
				picture.set_pixel(x, y, Color.BLACK)
	var veil := _veil.material as ShaderMaterial
	veil.set_shader_parameter("dim", ImageTexture.create_from_image(picture))
	veil.set_shader_parameter("corner", Vector2(area.position * 16))
	veil.set_shader_parameter("tiles", Vector2(area.size))
