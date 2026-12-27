extends SceneTree
## Digging down with a shovel (1.9).
##   godot --headless --path . -s tests/dig_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://dig_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://dig_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://dig_test_totals.json"
	var w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	w.spawner.despawn_all()

	var here: Vector2i = w.world_to_cell(w.player.position)
	var spot := here + Vector2i.RIGHT
	w.set_tile(spot, TileDefs.id_of("GRASS"))
	_check(w.map != null, "an endless world")

	w._gathering.strike(spot)
	_check(w.get_tile(spot) == w.T.GRASS, "bare hands don't dig")
	w.inventory.add("shovel", 1)
	for i in Inventory.HOTBAR:
		if w.inventory.slots[i] != null and w.inventory.slots[i][0] == "shovel":
			w.inventory.select(i)
	var stamina: float = w.stats.stamina
	for stage: int in [w.T.DIG_1, w.T.DIG_2, w.T.DIG_3, w.T.DUG_HOLE]:
		w._gathering.strike(spot)
		_check(w.get_tile(spot) == stage, "dig stage %d" % stage)
	_check(w.stats.stamina < stamina, "digging is tiring")

	# a chest already down there must survive the landing being cleared
	var below := spot + Vector2i(0, CaveGenerator.DEPTH)
	var chest := below + Vector2i.RIGHT
	w.map.ensure(chest)
	w.set_tile(chest, TileDefs.id_of("STORAGE"))
	_check(w.caves.interact(spot), "the hole leads down")
	_check(w.get_tile(below) == w.T.CAVE_EXIT, "the ladder is right below the hole")
	_check(w.get_tile(chest) == w.T.STORAGE, "your chest is left alone")
	_check(CaveGenerator.is_under(w.world_to_cell(w.player.position)), "you are underground")
	_check(w.caves.interact(below), "the ladder leads back")
	_check(not CaveGenerator.is_under(w.world_to_cell(w.player.position)), "back on the surface")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
