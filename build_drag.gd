class_name BuildDrag
extends RefCounted
## Placing many pieces at once (2.6, D-102): hold the right button and drag. Walls and fences
## make a straight line, or the outline of a room when you drag across; floors fill the box.
## Also remembers what was placed, so Ctrl+Z can take it back.

const MOST := 16          # tiles each way
const STEPS := 20         # how far back you can go
const FAR := 24.0         # tiles from you: further off nothing is taken back
const LOOK_AGAIN := 200   # ms between two looks at whether it still fits
enum {OK, SAME, SHORT, BAD}   # fits; stays as it is; not enough pieces; no room

var id := ""              # what is being dragged, "" when nothing is
var from := Vector2i.ZERO
var path: Array = []      # the cells of the last drag, from its start on

var _world: Node2D
var _to := Vector2i.ZERO
var _plan_of_house := {}
var _plan := {}           # cell -> OK, SAME, SHORT or BAD
var _looked := 0
var _house := {}          # cell -> piece, while a whole house is planned (hammer.gd)
var _house_for := []
var _floors := {}         # cell -> the floor under it, while a plan is shown
var _why := ""             # what stops the house
var _steps: Array[Array] = []   # of what Building.put() returned


func _init(world: Node2D) -> void:
	_world = world


## Walls, fences, floors and rails. Paths are drawn freely instead, and the rest goes one at a time.
static func can_drag(piece: String) -> bool:
	if Building.is_line(piece):
		return true
	if not Building.PIECES.has(piece):
		return false
	var shape := piece.get_slice("_", piece.get_slice_count("_") - 1)
	return shape in ["wall", "halfwall", "fence", "floor", "table", "counter", "bench", "rails", "dock"]


func is_active() -> bool:
	return id != ""


func start(piece: String, cell: Vector2i) -> bool:
	if not piece in [Hammer.HOUSE, Hammer.PLAN, Hammer.COPY]:
		if not can_drag(piece) and not (_world.building.hammer.is_held() and Building.is_cover(piece)):
			return false
		if not _world.building.can_place(piece, cell) and not (Building.is_line(piece) and _world.building.line(piece).is_node(_world.heights.real(cell))):
			return false
	id = piece
	from = cell
	_to = cell
	_look()
	return true


func cancel() -> void:
	id = ""
	_plan = {}


func move(cell: Vector2i) -> void:
	cell = from + (cell - from).clampi(1 - MOST, MOST - 1)
	if cell == _to:
		return
	_to = cell
	_look()
	if id in Hammer.WHOLE:
		return           # the bar tells its size and price
	var fits := _plan.values().count(OK)
	var short := _plan.values().count(SHORT)
	_world.hud.toast("%s x%d%s" % [ItemDefs.display_name(id), fits + short, ", enough for %d" % _world.building.hammer.stock(id) if short > 0 else ""], 1.5)


## The cells of the drag, those near its start first.
static func shape(piece: String, a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var box := Rect2i(a.min(b), (a - b).abs() + Vector2i.ONE)
	var cells: Array[Vector2i]
	if piece.ends_with("rails") or Building.is_line(piece):   # there and round one corner, the long way first
		var corner := Vector2i(b.x, a.y) if box.size.x >= box.size.y else Vector2i(a.x, b.y)
		cells = BuildTools.filled(Rect2i(a.min(corner), (a - corner).abs() + Vector2i.ONE))
		for cell in BuildTools.filled(Rect2i(b.min(corner), (b - corner).abs() + Vector2i.ONE)):
			if cell != corner:
				cells.append(cell)
	elif Building.is_cover(piece) or piece.ends_with("table"):
		cells = BuildTools.filled(box)
	elif box.size.x > 2 and box.size.y > 2:
		cells = BuildTools.outline(box)
	elif box.size.x >= box.size.y:   # straight, even if your hand slips a little
		cells = BuildTools.filled(Rect2i(box.position.x, a.y, box.size.x, 1))
	else:
		cells = BuildTools.filled(Rect2i(a.x, box.position.y, 1, box.size.y))
	cells.sort_custom(func(one: Vector2i, two: Vector2i) -> bool:
		var near := absi(one.x - a.x) + absi(one.y - a.y)
		var far := absi(two.x - a.x) + absi(two.y - a.y)
		return near < far if near != far else one < two)
	return cells


## What would happen on every cell.
func plan() -> Dictionary:
	if Time.get_ticks_msec() - _looked > LOOK_AGAIN:
		_look()
	return _plan


func _look() -> void:
	_looked = Time.get_ticks_msec()
	if id == Hammer.HOUSE:
		_plan = house_plan()
		return
	if id in Hammer.WHOLE:
		_plan = {}
		return
	_plan = {}
	var left: int = _world.building.hammer.stock(id)
	path = shape(id, from, _to)
	for cell in path:
		var state := BAD
		if _stays(cell):
			state = SAME
		elif _world.building.can_place(id, cell) or (id == Docks.ITEM and Docks.problem(_world, cell, _held_up()) == ""):
			state = OK if left > 0 else SHORT
			left -= 1
		_plan[cell] = state


## The boards of this drag that are sure to go in: others can follow them.
func _held_up() -> Dictionary:
	var out := {}
	for cell: Vector2i in _plan:
		if _plan[cell] != BAD:
			out[cell] = true
	return out


# --- A whole house (hammer.gd) -------------------------------------------------------------

func house_box() -> Rect2i:
	if is_active():
		return Hammer.house_box(from, _to)
	var cell: Vector2i = _world.controls.target_cell()
	return Hammer.house_box(cell, cell)


## What would happen on every cell of the house you point at.
func house_plan() -> Dictionary:
	var hammer: Hammer = _world.building.hammer
	var box := house_box()
	var wanted := [box, hammer.kind(), Time.get_ticks_msec() / LOOK_AGAIN]
	if wanted == _house_for:
		return _plan_of_house
	_house_for = wanted
	_house = Hammer.house(box, hammer.kind())
	_why = hammer.house_problem(box, hammer.kind())
	_plan_of_house = {}
	for cell: Vector2i in _house:
		var state := OK if _why == "" else SHORT
		if _world.building.piece_at(cell) == _house[cell]:
			state = SAME
		elif not _world.building.can_place(_house[cell], cell):
			state = BAD
		_plan_of_house[cell] = state
	return _plan_of_house


# --- A plan (plans.gd) ---------------------------------------------------------------------

## The top left corner of the building you point at.
func plan_corner() -> Vector2i:
	return _world.building.hammer.plans.corner(_to if is_active() else _world.controls.target_cell(), _world.building.hammer.plans.now())


## What would happen on every cell of it.
func whole_plan() -> Dictionary:
	var plans: Plans = _world.building.hammer.plans
	var what := plans.now()
	var at := plan_corner()
	var wanted := [what, at, Time.get_ticks_msec() / LOOK_AGAIN]
	if wanted == _house_for:
		return _plan_of_house
	_house_for = wanted
	_house = {}
	_floors = {}
	_why = plans.problem(what, at)
	_plan_of_house = {}
	var down := plans.pieces(what)
	for spot: Vector2i in down:
		var ids: Array = down[spot]
		var cell := at + spot
		_house[cell] = ids[-1]
		if ids.size() > 1:
			_floors[cell] = ids[0]
		var state := OK if _why == "" else SHORT
		if ids.all(func(one: String) -> bool: return plans.is_there(one, cell)):
			state = SAME
		elif not ids.all(func(one: String) -> bool: return plans.is_there(one, cell) or _world.building.can_place(one, cell)):
			state = BAD
		_plan_of_house[cell] = state
	return _plan_of_house


func plan_problem() -> String:
	whole_plan()
	return _why


## The floor under the piece on a cell, or "".
func floor_on(cell: Vector2i) -> String:
	return _floors.get(cell, "")


func _finish_plan() -> int:
	_house_for = []
	var why := plan_problem()
	var plans: Plans = _world.building.hammer.plans
	var what := plans.now()
	var at := plan_corner()
	cancel()
	if why != "":
		_world.hud.toast(why, 2.5)
		return 0
	var steps := plans.build(what, at)
	if steps.is_empty():
		_world.hud.toast("That is there already")
		return 0
	note(steps)
	_world.collection.add("blueprints", plans.chosen, 1)   # not in it if it is your own
	for corner in [Vector2i.ZERO, Vector2i(what.size.x - 1, 0), Vector2i(0, what.size.y - 1), what.size - Vector2i.ONE]:
		_world.effects.puff(at + corner)
	_world.audio.play(_world.building.best_tool(what.things.values()[0]))
	_world.hud.toast("%s is ready. Ctrl+Z takes it back" % what.title, 3.0)
	return steps.size()


## The box you drag to copy what stands in it.
func copy_box() -> Rect2i:
	return Rect2i(from.min(_to), (from - _to).abs() + Vector2i.ONE)


## The piece that goes on a cell.
func piece_on(cell: Vector2i) -> String:
	return _house.get(cell, "")


func house_problem() -> String:
	house_plan()
	return _why


func _finish_house() -> int:
	_house_for = []
	var why := house_problem()
	var hammer: Hammer = _world.building.hammer
	var box := house_box()
	cancel()
	if why != "":
		_world.hud.toast(why, 2.5)
		return 0
	var steps := hammer.build_house(box, hammer.kind())
	note(steps)
	for corner in [Vector2i.ZERO, Vector2i(box.size.x - 1, 0), Vector2i(0, box.size.y - 1), box.size - Vector2i.ONE]:
		_world.effects.puff(box.position + corner)
	_world.audio.play(_world.building.best_tool(Hammer.piece_of("wall", hammer.kind())))
	_world.hud.toast("Your house stands. Ctrl+Z takes it back", 3.0)
	return steps.size()


## The same piece, or a door, gate or window in the way of a wall or fence: those are meant to be there.
func _stays(cell: Vector2i) -> bool:
	if Building.is_line(id):
		return _world.building.line(id).is_node(_world.heights.real(cell))
	var there: String = _world.building.piece_at(cell)
	if _world.storeys.is_gap(cell):
		return false
	if there == id or (Building.is_cover(id) and _world.cover_at(cell) == TileDefs.id_of(Building.PIECES[id])):
		return true
	if from != _to and Building.is_half(id) and TileDefs.get_def(_world.get_tile(cell)).get("connects", false):
		return true   # a drag along your house leaves its walls as they are
	return _world.building.replaces(id, cell) and not can_drag(there) and not Building.is_cover(id)


## Builds it. Returns how many pieces were placed.
func finish() -> int:
	if not is_active():
		return 0
	if id == Hammer.HOUSE:
		return _finish_house()
	if id == Hammer.PLAN:
		return _finish_plan()
	if id == Hammer.COPY:
		var box := copy_box()
		cancel()
		_world.building.hammer.plans.copy(box)
		return 0
	_look()
	var piece := id
	var cells := _plan.keys().filter(func(cell: Vector2i) -> bool: return _plan[cell] == OK)
	var short: bool = _plan.values().has(SHORT)
	cancel()
	var turned: Array = _world.machines.redirect(path) if piece == Machines.BELT else []
	if cells.is_empty() and not turned.is_empty():
		note(turned)
		_world.audio.play("click")
		return 0
	if cells.is_empty():
		if short:
			_world.hud.toast(_world.building.hammer.short_of(piece), 1.6)
		elif Building.is_line(piece) and not _world.building.line(piece).use(from):   # a plain click on something
			_world.building.interact(from)
		return 0
	if not Building.is_line(piece):
		GameState.build_choice = piece
	var step := []
	_world.change_together(func() -> void:
		for cell: Vector2i in cells:
			step.append(_world.building.put(piece, cell)))
	note(turned + step)
	for i in mini(cells.size(), 12):    # a cloud here and there, not hundreds
		_world.effects.puff(cells[i * cells.size() / mini(cells.size(), 12)])
	_world.audio.play(_world.building.best_tool(piece))
	var what := "Placed %s" % ItemDefs.display_name(piece) if cells.size() == 1 else "Placed %s x%d" % [ItemDefs.display_name(piece), cells.size()]
	_world.hud.toast(what + (". You ran out" if short else ""), 1.5)
	return cells.size()


# --- Taking back ------------------------------------------------------------------

func note(step: Array) -> void:
	_steps.append(step)
	if _steps.size() > STEPS:
		_steps.pop_front()


## Ctrl+Z: what you placed last goes back into your bag, and what was there before returns.
func undo() -> bool:
	while not _steps.is_empty():
		var step: Array = _steps.pop_back()
		var done := [0]
		_world.change_together(func() -> void:
			for i in range(step.size() - 1, -1, -1):
				if _take_back(step[i]):
					done[0] += 1)
		if done[0] > 0:
			_world.audio.play(_world.building.best_tool(step[0]["id"]) if not step[0]["id"] in Hammer.WHOLE else "chop")
			var one: bool = step.all(func(made: Dictionary) -> bool: return made["id"] == step[0]["id"])
			_world.hud.toast("Took back %s%s" % ["the floor above" if step[0]["id"] == Hammer.STOREY else "the cellar" if step[0]["id"] == Hammer.CELLAR else ItemDefs.display_name(step[0]["id"]) if one else "the building", " x%d" % done[0] if one and done[0] > 1 else ""], 1.5)
			return true
	_world.hud.toast("Nothing to take back")
	return false


func _take_back(made: Dictionary) -> bool:
	if made.has("storey"):
		return _world.storeys.undo(made)
	if made.has("wired"):
		return _world.building.line(made["id"]).undo(made)
	if made.has("hung"):
		return _world.hangings.undo(made)
	if made.has("back"):
		return _world.roofs.undo(made)
	var cell: Vector2i = made["cell"]
	var old: String = made["old"]
	var gave: Dictionary = made["gave"]
	if _world.data.at(cell) != made["after"] or Levels.of(cell) != Levels.of(_world.world_to_cell(_world.player.position)) \
			or (made["before"].is_empty() and _world.world_to_cell(_world.player.position) == cell):
		return false     # something else happened there since, or you are on another level
	if made["id"] == Docks.ITEM and not _world.building.is_free(cell):
		return false     # someone would fall in
	if _world.cell_to_world(cell).distance_to(_world.player.position) > FAR * TileArt.TILE:
		return false
	if not GameState.storage.get(cell, {}).is_empty():
		return false
	if old != "" and not Building.is_cover(old) and not _world.building.is_free(cell):
		return false     # someone stands in the doorway
	if not Crafting.costless:
		if gave.keys().any(func(raw: String) -> bool: return _world.inventory.count(raw) < int(gave[raw])):
			return false     # you used what the old piece gave for something else
		for raw: String in gave:
			_world.inventory.remove(raw, int(gave[raw]))
	_world.effects.clear(cell)
	_world.building.restore(cell, made["before"])
	_world.building.keep(made["paid"], cell)
	return true
