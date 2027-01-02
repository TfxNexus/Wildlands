extends SceneTree
## Drinking underground, bats and walls, and the map's two layers (1.9).
##   godot --headless --path . -s tests/layers_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://layers_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://layers_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://layers_test_totals.json"
	var w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	w.spawner.despawn_all()
	w.caves.enter(w.world_to_cell(w.player.position))
	var here: Vector2i = w.world_to_cell(w.player.position)
	var lake := here + Vector2i.RIGHT
	w.set_tile(lake, w.T.WATER)
	w.player.facing = Vector2i.RIGHT
	w.controls.mouse_aim = false

	for held: String in ["", "torch", "pickaxe", "berries"]:
		var slot := 0
		if held != "":
			w.inventory.add(held, 1)
			for i in Inventory.HOTBAR:
				if w.inventory.slots[i] != null and w.inventory.slots[i][0] == held:
					slot = i
		else:
			slot = Inventory.HOTBAR - 1
		w.inventory.select(slot)
		w.stats.thirst = 30.0
		w.controls.secondary()
		_check(w.stats.thirst > 30.0, "drinks holding '%s'" % held)

	# a bat cannot cross rock
	var wall := here + Vector2i.LEFT
	w.set_tile(wall, w.T.CAVE_WALL)
	w.set_tile(here, w.T.CAVE_FLOOR)
	w.player.position = w.ground.map_to_local(here + Vector2i.DOWN)
	var bat: Animal = w.animals.spawn_at(here, "bat")
	_check(bat != null, "a bat spawns")
	if bat != null:
		for i in 40:
			bat._move(Vector2(-1, 0))
		_check(w.world_to_cell(bat.position) != wall, "the wall stops it")

	var screen = w.minimap.screen
	w.minimap.set_full(true)
	_check(screen._layer.text == "Map: Caves", "the map opens on your layer")
	screen._layer.pressed.emit()
	_check(screen._layer.text == "Map: Deeps" and Levels.is_deep(Vector2i(screen.view.centre)), "then the Deeps")
	screen._layer.pressed.emit()
	_check(screen._layer.text == "Map: Core" and Levels.is_core(Vector2i(screen.view.centre)), "then the Core")
	screen._layer.pressed.emit()
	_check(screen._layer.text == "Map: Surface" and not Levels.is_cave(Vector2i(screen.view.centre)), "and can show the surface")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
