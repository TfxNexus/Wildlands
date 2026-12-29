extends SceneTree
## Roofs (2.6, D-104): covering a room, three shapes, seeing through them, taking them off,
## taking back with Ctrl+Z and saving.
## Run: godot --headless --path . -s tests/roof_test.gd

const PLAN: Array[String] = ["#####", "#...#", "#...#", "##D##"]
const PLACE := Vector2i(1, -1)   # where the house begins, from the player

var _failed := 0
var w: Node2D
var state: Node
var here: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _run() -> void:
	SaveSystem.base = "user://test_roof_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://roof_test_settings.cfg"
	Totals.path = "user://roof_test_totals.json"
	Drops.instant = true
	state = root.get_node("GameState")
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.animals.set_process(false)
	w.spawner.set_process(false)
	w.controls.set_process(false)
	w.controls.mouse_aim = false
	here = w.world_to_cell(w.player.position)
	_house()
	_items()
	_covering()
	_seeing()
	_shapes()
	_swapping()
	_undoing()
	_taking_off()
	_pictures()
	_creative()
	_saving()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _house() -> void:
	w.roofs.clear(_area())
	for cell in _area():
		w.set_place(cell, [w.T.GRASS, WorldData.NOTHING, WorldData.NOTHING])
	for y in PLAN.size():
		for x in PLAN[y].length():
			w.set_tile(_at(x, y), {"#": w.T.WALL, ".": w.T.FLOOR, "D": w.T.DOOR}[PLAN[y][x]])


func _area() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in range(-7, 14):
		for y in range(-7, 10):
			cells.append(here + Vector2i(x, y))
	return cells


func _at(x: int, y: int) -> Vector2i:
	return here + PLACE + Vector2i(x, y)


func _have(id: String) -> int:
	return w.inventory.count(id)


func _stand(cell: Vector2i) -> void:
	w.player.position = w.cell_to_world(cell)
	w.roofs.update(1.0)


func _empty_bag() -> void:
	for id: String in w.inventory.all().keys():
		w.inventory.remove(id, _have(id))


func _items() -> void:
	print("Items")
	var whole := true
	for row in w.roofs.ROWS.size():
		var id: String = w.roofs.of_row(row)
		whole = whole and ItemDefs.has_item(id) and w.roofs._row(id) == row and Icons.region(id) != Icons.region("no such thing")
	_check(whole and w.roofs.ROWS.size() == 15, "a roof in all 15 materials, each with an icon")
	_empty_bag()
	var recipes: Array = Crafting.recipes()
	var made: Array = recipes.filter(func(r: Dictionary) -> bool: return r.get("made_of", "") == "roof")
	_check(made.size() == 3, "made of wood, stone and brick")
	w.inventory.add("wood", 2)
	_check(Crafting.craft(made[0], w.inventory) and _have("roof") == 4, "two wood give four pieces")


func _covering() -> void:
	print("Covering a room")
	_empty_bag()
	w.inventory.add("roof", 5)
	_check(not w.roofs.put_on("roof", here + Vector2i(-3, 0)) and _have("roof") == 5, "not on open ground")
	_check(not w.roofs.put_on("roof", _at(1, 1)) and state.roofs.is_empty(), "six tiles need six pieces")
	w.inventory.add("roof", 3)
	_check(w.roofs.put_on("roof", _at(0, 1)) and _have("roof") == 2, "pointing at its wall is enough")
	_check(state.roofs.size() == 20 and w.roofs.covers(_at(0, 0)) and w.roofs.covers(_at(4, 3)), "it covers the walls too")
	w.set_tile(_at(2, 1), w.T.WALL)
	_check(w.roofs.covers(_at(2, 1)), "you can still build under it")
	w.set_tile(_at(2, 1), w.T.FLOOR)


func _seeing() -> void:
	print("Seeing it")
	_stand(here + Vector2i(2, 5))
	var group: Object = w.roofs.groups[0]
	_check(w.roofs.groups.size() == 1 and group.parts.size() > 0 and group.solid == 1.0, "from outside you see it")
	_check(group.parts[0].position.y > w._chunks.objects[_at(0, 3)].position.y, "it lies over the front wall")
	_check(group.parts[0].position.y < w.player.position.y, "and you stand in front of it")
	_stand(_at(2, 2))
	_check(group.solid == 0.0 and not group.parts[0].visible and group.lines[0].modulate.a > 0.0, "inside only the outline stays")
	_check(w.survival.is_indoors(), "and you are indoors")
	_stand(_at(2, 3))
	_check(group.solid == 0.0, "also in the doorway")
	_stand(_at(2, -1))
	_check(group.solid > 0.0 and group.solid < 1.0, "behind the house it turns see-through")
	w.level = -1
	w.roofs.update(1.0)
	_check(group.parts.is_empty(), "underground there is nothing to see")
	w.level = 0
	_stand(here)


func _shapes() -> void:
	print("Shapes")
	var seen := {}
	for i in 3:
		var pieces: Array = w.roofs.pictures("roof", i, w.roofs.groups[0].cells)
		seen[pieces[0][0].get_image().get_data().hex_encode().md5_text()] = true
	_check(seen.size() == 3, "three that look different")
	var had := _have("roof")
	w.roofs.put_on("roof", _at(1, 1))
	_check(state.roofs[_at(1, 1)][1] == 1 and state.roofs[_at(0, 0)][1] == 1, "again: the next shape, all of it")
	w.roofs.put_on("roof", _at(1, 1))
	w.roofs.put_on("roof", _at(1, 1))
	_check(state.roofs[_at(1, 1)][1] == 0 and _have("roof") == had, "round again, and it costs nothing")


func _swapping() -> void:
	print("Another material")
	_empty_bag()
	w.inventory.add("slate_roof", 6)
	_check(w.roofs.put_on("slate_roof", _at(1, 1)) and _have("slate_roof") == 0 and _have("roof") == 6, "the old pieces come back")
	w.roofs.update(0.1)
	_check(w.roofs.groups.size() == 1 and w.roofs.groups[0].id == "slate_roof" and w.roofs.groups[0].cells.size() == 20, "all of it is slate now")


func _undoing() -> void:
	print("Ctrl+Z")
	_check(w.building.drag.undo() and _have("slate_roof") == 6 and _have("roof") == 0 and state.roofs[_at(1, 1)][0] == "roof", "the swap is taken back")
	for i in 3:
		w.building.drag.undo()   # the three shapes
	_check(w.building.drag.undo() and state.roofs.is_empty() and _have("roof") == 6, "and the roof itself")


func _taking_off() -> void:
	print("Taking it off")
	_empty_bag()
	w.inventory.add("roof", 6)
	w.roofs.put_on("roof", _at(1, 1))
	_stand(here + Vector2i(2, 3))
	var on: Vector2 = w.cell_to_world(_at(1, 2))
	w.controls.aim.pointer = on
	_check(w.roofs.aimed() == w.roofs.groups[0], "you can point at it")
	w.controls.aim.pointer = w.cell_to_world(_at(2, 3)) + Vector2(0, 4)
	_check(w.roofs.aimed() == null, "the door below it is still the door")
	for i in w.roofs.hits_needed("roof") - 1:
		w.roofs.strike(w.roofs.groups[0])
	_check(not state.roofs.is_empty(), "one hit is not enough")
	w.roofs.strike(w.roofs.groups[0])
	_check(state.roofs.is_empty() and _have("roof") == 6, "it comes off and you get every piece back")
	w.roofs.put_on("roof", _at(1, 1))
	w.set_tile(_at(2, 0), w.T.GRASS)
	w.roofs.update(0.1)
	_check(not state.roofs.is_empty(), "one missing wall: it stays")
	for x in 5:
		w.set_tile(_at(x, 0), w.T.GRASS)
		w.set_tile(_at(x, 3), w.T.GRASS)
	w.roofs.update(0.1)
	_check(state.roofs.is_empty() and _have("roof") == 6, "without its walls it comes down")


func _pictures() -> void:
	print("Any shape of house")
	var cells := {}
	for x in 9:
		for y in 7:
			if y < 4 or x < 4:
				cells[here + Vector2i(x, y)] = true
	for shape in 3:
		var pieces: Array = w.roofs.pictures("marble_roof", shape, cells)
		_check(pieces.size() == 2, "an L of shape %d is drawn in two parts, one for each front (%d)" % [shape, pieces.size()])
	_house()
	w.set_tile(_at(4, 1), w.T.WALL)
	for y in PLAN.size():   # a second house against the first
		for x in PLAN[y].length():
			w.set_tile(_at(x + 4, y), {"#": w.T.WALL, ".": w.T.FLOOR, "D": w.T.DOOR}[PLAN[y][x]])
	w.inventory.add("roof", 12)
	w.inventory.add("slate_roof", 6)
	w.roofs.put_on("roof", _at(1, 1))
	w.roofs.put_on("roof", _at(5, 1))
	w.roofs.update(0.1)
	_check(w.roofs.groups.size() == 1 and w.roofs.groups[0].cells.size() == 36, "two rooms of one material share a roof")
	w.roofs.put_on("slate_roof", _at(5, 1))
	w.roofs.update(0.1)
	_check(w.roofs.groups.size() == 2, "in another material they are two")


func _creative() -> void:
	print("Creative")
	_stand(here + Vector2i(2, 5))
	w.creative.hide_roofs(true)
	w.roofs.update(1.0)
	_check(w.roofs.groups[0].solid == 0.0, "H hides them")
	w.creative.hide_roofs(false)
	w.roofs.update(1.0)
	_check(w.roofs.groups[0].solid == 1.0, "and shows them again")
	var before: int = state.roofs.size()
	w.creative.rooms.visit(5)
	w.roofs.update(0.1)
	_check(state.roofs.size() == before + 15 * 20, "the houses in the test room have them")
	w.creative.rooms.leave()
	_check(state.roofs.size() == before, "and they go with the room")


func _saving() -> void:
	print("Saving")
	var before: Dictionary = state.roofs.duplicate(true)
	_check(w._saver.save(), "saved")
	state.roofs = {}
	_check(state.load_game() == "" and state.roofs == before and not before.is_empty(), "every roof comes back")
	var data: Dictionary = SaveSystem.read()["data"]
	data.erase("roofs")
	SaveSystem.write(data)
	_check(state.load_game() == "" and state.roofs.is_empty(), "a save from before there were roofs still loads")
	data["roofs"] = [[1, 2, 0, "roof"]]
	_check(SaveSystem._check(data) != "", "a damaged one is noticed")
