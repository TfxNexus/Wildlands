extends SceneTree
## The caves lie right below the surface, at the same x and y, and nothing on one level
## touches the other (2.5, D-089).
## godot --headless --path . -s tests/levels_test.gd

var _failed := 0
var w
var state


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://levels_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://levels_test_settings.cfg"
	Totals.path = "user://levels_test_totals.json"
	state = root.get_node("GameState")
	await _open()

	print("One place, two levels")
	for cell: Vector2i in [Vector2i(5, -7), Vector2i(-900, 12000), Vector2i(3, 32768 - 40), Vector2i(3, 32768 + 40)]:
		_check(Levels.from_row(Levels.to_row(cell)) == cell and Levels.on(Levels.on(cell, -1), Levels.of(cell)) == cell, "%s there and back" % cell)
	_check(Levels.from_row(Levels.to_row(state.NO_BED)) == state.NO_BED, "no bed stays no bed")

	w.creative.find_site("cave")
	await process_frame
	var site: Dictionary = w.landmarks.sites.filter(func(s: Dictionary) -> bool:
		return s["type"] == "cave" and Vector2(s["cell"] - w.world_to_cell(w.player.position)).length() < 8.0)[0]
	var mouth: Vector2i = site["cell"]
	var stand: Vector2i = w.world_to_cell(w.player.position)
	var fire := _open_near(stand + Vector2i(2, 0))
	w.set_tile(fire, w.T.CAMPFIRE)
	w.drops.spawn("wood", 3, 0, w.cell_to_world(stand))
	w.drops.list()[0].wait = 1000.0
	var above: Vector2 = w.drops.list()[0].position
	w.spawner.enabled = false
	w.animals.enabled = false
	w.water_life.enabled = false
	w.spawner.restore(w.cell_to_world(stand + Vector2i(3, 0)), 2)
	_check(w.spawner.count() == 1 and w.lights.covers(w.cell_to_world(fire)), "a fire, wood and a slime on the surface")

	print("Going down")
	w.landmarks.interact(mouth)
	await process_frame
	await process_frame
	var ladder := Levels.on(mouth, -1)
	_check(w.level == -1 and w.caves.under, "a level down")
	_check(w.player.position.distance_to(w.cell_to_world(mouth)) < 40.0, "right below the cave mouth, not far away")
	_check(w.spawner.count() == 0 and w.creatures().is_empty(), "the slime stayed above")
	_check(not w.lights.covers(w.cell_to_world(fire)) and not w.lights.cells[fire].visible, "so did the safety and light of the fire")
	_check(w.drops.list().is_empty() and w.drops.all().size() == 1 and not w.drops.all()[0].visible, "and the wood")
	_check(w.landmarks.pictures.all(func(p: Array) -> bool: return not p[0].visible), "no ruins or cave mouths in the caves")
	var box: Rect2 = w.landmarks.solids[w.landmarks.solids.keys()[0]][0]
	_check(w.landmarks.solids.keys().all(func(c: Vector2i) -> bool: return not Levels.is_cave(c)) and box.has_area(), "nor their walls")
	w.controls.aim.pointer = w.cell_to_world(mouth)
	_check(w.controls.aim.pointed().all(func(c: Vector2i) -> bool: return Levels.is_cave(c)), "and you only point at cave tiles")
	_check(w.ground.get_cell_source_id(Levels.flat(ladder)) == 0 and w._chunks.objects.has(ladder), "the cave is drawn in its real place")
	_check(w._chunks.objects.keys().all(func(c: Vector2i) -> bool: return Levels.is_cave(c)), "and nothing of the surface is left")

	print("Things below")
	var torch := ladder + Vector2i(1, 1)
	w.set_tile(torch, w.T.TORCH)
	var chest := ladder + Vector2i(-1, 1)
	w.set_tile(chest, w.T.STORAGE)
	state.storage[chest] = ChestSlots.from_counts({"wood": 5}, {})
	w.set_tile(ladder + Vector2i(-1, 2), w.T.BED)
	state.bed = ladder + Vector2i(-1, 2)
	w.drops.spawn("stone", 2, 0, w.player.position)
	w.drops.list()[0].wait = 1000.0
	load("res://waypoints.gd").add(ladder, "Down here")
	w.spawner.restore(w.cell_to_world(ladder + Vector2i(1, 2)), 2)
	_check(w.lights.torch_lit(w.cell_to_world(torch)) and w.lights.torches[torch].visible, "a torch lights the cave")
	var rock := _rock_below(ladder)
	_check(_in_front(rock), "you stand in front of a rock you are south of")
	var before := _facts()
	_check(w._saver.save(), "saves")

	print("A save from version 7")
	var data: Dictionary = load("res://tests/scenes/old_saves.gd").to_v7(JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.path)))
	_check(data["player"].size() == 2 and data["player"][1] > 500000.0 and data["bed"][1] > 32000, "had its caves far to the south")
	var file := FileAccess.open(SaveSystem.path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	for pass_name: String in ["upgraded", "saved and opened once more"]:
		w.free()
		var error: String = state.load_game()
		_check(error == "", "%s: opens %s" % [pass_name, error])
		await _open()
		var after := _facts()
		for key: String in before:
			var same: bool = _all_near(after[key], before[key]) if key == "slimes" else after[key] == before[key]
			_check(same, "%s: %s" % [pass_name, key])
			if not same:
				print("      ", str(before[key]).left(300), "\n      ", str(after[key]).left(300))
		_check(w._saver.save(), "%s: saves" % pass_name)
	_check(int(JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.path + ".old"))["version"]) == 7, "the old file is kept")

	print("Going up")
	w.spawner.enabled = false
	w.animals.enabled = false
	w.caves.interact(ladder)
	await process_frame
	await process_frame
	_check(w.level == 0 and w.player.position.distance_to(w.cell_to_world(mouth)) < 40.0, "back at the mouth")
	_check(w.lights.cells[fire].visible and w.lights.covers(w.cell_to_world(fire)), "the fire burns")
	_check(not w.lights.torches[torch].visible and not w.lights.torch_lit(w.cell_to_world(torch)), "the torch below doesn't shine through")
	_check(w.drops.list().size() == 1 and w.drops.list()[0].id == "wood" and w.drops.list()[0].position == above, "the wood still lies there")
	_check(w.landmarks.pictures.any(func(p: Array) -> bool: return p[0].visible), "the cave mouth is back")
	_check(w._chunks.objects.keys().all(func(c: Vector2i) -> bool: return not Levels.is_cave(c)), "nothing of the cave is left")

	print("Waking at a bed below")
	w.flow.respawn()
	w.free()
	await _open()
	_check(w.level == -1 and Vector2(w.world_to_cell(w.player.position) - state.bed).length() < 3.0, "you wake in the cave, by the bed")
	w.creative.go_home()
	_check(w.level == 0 and Vector2(w.world_to_cell(w.player.position) - w.map.spawn).length() < 5.0, "and home is on the surface")

	w.free()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(1 if _failed > 0 else 0)


## All that a save must bring back.
func _facts() -> Dictionary:
	var fires: Array = w.lights.cells.keys()
	var torches: Array = w.lights.torches.keys()
	fires.sort()
	torches.sort()
	var drops: Array = w.drops.to_rows().map(func(r: Array) -> Array: return r.slice(0, 6))
	drops.sort()
	var seen: Array = state.explored_chunks.keys()
	seen.sort()
	return {"level": w.level, "place": w.player.position, "changed tiles": state.places, "chests": state.storage,
		"bed": state.bed, "loot on the ground": drops, "explored map": seen,
		"waypoints": state.waypoints.map(func(p: Dictionary) -> Array: return [p["cell"], p["name"]]),
		"slimes": w.spawner.enemies().map(func(e: Node2D) -> Vector2: return e.position), "lights": [fires, torches]}


## Slimes wander a little between the two looks.
func _all_near(some: Array, others: Array) -> bool:
	return some.size() == others.size() and range(some.size()).all(func(i: int) -> bool: return some[i].distance_to(others[i]) < 64.0)


func _open_near(cell: Vector2i) -> Vector2i:
	for reach in 6:
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				if w.is_open(cell + Vector2i(x, y)):
					return cell + Vector2i(x, y)
	return cell


## A cave rock with open floor to its south.
func _rock_below(from: Vector2i) -> Vector2i:
	for reach in 12:
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				var cell := from + Vector2i(x, y)
				if w.get_tile(cell) == w.T.CAVE_WALL and w.get_tile(cell + Vector2i.DOWN) == w.T.CAVE_FLOOR and w._chunks.objects.has(cell):
					return cell
	return from


## Standing as close to its south side as you can get, your feet are sorted after it.
func _in_front(rock: Vector2i) -> bool:
	var at: Vector2 = w.cell_to_world(rock + Vector2i.DOWN)
	while w.bodies._fits(at + Vector2.UP, Bodies.PLAYER, Bodies.PLAYER_FOOT, false, null, -1):
		at += Vector2.UP
	return at.y > w._chunks.objects[rock].position.y


func _open() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	w.stats.pickup_radius = -1.0  # loot stays where it is
	await process_frame
	await process_frame
	w.stats.invincible = true
