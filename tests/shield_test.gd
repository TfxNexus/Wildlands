extends SceneTree
## The off-hand shield (1.8).
##   godot --headless --path . -s tests/shield_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://shield_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://shield_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://shield_test_totals.json"
	var w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	w.spawner.despawn_all()

	w.inventory.add("wood_shield", 1)
	w.survival.wear("wood_shield")
	_check(w.shield.worn() == "wood_shield", "a shield goes in the off hand")
	_check(w.survival.defense() == 0, "a shield is not armour")
	w.player.facing = Vector2i.RIGHT
	var front: Vector2 = w.player.global_position + Vector2(10, 0)
	var behind: Vector2 = w.player.global_position - Vector2(10, 0)
	_check(w.shield.block(front) == 0.0, "a lowered shield stops nothing")
	w.shield.held = true
	_check(w.shield.block(behind) == 0.0, "nothing from behind")
	var before: float = w.stats.stamina
	_check(is_equal_approx(w.shield.block(front), 0.6), "stops 60% from the front")
	_check(w.stats.stamina < before, "blocking costs stamina")
	w.stats.stamina = 1.0
	_check(w.shield.block(front) == 0.0, "no stamina, no block")

	w.stats.stamina = 100.0
	w.stats.health = 100.0
	w._take_hit(10.0, front)
	_check(is_equal_approx(w.stats.health, 96.0), "a blocked hit hurts less")

	w.inventory.add("iron_shield", 1)
	_check(w.survival.is_upgrade("iron_shield"), "iron replaces wood")
	w.survival.wear("iron_shield")
	_check(not w.survival.is_upgrade("wood_shield"), "wood does not replace iron")
	w.inventory.remove("iron_shield", 1)
	w.survival.advance(0.1)
	_check(w.shield.worn() == "", "a shield you no longer carry is put away")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
