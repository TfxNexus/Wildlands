extends SceneTree
## Cave creatures, lakes and places (1.9).
##   godot --headless --path . -s tests/depths_test.gd

var _failed := 0


func _initialize() -> void:
	Drops.instant = true
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://depths_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://depths_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://depths_test_totals.json"
	var w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	var state = root.get_node("GameState")

	var gen := CaveGenerator.new(12345)
	var found := {}
	var chest := Vector2i.ZERO
	for x in range(-160, 160):
		for y in range(-160, 160):
			var cell := Vector2i(x, y + CaveGenerator.DEPTH)
			var tile := gen.tile_at(cell)
			found[tile] = true
			if tile == w.T.CAVE_CHEST:
				chest = cell
	for tile: int in [w.T.WATER, w.T.CAVE_CHEST, w.T.SUPPORT, w.T.CRYSTAL]:
		_check(found.has(tile), "underground has %s" % TileDefs.get_def(tile)["name"])
	CaveGenerator.rules = 4
	_check(CaveGenerator.place_at(12345, chest).is_empty(), "older worlds keep their caves")
	CaveGenerator.rules = state.world_gen

	w.map.ensure(chest)
	var had := var_to_str(w.inventory.all())
	_check(w.caves.interact(chest) and w.get_tile(chest) == w.T.CAVE_CHEST_OPEN, "a chest opens once")
	_check(var_to_str(w.inventory.all()) != had, "and holds something")

	var kinds := {}
	for i in 60:
		kinds[w.animals.kind_for("cave")] = true
	_check(kinds.has("bat") and kinds.has("spider"), "bats and spiders live in caves")
	w.caves.enter(w.world_to_cell(w.player.position))
	w.set_tile(w.world_to_cell(w.player.position) + Vector2i.RIGHT, w.T.CAVE_FLOOR)
	var bat: Animal = w.animals.spawn_at(w.world_to_cell(w.player.position) + Vector2i.RIGHT, "bat")
	_check(bat != null, "a bat spawns")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
