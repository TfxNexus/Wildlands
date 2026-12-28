extends SceneTree
## Creatures: four directions, poses, and attacks you can step back from (2.2, D-064).
##   godot --headless --path . -s tests/creature_test.gd

var _failed := 0
var _hits := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://creature_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://creature_test_settings.cfg"
	Totals.path = "user://creature_test_totals.json"
	root.get_node("GameState").setup_seed = 12345
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await process_frame
	await process_frame
	w.spawner.set_process(false)
	w.animals.set_process(false)

	print("Sheets")
	var ids: Array = ["slime", "spitter"]
	for path: String in [AnimalSpawner.PATH, "res://data/water_creatures.json", "res://data/bosses.json"]:
		for def: Dictionary in ItemDefs.load_json(path):
			ids.append(def["id"])
	for id: String in ids:
		var sheet := (load(Creature.SHEETS % id) as Texture2D).get_image()
		var cell := sheet.get_height() / 3
		var full := sheet.get_width() == cell * Creature.COLUMNS
		var clipped := false
		for column in Creature.COLUMNS:
			for row in 3:
				var used := sheet.get_region(Rect2i(column * cell, row * cell, cell, cell)).get_used_rect()
				full = full and used.has_area()
				clipped = clipped or used.position.x == 0 or used.position.y == 0 or used.end.x == cell or used.end.y == cell
		_check(full, "%s has every pose in every direction" % id)
		_check(not clipped, "%s fits in its cells" % id)

	print("Directions")
	var here: Vector2i = w.world_to_cell(w.player.position)
	for x in range(-6, 7):
		for y in range(-6, 7):
			w.set_tile(here + Vector2i(x, y), TileDefs.id_of("GRASS"))
	var wolf: Animal = w.animals.spawn_at(here + Vector2i(3, 0), "wolf")
	wolf.set_physics_process(false)
	for case: Array in [[Vector2.DOWN, 0, false], [Vector2.RIGHT, 1, false], [Vector2.LEFT, 1, true], [Vector2.UP, 2, false]]:
		wolf._face(case[0])
		wolf._show("walk", 0.0)
		_check(wolf._sprite.region_rect.position == Vector2(2, case[1]) * wolf._cell and wolf._sprite.flip_h == case[2], "looks %s" % case[0])

	print("Attacks")
	wolf.touched_player.connect(func(_amount: float, _from: Vector2) -> void: _hits += 1)
	wolf.position = w.player.position + Vector2(12, 0)
	wolf._physics_process(0.05)
	_check(wolf.is_attacking() and _hits == 0, "it winds up before it bites")
	wolf._physics_process(0.2)
	_check(int(wolf._sprite.region_rect.position.x) / wolf._cell in [8, 9], "and you can see it")
	wolf._physics_process(0.2)
	_check(_hits == 1, "then it bites, once")
	for i in 10:
		wolf._physics_process(0.05)
	_check(_hits == 1 and not wolf.is_attacking(), "and pauses")
	wolf._hit_cd = 0.0
	wolf._physics_process(0.05)
	wolf.position += Vector2(30, 0)
	wolf._physics_process(0.2)
	wolf._physics_process(0.3)
	_check(_hits == 1, "stepping back in time saves you")

	print("Dying")
	wolf.hurt(1)
	_check(wolf._hurt_left > 0.0, "a hit shows")
	wolf.hurt(99)
	_check(wolf.is_dying() and w.animals.animals().is_empty(), "a dead wolf no longer counts")
	await create_timer(0.6).timeout
	_check(is_instance_valid(wolf) and int(wolf._sprite.region_rect.position.x) / wolf._cell == 14, "it lies on the ground")
	await create_timer(0.9).timeout
	_check(not is_instance_valid(wolf), "and is gone soon after")

	w.free()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
