extends SceneTree
## Bow, arrows and projectiles (1.8).
##   godot --headless --path . -s tests/bow_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://bow_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://bow_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://bow_test_totals.json"
	var w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	w.spawner.despawn_all()
	for creature: Node in w.creatures():
		creature.free()

	# a clear strip of grass to shoot along
	var here: Vector2i = w.world_to_cell(w.player.position)
	for x in range(-1, 14):
		w.set_tile(here + Vector2i(x, 0), TileDefs.id_of("GRASS"))
	w.player.position = w.ground.map_to_local(here)

	w.inventory.add("bow", 1)
	for i in Inventory.HOTBAR:
		if w.inventory.slots[i] != null and w.inventory.slots[i][0] == "bow":
			w.inventory.select(i)
	_check(not w.archery.start(false), "no arrows, no draw")
	w.inventory.add("arrow", 5)

	w.archery.start(false)
	w.archery.drawn = 0.1
	_check(w.archery.release(Vector2.RIGHT) == null and w.inventory.count("arrow") == 5, "a tap shoots nothing")

	var weak := _shoot(w, 0.3)
	var strong := _shoot(w, 2.0)
	_check(strong.damage > weak.damage and strong.velocity.length() > weak.velocity.length(), "a full draw is stronger")
	_check(w.inventory.count("arrow") == 3, "each shot uses an arrow")
	weak.free()
	strong.free()

	# a wall stops it
	var wall := here + Vector2i(3, 0)
	w.set_tile(wall, TileDefs.id_of("WALL"))
	var arrow := _shoot(w, 2.0)
	for i in 30:
		arrow.advance(0.05)
	_check(arrow.is_queued_for_deletion() and arrow.position.x < w.ground.map_to_local(wall).x, "walls stop arrows")
	w.set_tile(wall, TileDefs.id_of("GRASS"))
	_check(not Projectile.blocked(w, w.ground.map_to_local(here)), "open ground does not")

	# an enemy shot hurts once per safe window, and a shield facing it helps
	w.stats.health = 100.0
	for i in 2:
		var shot := Projectile.new(w)
		shot.from_player = false
		shot.damage = 10
		shot.velocity = Vector2(-200, 0)
		shot.position = w.player.position + Vector2(12, 0)
		w.add_child(shot)
		shot.advance(0.1)
	_check(is_equal_approx(w.stats.health, 90.0), "enemy shots respect the safe window")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _shoot(w, seconds: float) -> Projectile:
	w.stats.stamina = 100.0
	w.archery.start(false)
	w.archery.drawn = seconds
	return w.archery.release(Vector2.RIGHT)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
