class_name BuildTools
extends Node2D
## Creative building with the mouse (2.4): brush, line, box, frame, fill, replace, pick,
## select and paste, with undo. The left button builds, the right one takes the top layer
## away, the middle one picks. The buttons on screen are in build_bar.gd.

signal changed

const TOOLS: Array[String] = ["brush", "line", "box", "frame", "fill", "replace", "pick", "select", "paste"]
const SIZES: Array[int] = [1, 3, 5, 9]
const LAYERS: Array[String] = ["everything", "ground only", "floors only", "things only"]
const STEPS := 50           # how far undo goes back
const FILL_MOST := 2500     # tiles
const REPLACE_REACH := 24   # tiles around you, when nothing is selected
const NONE := Rect2i()
const GREEN := Color(0.55, 1.0, 0.6)
const GOLD := Color("ffe066")
const RED := Color("ff7a6a")

var active := false
var tool := "brush"
var size := 0               # step in SIZES
var layer := 0              # step in LAYERS: what erasing and pasting touch
var selection := NONE
var clipboard: Blueprint    # what Paste puts down

var _world: Node2D
var _undo: Array[Dictionary] = []   # {cell: [before, after]}
var _redo: Array[Dictionary] = []
var _stroke := {}           # the step being made
var _touched := {}          # cells this stroke already did
var _button := 0            # the mouse button that is held
var _from := Vector2i.ZERO  # where it went down
var _last := Vector2i.ZERO
var _pointer := Vector2i.ZERO
var _pictures := {}         # tile -> Texture2D, for what is about to be pasted


func _init(world: Node2D) -> void:
	_world = world
	z_index = 20


# --- Choosing -----------------------------------------------------------------

func choose(tool_name: String) -> void:
	if tool_name == "paste" and clipboard == null:
		return
	active = true
	tool = tool_name
	_let_go()
	changed.emit()


## Takes a tile in the hand. Tools that need none go back to the brush.
func hold(tile: String) -> void:
	_world.creative.brush = tile
	choose("brush" if tool in ["pick", "select", "paste"] else tool)


func stop() -> void:
	active = false
	selection = NONE
	_let_go()
	changed.emit()


func next_size(step: int = 1) -> void:
	size = posmod(size + step, SIZES.size())
	changed.emit()


func next_layer() -> void:
	layer = (layer + 1) % LAYERS.size()
	changed.emit()


# --- Changing cells, with undo ------------------------------------------------

## Everything undo has to bring back.
func _state(cell: Vector2i) -> Array:
	_world.get_tile(cell)  # loads the map there
	var chest: Variant = GameState.storage.get(cell)
	var soil: Variant = GameState.laid.get(cell)
	return [_world.data.at(cell), null if chest == null else chest.duplicate(true), null if soil == null else soil.duplicate(), GameState.turned.get(cell)]


func _put_state(cell: Vector2i, state: Array) -> void:
	_world.set_place(cell, state[0])
	for entry: Array in [[GameState.storage, state[1]], [GameState.laid, state[2]]]:
		if entry[1] == null:
			entry[0].erase(cell)
		else:
			entry[0][cell] = entry[1].duplicate(true)
	if state[3] != null:
		_world.furniture.face(cell, state[3])


## Nothing goes where a ruin stands, and nothing solid on top of you.
func _allowed(cell: Vector2i, type: int, clearing: bool = false) -> bool:
	return _world.in_bounds(cell) and not _world.landmarks.blocks(cell) \
		and (_world.heights.can_climb(cell, type == _world.T.STAIRS) if TileDefs.get_def(type).has("climb") else clearing or not _world.heights.is_slope(cell)) \
		and (TileDefs.is_walkable(type) or _world.player.noclip or cell != _world.world_to_cell(_world.player.position))


## Puts the slots of `place` that aren't NOTHING on a cell, from the bottom up.
func put(cell: Vector2i, place: Array) -> void:
	cell = _world.heights.real(cell)
	var top := WorldData.top(place)
	if top != WorldData.NOTHING and Bridges.is_deck(top):
		_put_bridge(Levels.flat(cell), top)
		return
	if _world.heights.decks.has(cell) and not _world.storeys.has(cell):
		return   # nothing stands on a bridge
	if top == WorldData.NOTHING or not _allowed(cell, top):
		return
	var before := _state(cell)
	var result: Array = before[0].duplicate()
	for slot in 3:
		if int(place[slot]) != WorldData.NOTHING:
			result[slot] = place[slot]
			for above in range(slot + 1, 3):
				result[above] = WorldData.NOTHING
	if result == before[0]:
		return
	GameState.storage.erase(cell)
	if int(place[WorldData.GROUND]) != WorldData.NOTHING:
		GameState.laid.erase(cell)
	_world.set_place(cell, place)
	_note(cell, before)


## A whole bridge over the gap that this cell is in.
func _put_bridge(cell: Vector2i, type: int) -> void:
	var plan: Bridges.Plan = _world.bridges.plan_over(cell, TileDefs.get_def(type)["name"])
	if plan.why != "":
		return
	for one in plan.cells:
		_world.heights.decks[one] = type
		var before := _state(one)
		_world.set_tile(one, type)
		_note(one, before)


func _take_bridge(deck: Vector2i) -> void:
	for one: Vector2i in _world.bridges.whole(deck):
		var before := _state(one)
		_world.set_tile(one, _world.original_tile(one))
		_note(one, before)


func paint(cell: Vector2i) -> void:
	if _world.creative.brush == "":
		return
	var type := TileDefs.id_of(_world.creative.brush)
	var place: Array = [WorldData.NOTHING, WorldData.NOTHING, WorldData.NOTHING]
	place[WorldData.slot_of(type)] = type
	put(cell, place)


## Takes the top layer away, or the chosen one. At the bottom the wild ground comes back.
func erase(cell: Vector2i) -> void:
	var deck: Vector2i = _world.bridges.over(cell)
	if deck != Bridges.NONE:
		_take_bridge(deck)
		return
	cell = _world.heights.climb_at(cell)
	if not _world.in_bounds(cell) or _world.landmarks.blocks(cell):
		return
	var before := _state(cell)
	var place: Array = before[0].duplicate()
	if layer == 1 or (layer == 0 and place[WorldData.COVER] == WorldData.NOTHING and place[WorldData.OBJECT] == WorldData.NOTHING):
		place[WorldData.GROUND] = _world.original_tile(cell)
		GameState.laid.erase(cell)
	elif layer == 0:
		place[WorldData.OBJECT if place[WorldData.OBJECT] != WorldData.NOTHING else WorldData.COVER] = WorldData.NOTHING
	else:
		place[WorldData.COVER if layer == 2 else WorldData.OBJECT] = WorldData.NOTHING
	if place == before[0] or not _allowed(cell, WorldData.top(place), true):
		return
	if place[WorldData.OBJECT] == WorldData.NOTHING:
		GameState.storage.erase(cell)
	_world.set_place(cell, place)
	_note(cell, before)


## Back to how the world was made.
func reset(cells: Array[Vector2i]) -> void:
	_world.change_together(_reset_all.bind(cells))
	finish()


func _reset_all(cells: Array[Vector2i]) -> void:
	for seen in cells:
		var cell: Vector2i = _world.heights.real(seen)
		var wild: int = _world.original_tile(cell)
		if not _world.in_bounds(cell) or not _allowed(cell, wild, true):
			continue
		var before := _state(cell)
		if before[0] == [wild, WorldData.NOTHING, WorldData.NOTHING]:
			continue
		GameState.storage.erase(cell)
		GameState.laid.erase(cell)
		_world.set_place(cell, [wild, WorldData.NOTHING, WorldData.NOTHING])
		_note(cell, before)


func _note(cell: Vector2i, before: Array) -> void:
	_stroke[cell] = [_stroke[cell][0] if _stroke.has(cell) else before, _state(cell)]


## Closes a step: from here undo takes all of it back at once.
func finish() -> void:
	_touched.clear()
	if _stroke.is_empty():
		return
	_undo.append(_stroke)
	if _undo.size() > STEPS:
		_undo.pop_front()
	_redo.clear()
	_stroke = {}
	changed.emit()


func undo() -> bool:
	finish()
	return _step(_undo, _redo, 0)


func redo() -> bool:
	return _step(_redo, _undo, 1)


func _step(from: Array[Dictionary], to: Array[Dictionary], which: int) -> bool:
	if from.is_empty():
		_world.hud.toast("Nothing to %s" % ("undo" if which == 0 else "redo"))
		return false
	var step: Dictionary = from.pop_back()
	_world.change_together(func() -> void:
		for cell: Vector2i in step:
			_put_state(cell, step[cell][which]))
	to.append(step)
	changed.emit()
	return true


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


# --- Shapes -------------------------------------------------------------------

static func square(middle: Vector2i, across: int) -> Array[Vector2i]:
	return filled(Rect2i(middle - Vector2i.ONE * (across / 2), Vector2i.ONE * across))


static func filled(area: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			cells.append(Vector2i(x, y))
	return cells


static func outline(area: Rect2i) -> Array[Vector2i]:
	return filled(area).filter(func(c: Vector2i) -> bool:
		return c.x == area.position.x or c.y == area.position.y or c.x == area.end.x - 1 or c.y == area.end.y - 1)


## Without gaps to walk through: every step goes sideways or up or down, never both.
static func line(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [from]
	var way := (to - from).sign()
	var far := (to - from).abs()
	var at := from
	var done := Vector2i.ZERO
	while at != to:
		if (1 + 2 * done.x) * far.y < (1 + 2 * done.y) * far.x:
			at.x += way.x
			done.x += 1
		else:
			at.y += way.y
			done.y += 1
		cells.append(at)
	return cells


## The box between two corners, at most as big as a blueprint.
static func between(a: Vector2i, b: Vector2i) -> Rect2i:
	b = a + (b - a).clampi(1 - Blueprint.LARGEST, Blueprint.LARGEST - 1)
	return Rect2i(a.min(b), (a - b).abs() + Vector2i.ONE)


## The cells that a drag from one cell to another builds on.
func shape(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	match tool:
		"line":
			var area := between(from, to)
			to = Vector2i(area.position.x if to.x < from.x else area.end.x - 1, area.position.y if to.y < from.y else area.end.y - 1)
			var cells := {}
			for cell in line(from, to):
				for near in square(cell, SIZES[size]):
					cells[near] = true
			var out: Array[Vector2i] = []
			out.assign(cells.keys())
			return out
		"box": return filled(between(from, to))
		"frame": return outline(between(from, to))
	return square(to, SIZES[size])


## Every joined cell that looks the same, or nothing if there is no end to it.
func same_around(cell: Vector2i) -> Array[Vector2i]:
	var wanted: int = _world.get_tile(cell)
	var seen := {cell: true}
	var found: Array[Vector2i] = [cell]
	var next := 0
	while next < found.size():
		for step: Vector2i in _world.DIRS4:
			var at := found[next] + step
			if not seen.has(at) and _world.in_bounds(at) and _world.get_tile(at) == wanted:
				seen[at] = true
				found.append(at)
		next += 1
		if found.size() > FILL_MOST:
			return []
	return found


## Every cell that looks like this one: in the selection, or else around you.
func same_everywhere(cell: Vector2i) -> Array[Vector2i]:
	var wanted: int = _world.get_tile(cell)
	var area := selection if selection.has_area() else Rect2i(cell - Vector2i.ONE * REPLACE_REACH, Vector2i.ONE * (REPLACE_REACH * 2 + 1))
	return filled(area).filter(func(c: Vector2i) -> bool: return _world.get_tile(c) == wanted)


# --- Copying ------------------------------------------------------------------

func copy() -> bool:
	if not selection.has_area():
		_world.hud.toast("Select something first")
		return false
	clipboard = Blueprint.copy(_world, selection)
	selection = NONE
	choose("paste")
	return true


func hold_blueprint(plan: Blueprint) -> void:
	clipboard = plan
	choose("paste")


func turn() -> void:
	if clipboard != null:
		clipboard.turn()
		changed.emit()


func mirror() -> void:
	if clipboard != null:
		clipboard.mirror()
		changed.emit()


## The part of a copied place that the chosen layer lets through.
func _through_layer(place: Array) -> Array:
	if layer == 0:
		return place
	var out: Array = [WorldData.NOTHING, WorldData.NOTHING, WorldData.NOTHING]
	out[layer - 1] = place[layer - 1]
	return out


func _paste_corner(middle: Vector2i) -> Vector2i:
	return middle - clipboard.size / 2


func paste(middle: Vector2i) -> void:
	if clipboard == null:
		return
	_world.change_together(func() -> void:
		for at: Vector2i in clipboard.cells:
			put(_paste_corner(middle) + at, _through_layer(clipboard.cells[at])))
	finish()


func clear_selection() -> void:
	_world.change_together(_clear_all.bind(filled(selection)))
	finish()


func _clear_all(cells: Array[Vector2i]) -> void:
	for cell in cells:
		if layer == 0:
			for i in 2:  # what stands there and what it stands on, not the ground
				var place: Array = _state(cell)[0]
				if place[WorldData.OBJECT] != WorldData.NOTHING or place[WorldData.COVER] != WorldData.NOTHING:
					erase(cell)
		else:
			erase(cell)


# --- The mouse and keys -------------------------------------------------------

func press(button: int, cell: Vector2i) -> void:
	_let_go()
	if button == MOUSE_BUTTON_MIDDLE or (tool == "pick" and button == MOUSE_BUTTON_LEFT):
		pick(cell)
		return
	if tool == "paste":
		if button == MOUSE_BUTTON_LEFT:
			paste(cell)
		else:
			choose("brush" if _world.creative.brush != "" else "select")
		return
	if tool in ["fill", "replace"] and button == MOUSE_BUTTON_LEFT:
		_flood(cell)
		return
	_button = button
	_from = cell
	_last = cell
	drag(cell)


## The mouse is over `cell` with a button held.
func drag(cell: Vector2i) -> void:
	_pointer = cell
	if _button == 0 or not (tool == "brush" or (_button == MOUSE_BUTTON_RIGHT and tool != "select" and not _is_shape())):
		return
	for middle in line(_last, cell):  # a quick stroke leaves no gaps
		for at in square(middle, SIZES[size]):
			_apply(at)
	_last = cell


func release(cell: Vector2i) -> void:
	if _button == 0:
		return
	if tool == "select":
		selection = between(_from, cell) if _button == MOUSE_BUTTON_LEFT else NONE
		changed.emit()
	elif _is_shape():
		_world.change_together(func() -> void:
			for at in shape(_from, cell):
				_apply(at))
	_button = 0
	finish()


func _is_shape() -> bool:
	return tool in ["line", "box", "frame"]


func _apply(cell: Vector2i) -> void:
	if _touched.has(cell):
		return  # one stroke takes one layer
	_touched[cell] = true
	if _button == MOUSE_BUTTON_RIGHT:
		erase(cell)
	else:
		paint(cell)


func _flood(cell: Vector2i) -> void:
	var cells := same_around(cell) if tool == "fill" else same_everywhere(cell)
	if cells.is_empty():
		_world.hud.toast("Too big to fill. Close it off, or use Box", 2.0)
		return
	_world.change_together(func() -> void:
		for at in cells:
			paint(at))
	finish()


## Takes the tile under the mouse in the hand.
func pick(cell: Vector2i) -> void:
	hold(String(TileDefs.get_def(_world.get_tile(cell))["name"]))


func _let_go() -> void:
	_button = 0
	finish()


func _can_work() -> bool:
	return active and not _world.is_over() and not _world.player.locked and not _world.minimap.full_open


func _unhandled_input(event: InputEvent) -> void:
	if not _can_work():
		return
	var click := event as InputEventMouseButton
	if click != null:
		var cell: Vector2i = _world.world_to_cell(_world.get_global_mouse_position())
		if click.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if click.pressed:
				press(click.button_index, cell)
			elif click.button_index == _button:
				release(cell)
		elif click.pressed and click.button_index == MOUSE_BUTTON_WHEEL_UP:
			next_size(1)
		elif click.pressed and click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			next_size(-1)
		else:
			return
	else:
		var key := event as InputEventKey
		if key == null or not key.pressed or not _shortcut(key):
			return
	get_viewport().set_input_as_handled()


func _shortcut(key: InputEventKey) -> bool:
	if key.ctrl_pressed:
		match key.keycode:
			KEY_Z: undo()
			KEY_Y: redo()
			KEY_C: copy()
			KEY_V: choose("paste")
			_: return false
		return true
	if tool == "paste" and not key.echo:
		match key.keycode:
			KEY_R: turn()
			KEY_T: mirror()
			_: return false
		return true
	if key.keycode == KEY_DELETE and selection.has_area():
		clear_selection()
		return true
	return false


# --- What you see -------------------------------------------------------------

func _process(_delta: float) -> void:
	visible = _can_work()
	if not visible:
		if _button != 0:
			_let_go()
		return
	var cell: Vector2i = _world.world_to_cell(_world.get_global_mouse_position())
	if _button != 0 and not (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
		release(cell)  # let go over a button of the bar
	drag(cell)
	queue_redraw()


func _box_of(area: Rect2i) -> Rect2:
	var corner: Vector2 = _world.cell_to_world(area.position) - Vector2.ONE * 8.0
	return Rect2(corner, area.size * 16)


func _draw() -> void:
	if selection.has_area():
		draw_rect(_box_of(selection), Color(GOLD, 0.12))
		draw_rect(_box_of(selection), GOLD, false, 1.0)
	if tool == "paste" and clipboard != null:
		_draw_plan(_paste_corner(_pointer))
		return
	var colour := RED if _button == MOUSE_BUTTON_RIGHT else (GOLD if tool in ["pick", "select"] else GREEN)
	if tool == "select":
		draw_rect(_box_of(between(_from, _pointer) if _button != 0 else Rect2i(_pointer, Vector2i.ONE)), colour, false, 1.0)
	elif _is_shape() and _button != 0:
		for cell in shape(_from, _pointer):
			draw_rect(_box_of(Rect2i(cell, Vector2i.ONE)), Color(colour, 0.4))
	else:
		var across := 1 if tool in ["fill", "replace", "pick", "box", "frame"] else SIZES[size]
		draw_rect(_box_of(Rect2i(_pointer - Vector2i.ONE * (across / 2), Vector2i.ONE * across)), colour, false, 1.0)


func _draw_plan(corner: Vector2i) -> void:
	for y in clipboard.size.y:
		for x in clipboard.size.x:
			var place := _through_layer(clipboard.cells[Vector2i(x, y)])
			var box := _box_of(Rect2i(corner + Vector2i(x, y), Vector2i.ONE))
			for type: int in place:
				if type == WorldData.NOTHING:
					continue
				if not _pictures.has(type):
					_pictures[type] = CreativePictures.tile(type)
				var picture: Texture2D = _pictures[type]
				var across := picture.get_size()
				draw_texture_rect(picture, Rect2(box.position + Vector2(8.0 - across.x / 2.0, 16.0 - across.y), across), false, Color(1, 1, 1, 0.65))
	draw_rect(_box_of(Rect2i(corner, clipboard.size)), GREEN, false, 1.0)
