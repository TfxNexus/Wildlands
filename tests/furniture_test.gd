extends SceneTree
## Furniture (2.6, D-109): every piece, joining up, turning, sitting, holding things, light,
## the page on the hammer's bar, taking back and saving.
## Run: godot --headless --path . -s tests/furniture_test.gd

const WOODS: Array[String] = ["", "birch_", "pine_", "palm_", "mangrove_", "charred_"]

var _failed := 0
var w: Node2D
var state: Node
var hammer: RefCounted
var furniture: RefCounted
var here: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _run() -> void:
	SaveSystem.base = "user://test_furniture_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://furniture_test_settings.cfg"
	Totals.path = "user://furniture_test_totals.json"
	Drops.instant = true
	state = root.get_node("GameState")
	await _start()
	here = w.world_to_cell(w.player.position)
	_pieces()
	_joining()
	_facing()
	_turning()
	_dragging()
	_bar()
	_sitting()
	_holding()
	_light()
	await _saving()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _start() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.animals.set_process(false)
	w.spawner.set_process(false)
	w.creative.clear_enemies()
	w.set_process(false)
	w.survival.set_process(false)
	w.controls.mouse_aim = false
	hammer = w.building.hammer
	furniture = w.furniture


func _clear() -> void:
	w.player.stand_up()
	w.change_together(func() -> void:
		for x in range(-8, 9):
			for y in range(-8, 9):
				state.storage.erase(_at(x, y))
				w.set_place(_at(x, y), [w.T.GRASS, WorldData.NOTHING, WorldData.NOTHING]))
	for id: String in w.inventory.all().keys():
		w.inventory.remove(id, w.inventory.count(id))
	w.inventory.add("hammer", 1)
	w.inventory.select(0)
	w.building.drag.cancel()
	w.building.drag._steps.clear()
	w.player.position = w.cell_to_world(here)
	w.player.facing = Vector2i.UP
	hammer._chosen = false


func _at(x: int, y: int) -> Vector2i:
	return here + Vector2i(x, y)


func _add(tile: String, x: int, y: int) -> void:
	w.set_tile(_at(x, y), TileDefs.id_of(tile))


## Which picture a piece shows, from the first of its kind.
func _picture(x: int, y: int) -> int:
	var s: Sprite2D = w._chunks.objects[_at(x, y)]
	return int(s.region_rect.position.x) / 24 - int(TileDefs.get_def(w.get_tile(_at(x, y)))["object"]["col"])


func _key(action: String) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = Keybinds.key_of(action) as Key
	event.pressed = true
	w.controls._unhandled_input(event)


func _pieces() -> void:
	print("Every piece")
	var many := 0
	var wrong := []
	var looks := {}
	_clear()
	for wood in WOODS:
		for shape: String in hammer.FURNITURE.keys().filter(func(s: String) -> bool: return s != "shelf"):   # hangings_test.gd
			var id: String = wood + shape
			var raw: String = hammer.RAW[wood.trim_suffix("_")]
			var cost: int = hammer.FURNITURE[shape] - (1 if wood == "" else 0)
			w.inventory.add(raw, cost)
			hammer.pick_shape(shape)
			w.controls.secondary()
			many += 1
			if w.building.piece_at(_at(0, -1)) != id or w.inventory.count(raw) != 0 or not ItemDefs.has_item(id) or Icons.region(id) == Icons.region("no such thing"):
				wrong.append(id)
				continue
			var s: Sprite2D = w._chunks.objects[_at(0, -1)]
			looks[s.texture.get_image().get_region(Rect2i(s.region_rect)).get_data().hex_encode().md5_text()] = true
			w.controls.primary()
			w.controls.primary()
			if w.building.piece_at(_at(0, -1)) != "" or w.inventory.count(raw) != cost:
				wrong.append("back: " + id)
			w.inventory.remove(raw, w.inventory.count(raw))
	_check(wrong.is_empty() and many == 60, "60 pieces, built from wood and taken back %s" % str(wrong))
	_check(looks.size() == 60, "each with a picture of its own (%d)" % looks.size())


func _joining() -> void:
	print("Joining up")
	_clear()
	for x in 3:
		for y in 2:
			_add("TABLE" if x < 2 else "BIRCH_TABLE", x, y - 4)
	_check(_picture(0, -4) == 6 and _picture(1, -4) == 14 and _picture(2, -3) == 9, "six tables are one, in any wood")
	_add("COUNTER", 3, -4)
	_check(_picture(2, -4) == 12 and _picture(3, -4) == 0, "a counter is something else")
	w.set_tile(_at(1, -4), w.T.GRASS)
	_check(_picture(0, -4) == 4, "and they close again")


func _facing() -> void:
	print("Finding its own way")
	_clear()
	_add("TABLE", 0, -4)
	for spot: Array in [[-1, -4, 3], [1, -4, 1], [0, -5, 0], [0, -3, 2]]:
		_add("CHAIR", spot[0], spot[1])
		_check(_picture(spot[0], spot[1]) == spot[2], "a chair looks at the table (%s)" % furniture.WAY_NAMES[spot[2]])
	w.set_tile(_at(0, -4), w.T.GRASS)
	_check(_picture(-1, -4) == 0, "until it is gone")
	for spot: Array in [[0, -1, 0], [-1, 0, 3], [1, 0, 1], [0, 1, 2]]:
		_clear()
		_add("WALL", 4 + spot[0], -4 + spot[1])
		_add("BOOKSHELF", 4, -4)
		_check(_picture(4, -4) == spot[2], "a bookshelf has its back to the wall (%s)" % furniture.WAY_NAMES[spot[2]])


func _turning() -> void:
	print("Turning")
	_clear()
	w.inventory.add("wood", 50)
	hammer.pick_shape("chair")
	var ghost := func() -> int: return int(w._chunks.preview(_at(0, -1), TileDefs.id_of("CHAIR"))["region"].position.x) / 24 - 48
	_check(ghost.call() == 0, "the preview faces you")
	_key("restart")
	_check(ghost.call() == 1, "R turns it")
	w.controls.secondary()
	_check(_picture(0, -1) == 1 and state.turned == {_at(0, -1): 1}, "and it is built that way")
	_key("restart")
	_key("restart")
	_check(_picture(0, -1) == 3, "R turns one that stands there")
	_add("TABLE", -1, -1)
	_check(_picture(0, -1) == 3, "it stays as you turned it")
	_check(w.building.drag.undo() == true and state.turned.is_empty(), "undo forgets it")
	hammer.pick_shape("table")
	hammer.pick_shape("chair")
	w.set_tile(_at(-1, -1), w.T.GRASS)
	_check(ghost.call() == 0, "another shape begins afresh")
	hammer.pick_shape("table")
	_check(not furniture.turn(_at(0, -1)), "a table has nothing to turn")


func _dragging() -> void:
	print("Dragging")
	_clear()
	w.inventory.add("wood", 60)
	var drag: RefCounted = w.building.drag
	var pull := func(shape: String, a: Vector2i, b: Vector2i) -> int:
		hammer.pick_shape(shape)
		if not drag.start(w.controls.held_piece(), here + a):
			return -1
		drag.move(here + b)
		return drag.finish()
	_check(pull.call("table", Vector2i(-2, -5), Vector2i(1, -3)) == 12 and w.inventory.count("wood") == 24, "a table of 4 x 3")
	_check(_picture(-1, -4) == 15, "whole in the middle")
	_check(pull.call("bench", Vector2i(-2, -2), Vector2i(1, -2)) == 4, "a long bench")
	_check(drag.undo() and drag.undo() and w.inventory.count("wood") == 60, "undo gives it all back")
	_check(not drag.start("chair", _at(0, -4)), "chairs go one at a time")


func _bar() -> void:
	print("The hammer's bar")
	_clear()
	w.inventory.add("stone", 30)
	w.inventory.add("pine_log", 3)
	hammer.pick_shape("table")
	hammer.pick_shape("wall")
	_check(hammer.piece() == "granite_wall", "walls of what you have most of")
	_key("build_page")
	_check(hammer.piece() == "pine_table" and hammer.kinds() == (["pine"] as Array[String]), "furniture is of wood")
	_key("build_shape")
	_check(hammer.piece() == "pine_counter", "the next piece")
	for i in 10:
		_key("build_shape")
	_check(hammer.shape == "table", "round and round")
	_key("build_page")
	_key("build_page")
	_check(hammer.piece() == "granite_wall", "and back to the walls")
	_key("build_page")
	_check(hammer.stock("pine_table") == 0 and hammer.stock("pine_chair") == 1, "it counts your logs")
	var bar: Control = load("res://hammer_bar.gd").new(w)
	root.add_child(bar)
	bar.refresh()
	var shown: Array = bar._shapes.keys().filter(func(s: String) -> bool: return bar._shapes[s].visible)
	_check(shown == hammer.FURNITURE.keys(), "the bar shows one page")
	hammer.pick_shape("chair")
	bar.refresh()
	_check(bar._hint.text.contains("R turns it"), "and tells you the key")
	bar.queue_free()


func _sitting() -> void:
	print("Sitting")
	for tile: String in ["CHAIR", "STOOL", "PALM_BENCH"]:
		_clear()
		_add(tile, 0, -1)
		_add("TABLE", 1, -1)
		w.inventory.select(5)
		var stood: Vector2 = w.player.position
		w.controls.secondary()
		_check(w.player.is_seated() and w.world_to_cell(w.player.position) == _at(0, -1) and w.player.facing == Vector2i.RIGHT, "you sit on a %s at the table" % tile.to_lower())
		_check(w.player.standing_at() == stood, "  a save puts you beside it")
		w.player._physics_process(0.1)
		_check(w.player.is_seated(), "  and stay there")
		Input.action_press("move_down")
		w.player._physics_process(0.1)
		Input.action_release("move_down")
		_check(not w.player.is_seated() and w.player.position.distance_to(stood) < 16.0 and w.can_stand(w.player.position), "  a step gets you up")
	_clear()
	_add("CHAIR", 0, -1)
	w.controls.secondary()
	_check(w.player.is_seated(), "with the hammer in hand too")
	w.stats.stamina = 10.0
	w.stats._rest = 0.0
	w.survival.advance(0.5)
	var seated: float = w.stats.stamina - 10.0
	w.player.start_hit_recovery(w.player.position + Vector2(9, 0))
	_check(not w.player.is_seated(), "a hit throws you off")
	w.stats.stamina = 10.0
	w.stats._rest = 0.0
	w.survival.advance(0.5)
	_check(is_equal_approx(seated, (w.stats.stamina - 10.0) * 1.5), "you rest faster on a chair")
	w.player._knock_time = 0.0


func _holding() -> void:
	print("Holding things")
	for tile: String in ["CUPBOARD", "CHARRED_BARREL"]:
		_clear()
		_add(tile, 0, -1)
		_check(w.building.interact(_at(0, -1)) and w.storage_menu.is_open, "a %s opens" % tile.to_lower())
		w.storage_menu.set_open(false)
		state.storage[_at(0, -1)] = [["wood", 5, 0]]
		for i in 9:
			w.building.strike(_at(0, -1))
		_check(w.get_tile(_at(0, -1)) == TileDefs.id_of(tile) and w.hud._toast.text == "Empty it first", "  and can't be broken while full")
	_clear()


func _light() -> void:
	print("Light")
	_add("PINE_LAMP", 0, -1)
	_check(w.lights.torches.has(_at(0, -1)), "a lamp shines")
	w.set_tile(_at(0, -1), w.T.GRASS)
	_check(not w.lights.torches.has(_at(0, -1)), "until it is gone")


func _saving() -> void:
	print("Saving")
	_clear()
	w.inventory.add("wood", 9)
	_add("CHAIR", 0, -1)
	_add("LAMP", 2, -1)
	furniture.face(_at(0, -1), 3)
	var stood: Vector2 = w.player.position
	furniture.sit(_at(0, -1))
	_check(w._saver.save(), "saved while you sit")
	var data: Dictionary = SaveSystem.read()["data"]
	_check(SaveSystem.read()["error"] == "" if SaveSystem.read().has("error") else true, "the file is fine")
	_check(data["turned"].size() == 1, "with the way of the chair")
	w.queue_free()
	await process_frame
	state.new_run()
	_check(state.turned.is_empty(), "a new run knows nothing of it")
	state.load_game()
	await _start()
	_check(state.turned == {_at(0, -1): 3} and _picture(0, -1) == 3, "it faces the same way after loading")
	_check(w.player.position.distance_to(stood) < 2.0 and not w.player.is_seated(), "and you stand beside it")
	_check(w.lights.torches.has(_at(2, -1)), "the lamp burns")
