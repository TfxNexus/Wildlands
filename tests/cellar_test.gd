extends SceneTree
## Cellars (2.6, D-107): what is dug and what it costs, what stops it, walking down and up, what
## you see, taking it back, stairs of your own, and saving.
## Run: godot --headless --path . -s tests/cellar_test.gd

var _failed := 0
var w: Node2D
var state: Node
var storeys: Node2D
var hammer: RefCounted
var drag: RefCounted
var cellars: RefCounted
var here: Vector2i
var stairs: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _run() -> void:
	SaveSystem.base = "user://test_cellar_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://cellar_test_settings.cfg"
	Totals.path = "user://cellar_test_totals.json"
	Drops.instant = true
	state = root.get_node("GameState")
	_start()
	for i in 3:
		await process_frame
	here = w.world_to_cell(w.player.position)
	_build()
	_walking()
	_living()
	_saving()
	await process_frame
	_after_loading()
	_undo()
	_refusals()
	_ore()
	_both()
	_stairs_alone()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _start() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	w.animals.set_process(false)
	w.spawner.set_process(false)
	w.creative.clear_enemies()
	w.set_process(false)
	storeys = w.storeys
	hammer = w.building.hammer
	drag = w.building.drag
	cellars = storeys.cellars
	w.controls.mouse_aim = false


func _have(id: String) -> int:
	return w.inventory.count(id)


func _at(x: int, y: int, level: int = 0) -> Vector2i:
	return Levels.on(here + Vector2i(x, y), level)


func _piece(x: int, y: int, level: int = 0) -> String:
	return w.building.piece_at(_at(x, y, level))


func _stand(cell: Vector2i) -> void:
	w.level = Levels.of(cell)
	w.player.position = w.cell_to_world(cell)
	_look()


## What a second of the game does to the picture.
func _look() -> void:
	for i in 4:
		storeys.update(0.5)
		w.roofs.update(0.5)


func _walk(way: Vector2, px: int) -> int:
	var done := 0
	for i in px:
		var to: Vector2 = w.player.position + way
		if w.can_move_to(to):
			w.player.step_to(to)
			done += 1
	return done


func _clear(items: Dictionary) -> void:
	_stand(here)
	for x in range(-12, 13):
		for y in range(-12, 13):
			var cell := here + Vector2i(x, y)
			state.roofs.erase(cell)
			for level in range(1, 5):
				state.roofs.erase(Levels.on(cell, level))
				if storeys.has(Levels.on(cell, level)):
					w.set_tile(Levels.on(cell, level), w.original_tile(Levels.on(cell, level)))
			w.set_place(cell, [w.T.GRASS, WorldData.NOTHING, WorldData.NOTHING])
	w.roofs.changed()
	for cell: Vector2i in state.places.keys():
		if Levels.is_cave(cell):
			w.set_tile(cell, w.original_tile(cell))
	_rock()
	for id: String in w.inventory.all().keys():
		w.inventory.remove(id, _have(id))
	w.inventory.add("hammer", 1)
	w.inventory.select(0)
	for id: String in items:
		w.inventory.add(id, items[id])
	drag.cancel()
	drag._steps.clear()
	hammer._chosen = false
	w.player.facing = Vector2i.UP
	_look()


## A wooden house around the player's back: inside from (-2, -4) to (2, -2), its door at (0, -1).
func _house() -> void:
	hammer.pick_shape("house")
	hammer.pick_kind("")
	drag.start("house", here + Vector2i(0, -1))
	drag.finish()


## Plain rock everywhere below, so that the test knows what it finds.
func _rock() -> void:
	for x in range(-9, 10):
		for y in range(-9, 6):
			w.map.ensure(_at(x, y, -1))
			w.set_tile(_at(x, y, -1), w.T.CAVE_WALL)


func _build() -> void:
	print("Digging it")
	_clear({"wood": 99, "stone": 99})
	hammer.pick_shape("cellar")
	w.controls.secondary()
	_check(cellars.plan(_at(0, -3), "granite").why.begins_with("Stand in a house"), "not without a house")
	_house()
	_stand(_at(0, -3))
	hammer.pick_shape("cellar")
	hammer.pick_kind("granite")
	var what: RefCounted = cellars.plan(w.controls.target_cell(), "granite")
	_check(what.why == "" and what.cells.size() == 35, "it is as big as the house (%s)" % what.why)
	_check(what.price == {"stone": 35 + 20 + 4}, "floor, walls and stairs cost what they always do (%s)" % what.price)
	var roofs: Dictionary = state.roofs.duplicate(true)
	w.controls.secondary()
	stairs = what.stairs
	_check(_have("stone") == 99 - 59, "and that is what is taken")
	_check(_piece(0, -1, -1) == "granite_wall" and _piece(0, -3, -1) == "granite_floor", "walls all round, also under the door")
	_check(w.building.piece_at(stairs) == "granite_staircase" and storeys.is_well(Levels.flat(stairs)), "stairs, and an opening in the floor above them")
	_check(state.roofs == roofs and _piece(0, -1) == "door" and w.building.is_enclosed(_at(0, -3)), "the house is as it was")
	_check(w.building.is_enclosed(_at(0, -3, -1)) and not w.can_spawn_at(_at(0, -3, -1)), "it is a closed room, so nothing appears in it")
	_check(cellars.plan(_at(0, -3), "granite").why == "There is a cellar already", "one is enough")
	_check(w.heights.decks.is_empty(), "no upper floor")


func _walking() -> void:
	print("Walking down and up")
	var top := Levels.flat(stairs)
	_stand(top + Vector2i.DOWN)
	_walk(Vector2.UP, 20)
	_check(w.level == 0 and w.world_to_cell(w.player.position) == top + Vector2i.DOWN, "the railing stops you in front")
	_stand(top + Vector2i.UP)
	_walk(Vector2.DOWN, 34)
	_check(w.level == -1 and w.world_to_cell(w.player.position) == stairs + Vector2i.DOWN, "from behind they take you down")
	w.caves.update()
	_check(w.caves.under and w.caves._shafts.has(stairs), "it is dark, with light from the house on the stairs")
	_check(not w.sees(_at(0, -3)) and w.sees(_at(0, -3, -1)), "you see the cellar and not the house")
	_check(w._chunks.objects.has(_at(-3, -5, -1)) and not w._chunks.objects.has(_at(-3, -5)), "and that is what is drawn")
	_walk(Vector2.DOWN, 40)
	_check(w.world_to_cell(w.player.position).y == _at(0, -2, -1).y, "the walls stop you")
	_stand(stairs + Vector2i.DOWN)
	_walk(Vector2.UP, 34)
	_check(w.level == 0 and w.world_to_cell(w.player.position) == top + Vector2i.UP, "and up again")
	w.caves.update()
	_check(not w.caves.under and w._chunks.objects.has(_at(-3, -5)), "you are back in the house")
	w.spawner.restore(w.cell_to_world(top + Vector2i.UP), 5)
	var slime: Node2D = w.spawner.enemies()[0]
	_check(not w.bodies.creature_can_go(slime, w.cell_to_world(top)), "slimes can't follow")
	slime.free()


func _living() -> void:
	print("Living in it")
	_stand(_at(0, -3, -1))
	_check(w.building.can_place("storage", _at(-1, -4, -1)) and w.building.can_place("bed", _at(0, -4, -1)), "a chest and a bed fit")
	_check(not w.building.can_place("bed", stairs) and not w.building.can_place("bed", Levels.flat(stairs)), "but not on the stairs")
	w.building.strike(_at(0, -5, -1), true)
	w.building.strike(_at(0, -5, -1), true)
	_check(w.get_tile(_at(0, -5, -1)) == TileDefs.id_of("GRANITE_FLOOR"), "a wall can go, to dig on")
	w.building.put("door", _at(0, -5, -1))
	_check(w.building.is_enclosed(_at(0, -3, -1)), "or be a door to your mine")
	w.set_tile(_at(0, -4, -1), w.T.BED)
	state.bed = _at(0, -4, -1)


func _saving() -> void:
	print("Saving")
	_check(w._saver.save(), "saved down there")
	var places: Dictionary = state.places.duplicate(true)
	w.free()
	_check(state.load_game() == "" and state.places == places, "all of it comes back")
	state.pending_load = true
	_start()


func _after_loading() -> void:
	_check(w.level == -1 and w.world_to_cell(w.player.position) == _at(0, -3, -1), "you are still down there")
	var up: Vector2 = w.building.wake_position()
	_check(up != Vector2.ZERO and w.building.is_enclosed(w.cell_on(up, -1)), "a bed down there wakes you there")
	_stand(stairs + Vector2i.DOWN)
	_walk(Vector2.UP, 34)
	_check(w.level == 0, "the stairs still work")


func _undo() -> void:
	print("Taking it back")
	_clear({"wood": 99, "stone": 99})
	_house()
	_stand(_at(0, -3))
	var places: Dictionary = state.places.duplicate(true)
	cellars.build(_at(0, -3), "granite")
	_stand(_at(0, -3, -1))
	_check(not storeys.undo(drag._steps[-1][0]), "not while you are in it")
	w.set_tile(_at(0, -4, -1), w.T.STORAGE)
	_stand(_at(0, -3))
	_check(not storeys.undo(drag._steps[-1][0]), "nor with a chest in it")
	w.set_tile(_at(0, -4, -1), TileDefs.id_of("GRANITE_FLOOR"))
	_check(drag.undo() and _have("stone") == 99 and state.places == places, "Ctrl+Z fills it in again")


func _refusals() -> void:
	print("What stops it")
	_clear({"wood": 99, "stone": 10})
	_house()
	_stand(_at(0, -3))
	_check(cellars.plan(_at(0, -3), "granite").why.begins_with("Needs 59"), "it says what you lack")
	_check(not cellars.build(_at(0, -3), "granite") and _have("stone") == 10 and w.get_tile(_at(0, -3, -1)) == w.T.CAVE_WALL, "and digs nothing")
	w.inventory.add("stone", 89)
	for what: Array in [["CAVE_EXIT", "Something is down"], ["CAVE_CHEST", "Something is down"], ["STORAGE", "Something is down"]]:
		w.set_tile(_at(1, -3, -1), TileDefs.id_of(what[0]))
		_check(cellars._make_plan(_at(0, -3), "granite").why.begins_with(what[1]), "not into %s" % String(what[0]).to_lower())
		w.set_tile(_at(1, -3, -1), w.T.CAVE_WALL)
	_stand(_at(0, -3, -1))
	_check(cellars._make_plan(_at(0, -3, -1), "granite").why != "", "nor from the caves")


func _ore() -> void:
	print("Ore in the rock")
	_clear({"wood": 99, "stone": 99})
	_house()
	_stand(_at(0, -3))
	w.set_tile(_at(1, -3, -1), w.T.IRON_ORE)
	_check(cellars._make_plan(_at(0, -3), "granite").why == "There is ore in the rock below. Bring a copper pickaxe", "it says which pickaxe you need")
	w.inventory.add("pickaxe", 1)
	_check(cellars._make_plan(_at(0, -3), "granite").why == "There is ore in the rock below. Bring a copper pickaxe", "a stone one is not enough")
	w.set_tile(_at(2, -2, -1), w.T.WATER)
	w.inventory.add("copper_pickaxe", 1)
	_check(cellars.build(_at(0, -3), "granite") and _have("ore") > 0, "then you get it")
	var got: int = _have("ore")
	_check(drag.undo() and w.get_tile(_at(1, -3, -1)) == w.T.CAVE_FLOOR and _have("ore") == got, "and only once")
	_check(w.get_tile(_at(2, -2, -1)) == w.T.WATER, "water below is no trouble, and comes back")


func _both() -> void:
	print("With an upper floor")
	_clear({"wood": 99, "stone": 99})
	w.inventory.add("stone", 99)
	_house()
	_stand(_at(0, -3))
	_check(storeys.build(_at(0, -3), "granite"), "one more floor")
	_check(cellars.build(_at(0, -3), "granite"), "and a cellar in the same small house (%s)" % cellars.plan(_at(0, -3), "granite").why)
	var down := Vector2i.MAX
	var up := Vector2i.MAX
	for cell in w.building.room(_at(0, -3)):
		if storeys.is_well(cell):
			down = cell
		elif storeys._is_steps(cell):
			up = cell
	_stand(up + Vector2i.DOWN)
	_walk(Vector2.UP, 34)
	_check(w.level == 2, "one takes you up")
	_check(cellars.plan(_at(0, -3, 2), "granite").why.begins_with("Go down"), "a cellar starts on the ground floor")
	_stand(down + Vector2i.UP)
	_walk(Vector2.DOWN, 34)
	_check(w.level == -1, "the other one down")
	_clear({"wood": 99, "stone": 99})
	_house()
	_stand(_at(0, -3))
	cellars.build(_at(0, -3), "granite")
	w.inventory.add("stone", 99)
	_check(storeys.build(_at(0, -3), "granite"), "also the other way round")


func _stairs_alone() -> void:
	print("Stairs of your own")
	_clear({"wood": 8})
	for y in range(-3, 1):
		w.set_tile(_at(0, y, -1), w.T.CAVE_FLOOR)
	_stand(_at(0, 0, -1))
	_check(w.building.why_not("staircase", _at(0, -1, -1)) == "", "out of a cave, into the open")
	drag.note([w.building.put("staircase", _at(0, -1, -1))])
	_check(_have("wood") == 4 and storeys.is_well(_at(0, -1)), "four logs, and there is an opening in the grass")
	_walk(Vector2.UP, 34)
	_check(w.level == 0, "up you go")
	_stand(_at(0, 1, -1))
	w.building.strike(_at(0, -1, -1), true)
	w.building.strike(_at(0, -1, -1), true)
	_check(_have("wood") == 8 and w.get_tile(_at(0, -1)) == w.T.GRASS, "taken down, the opening closes")
	w.set_tile(_at(0, -1), w.T.WALL)
	_check(w.building.why_not("staircase", _at(0, -1, -1)) != "", "not under a wall")
