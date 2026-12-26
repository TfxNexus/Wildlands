extends SceneTree
## Chips, leaves, sparks and the camera shake (1.7).
##   godot --headless --path . -s tests/impact_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Drops.instant = true
	SaveSystem.base = "user://impact_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://impact_test_settings.cfg"
	Totals.path = "user://impact_test_totals.json"
	var w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	w.spawner.despawn_all()

	var cell: Vector2i = w.world_to_cell(w.player.position) + Vector2i(3, 0)
	for tile: String in ["FOREST", "SNOW_FOREST", "CACTUS", "ROCK", "GOLD_ORE", "HERB", "WALL", "FURNACE"]:
		w.impacts._bits.clear()
		w.set_tile(cell, TileDefs.id_of(tile))
		w.impacts.hit_cell(cell, false)
		var few: int = w.impacts.count()
		w.impacts._bits.clear()
		w.impacts.hit_cell(cell, true)
		_check(few > 0 and w.impacts.count() > few, "%s throws bits, more when it breaks" % tile)

	# a real swing goes through the same path
	w.impacts._bits.clear()
	w.set_tile(cell, TileDefs.id_of("FOREST"))
	w._gathering.strike(cell, true)
	_check(w.impacts.count() > 0, "chopping a tree throws chips")

	w.impacts.shake(Impacts.BREAK_SHAKE)
	w.impacts._process(0.02)
	_check(w.player.camera.offset != Vector2.ZERO, "the camera shakes")
	w.impacts._process(Impacts.SHAKE_SECONDS)
	_check(w.player.camera.offset == Vector2.ZERO, "and comes back to rest")

	w.impacts._bits.clear()
	var enemy := Enemy.new()
	w.add_child(enemy)
	enemy._world = w
	enemy.hp = 5
	enemy.hurt(1, Vector2.RIGHT)
	_check(w.impacts.count() > 0, "hitting a creature throws sparks")

	for i in 100:
		w.impacts.hit_cell(cell, true)
	_check(w.impacts.count() <= Impacts.MAX_BITS, "the number of bits is capped")
	for i in 200:
		w.impacts._process(0.02)
	_check(w.impacts.count() == 0, "bits fade away")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
