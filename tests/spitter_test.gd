extends SceneTree
## The slime that shoots (1.8).
##   godot --headless --path . -s tests/spitter_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://spitter_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://spitter_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://spitter_test_totals.json"
	var w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	w.spawner.despawn_all()

	var here: Vector2i = w.world_to_cell(w.player.position)
	for x in range(-1, 12):
		w.set_tile(here + Vector2i(x, 0), TileDefs.id_of("GRASS"))
	w.player.position = w.ground.map_to_local(here)

	var slime: Enemy = w.spawner.spawn_at(here + Vector2i(5, 0), false, true)
	_check(slime is Spitter, "a spitter spawns")
	slime.set_physics_process(false)
	_check(slime._heading(w.player.position - slime.position) == Vector2.ZERO, "holds its distance")
	_check(slime._heading(Vector2(-20, 0)).x > 0.0, "backs off when crowded")
	slime.think(2.0)
	slime.think(1.0)
	var shots: Array = w.get_children().filter(func(n: Node) -> bool: return n is Projectile)
	_check(shots.size() == 1 and not shots[0].from_player, "it spits at you")
	w.stats.health = 100.0
	for i in 40:
		shots[0].advance(0.05)
	_check(w.stats.health < 100.0, "the glob hurts")

	w.set_tile(here + Vector2i(2, 0), TileDefs.id_of("WALL"))
	_check(not slime._clear_shot(), "a wall gives cover")

	w._saver.save()
	var rows: Array = root.get_node("GameState").enemies.duplicate()
	w.spawner.restore(slime.position, 2, rows[0][3] & 1 == 1, rows[0][3] & 2 == 2)
	_check(rows.size() == 1 and w.spawner.enemies().back() is Spitter, "stays a spitter in the save")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
