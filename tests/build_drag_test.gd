extends SceneTree
## Dragging walls, fences and floors, swapping one piece for another, and taking back with
## Ctrl+Z (2.6, D-102).
## Run: godot --headless --path . -s tests/build_drag_test.gd

var _failed := 0
var w: Node2D
var drag: RefCounted
var kind: GDScript   # BuildDrag, which needs GameState: only there once the game runs
var here: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _run() -> void:
	SaveSystem.base = "user://test_drag_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://drag_test_settings.cfg"
	Totals.path = "user://drag_test_totals.json"
	Drops.instant = true
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.animals.set_process(false)
	w.spawner.set_process(false)
	w.creative.clear_enemies()
	here = w.world_to_cell(w.player.position)
	drag = w.building.drag
	kind = load("res://build_drag.gd")
	_shapes()
	_dragging()
	_swapping()
	_taking_back()
	_preview()
	await _mouse()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


## Empty grass, an empty bag and nothing to take back.
func _clear() -> void:
	for x in range(-9, 10):
		for y in range(-9, 10):
			w.set_place(here + Vector2i(x, y), [w.T.GRASS, WorldData.NOTHING, WorldData.NOTHING])
	for id: String in ItemDefs.order():
		w.inventory.remove(id, w.inventory.count(id))
	drag.cancel()
	drag._steps.clear()


func _at(x: int, y: int) -> String:
	return w.building.piece_at(here + Vector2i(x, y))


func _pull(id: String, a: Vector2i, b: Vector2i) -> int:
	if not drag.start(id, here + a):
		return -1
	drag.move(here + b)
	return drag.finish()


func _have(id: String) -> int:
	return w.inventory.count(id)


func _shapes() -> void:
	print("Shapes")
	var o := Vector2i.ZERO
	_check(kind.shape("wall", o, Vector2i(5, 1)).size() == 6, "a wall is a straight line, even when the hand slips")
	_check(kind.shape("wall", o, Vector2i(5, 1)).all(func(c: Vector2i) -> bool: return c.y == 0), "in the row where it began")
	_check(kind.shape("fence", o, Vector2i(-1, -4)).size() == 5 and kind.shape("fence", o, Vector2i(-1, -4))[0] == o, "up and to the left too, nearest first")
	_check(kind.shape("wall", o, Vector2i(5, 4)).size() == 18, "dragged across it is the outline of a room")
	_check(kind.shape("floor", o, Vector2i(5, 4)).size() == 30, "a floor fills the box")
	_check(kind.can_drag("marble_wall") and kind.can_drag("birch_fence") and kind.can_drag("slate_floor"), "walls, fences and floors can be dragged")
	_check(not ["door", "gate", "bed", "campfire", "ladder", "bridge", "raft", "sword", ""].any(func(id: String) -> bool: return kind.can_drag(id)), "doors, beds and other things can't")


func _dragging() -> void:
	print("Dragging")
	_clear()
	w.inventory.add("wall", 30)
	_check(_pull("wall", Vector2i(1, -2), Vector2i(6, 2)) == 18 and _have("wall") == 12, "a room of 18 walls, 12 left")
	_check(_at(1, -2) == "wall" and _at(6, 2) == "wall" and _at(3, 0) == "", "with space inside")
	w.inventory.add("floor", 40)
	_check(_pull("floor", Vector2i(2, -1), Vector2i(5, 1)) == 12 and _have("floor") == 28, "twelve floors in it")
	_check(_pull("wall", Vector2i(-2, 0), Vector2i(2, 0)) == 3, "walls skip the one where you stand and the one that is there")
	_check(_at(0, 0) == "", "nothing on top of you")
	_clear()
	w.inventory.add("fence", 4)
	_check(_pull("fence", Vector2i(1, 1), Vector2i(8, 1)) == 4 and _at(4, 1) == "fence" and _at(5, 1) == "" and _have("fence") == 0, "you can't place more than you carry")
	_check(_pull("fence", Vector2i(1, 3), Vector2i(3, 3)) == 0, "nothing without any")
	_clear()
	w.inventory.add("wall", 40)
	drag.start("wall", here + Vector2i(1, 1))
	drag.move(here + Vector2i(100, 1))
	_check(drag.plan().size() == kind.MOST, "never longer than %d" % kind.MOST)
	drag.cancel()
	_check(drag.finish() == 0 and _have("wall") == 40 and _at(1, 1) == "", "cancelled: nothing happens")
	w.set_place(here + Vector2i(3, 1), [w.T.WATER, WorldData.NOTHING, WorldData.NOTHING])
	_check(_pull("wall", Vector2i(1, 1), Vector2i(5, 1)) == 4 and w.get_tile(here + Vector2i(3, 1)) == w.T.WATER, "water is skipped")


func _swapping() -> void:
	print("Swapping")
	_clear()
	w.inventory.add("wall", 5)
	_pull("wall", Vector2i(1, 1), Vector2i(5, 1))
	w.inventory.add("window", 1)
	w.inventory.add("door", 1)
	w.inventory.add("granite_wall", 5)
	_check(w.building.can_place("window", here + Vector2i(2, 1)), "a window fits where a wall stands")
	drag.note([w.building.put("window", here + Vector2i(2, 1))])
	drag.note([w.building.put("door", here + Vector2i(3, 1))])
	_check(_at(2, 1) == "window" and _at(3, 1) == "door" and _have("wood") == 2, "window and door in, the wood of two walls back")
	_check(_pull("granite_wall", Vector2i(1, 1), Vector2i(5, 1)) == 3 and _have("wood") == 5 and _have("granite_wall") == 2, "stone for wood along the whole wall")
	_check(_at(2, 1) == "window" and _at(3, 1) == "door", "the window and the door stay")
	_check(not w.building.can_place("granite_wall", here + Vector2i(1, 1)), "the same again does nothing")
	w.inventory.add("fence", 2)
	_check(not w.building.can_place("fence", here + Vector2i(1, 1)) and not w.building.can_place("storage", here + Vector2i(1, 1)), "a fence or a chest does not replace a wall")
	drag.note([w.building.put("fence", here + Vector2i(1, 3))])
	w.inventory.add("gate", 1)
	_check(w.building.can_place("gate", here + Vector2i(1, 3)) and not w.building.can_place("wall", here + Vector2i(1, 3)), "a gate replaces a fence, a wall does not")
	w.player.position = w.cell_to_world(here + Vector2i(3, 1))
	_check(not w.building.can_place("granite_wall", here + Vector2i(3, 1)), "not while you stand in the door")
	w.player.position = w.cell_to_world(here)


func _taking_back() -> void:
	print("Taking back")
	_clear()
	_check(not drag.undo(), "nothing yet")
	w.inventory.add("wall", 5)
	w.inventory.add("granite_wall", 5)
	_pull("wall", Vector2i(1, 1), Vector2i(5, 1))
	_pull("granite_wall", Vector2i(1, 1), Vector2i(5, 1))
	_check(drag.undo() and _at(1, 1) == "wall" and _at(5, 1) == "wall" and _have("granite_wall") == 5 and _have("wood") == 0, "the old walls stand again")
	_check(drag.undo() and _at(1, 1) == "" and w.get_tile(here + Vector2i(1, 1)) == w.T.GRASS and _have("wall") == 5, "then they are gone too, and back in the bag")
	_check(not drag.undo(), "and that was all")
	w.inventory.add("floor", 4)
	w.inventory.add("birch_floor", 4)
	_pull("floor", Vector2i(1, 1), Vector2i(2, 2))
	_pull("birch_floor", Vector2i(1, 1), Vector2i(2, 2))
	_check(_have("wood") == 4 and drag.undo() and _have("birch_floor") == 4 and _have("wood") == 0
		and w.cover_at(here + Vector2i(1, 1)) == TileDefs.id_of("FLOOR"), "floors as well")
	_pull("wall", Vector2i(1, 4), Vector2i(3, 4))
	for i in 9:
		if _at(2, 4) == "wall":
			w.building.strike(here + Vector2i(2, 4))
	_check(drag.undo() and _have("wall") == 4 and _have("wood") == 1 and _at(1, 4) == "" and _at(3, 4) == "", "a piece you broke yourself does not come back twice")
	drag._steps.clear()
	w.inventory.add("storage", 1)
	drag.note([w.building.put("storage", here + Vector2i(1, 5))])
	root.get_node("GameState").storage[here + Vector2i(1, 5)] = {"wood": 3}
	_check(not drag.undo() and _at(1, 5) == "storage", "a chest with things in it stays")
	root.get_node("GameState").storage.erase(here + Vector2i(1, 5))
	# a door in place of a wall, and you in the doorway
	_clear()
	w.inventory.add("wall", 1)
	w.inventory.add("door", 1)
	drag.note([w.building.put("wall", here + Vector2i(1, 0))])
	drag.note([w.building.put("door", here + Vector2i(1, 0))])
	w.player.position = w.cell_to_world(here + Vector2i(1, 0))
	drag.undo()
	_check(_at(1, 0) == "door", "no wall comes back where you stand")
	w.player.position = w.cell_to_world(here)


func _preview() -> void:
	print("Preview")
	_clear()
	var missing := []
	for id: String in w.building.PIECES:
		var look: Dictionary = w._chunks.preview(here + Vector2i(2, 2), TileDefs.id_of(w.building.PIECES[id]))
		if look.is_empty():
			if not w.building.is_climb(id):
				missing.append(id)
		elif look["texture"] == null or not Rect2(Vector2.ZERO, look["texture"].get_size()).encloses(look["region"]):
			missing.append(id)
	_check(missing.is_empty(), "every piece has one %s" % [missing])
	# it looks just like the piece that is placed
	w.inventory.add("wall", 9)
	drag.start("wall", here + Vector2i(1, 1))
	drag.move(here + Vector2i(4, 4))
	var cells := {}
	for cell: Vector2i in drag.plan():
		if drag.plan()[cell] == kind.OK:
			cells[cell] = w._chunks.preview(cell, TileDefs.id_of("WALL"), {})
	_check(drag.plan().values().count(kind.OK) == 9 and drag.plan().values().count(kind.SHORT) == 3, "it shows how far your walls reach")
	for cell: Vector2i in cells:
		cells[cell] = w._chunks.preview(cell, TileDefs.id_of("WALL"), cells)
	drag.finish()
	var same := true
	for cell: Vector2i in cells:
		var s: Sprite2D = w._chunks.objects[cell]
		same = same and s.region_rect == cells[cell]["region"] and (s.position + s.offset - (s.region_rect.size / 2.0 if s.centered else Vector2.ZERO)).distance_to(cells[cell]["area"].position) < 0.6
	_check(same, "the walls stand where it showed them, joined the same way")


func _mouse() -> void:
	print("Mouse and keys")
	_clear()
	w.inventory.add("wall", 5)
	for i in w.inventory.SIZE:
		if w.inventory.slots[i] != null and w.inventory.slots[i][0] == "wall":
			w.inventory.selected = i
	w.controls.mouse_aim = false
	w.player.facing = Vector2i.RIGHT
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	w.controls._unhandled_input(click)
	_check(drag.is_active() or _have("wall") == 4, "the right button begins a drag")
	drag.cancel()
	drag.start("wall", here + Vector2i(2, 2))
	var left := InputEventMouseButton.new()
	left.button_index = MOUSE_BUTTON_LEFT
	left.pressed = true
	w.controls._unhandled_input(left)
	_check(not drag.is_active() and _have("wall") == 5, "the left button cancels it")
	_pull("wall", Vector2i(2, 2), Vector2i(4, 2))
	var help: int = GameSettings.aim_help
	var key := InputEventKey.new()
	key.keycode = KEY_Z
	key.physical_keycode = KEY_Z
	key.ctrl_pressed = true
	key.pressed = true
	w.controls._unhandled_input(key)
	_check(_have("wall") == 5 and _at(3, 2) == "", "Ctrl+Z takes it back")
	_check(GameSettings.aim_help == help, "and leaves the aim help alone")
	# press, move and let go. The pointer itself can't be moved from here, so this says where it is.
	_clear()
	w.inventory.add("wall", 5)
	w.controls.set_process(false)
	w.controls.mouse_aim = false
	w.player.facing = Vector2i.RIGHT
	var under := here + Vector2i(2, 1)   # beside the tile that aim help picked
	_check(w.controls.begin_drag(under) and drag.from == here + Vector2i.RIGHT, "pressed: it begins on the marked tile")
	w.controls.drag_on(under, true)
	_check(drag.plan().size() == 1 and _have("wall") == 5, "and waits for you")
	w.controls.drag_on(here + Vector2i(3, 0), true)
	w.controls.drag_on(here + Vector2i(4, 0), true)
	_check(drag.plan().size() == 4 and _have("wall") == 5, "moved: four walls to come")
	w.controls.drag_on(here + Vector2i(4, 0), false)
	_check(not drag.is_active() and _have("wall") == 1 and _at(1, 0) == "wall" and _at(4, 0) == "wall", "let go: they stand")
	w.player.facing = Vector2i.LEFT
	w.controls.begin_drag(under)
	w.controls.drag_on(under, false)
	_check(_have("wall") == 0 and _at(-1, 0) == "wall", "a plain click places one")
	_check(not w.controls.begin_drag(under), "and with an empty hand nothing begins")
	w.controls.set_process(true)
	await process_frame
