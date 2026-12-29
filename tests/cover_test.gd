extends SceneTree
## Ground, cover and object on every tile, paths, and saves from before (2.3).
##   godot --headless --path . -s tests/cover_test.gd

const PATHS: Array[String] = ["stepping_stones", "boardwalk", "cobbles", "bricks", "floor"]

var _failed := 0
var w
var here: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Drops.instant = true
	SaveSystem.base = "user://cover_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://cover_test_settings.cfg"
	Totals.path = "user://cover_test_totals.json"
	var state = root.get_node("GameState")
	await _open()
	var spot := here + Vector2i(1, 0)

	print("Lay and lift")
	for id in PATHS:
		_clear()
		_hold(id)
		var tile: int = TileDefs.id_of(id.to_upper())
		var had: int = w.inventory.count(id)
		w.controls.secondary()
		_check(w.get_tile(spot) == tile and w.inventory.count(id) == had - 1, "%s goes down" % id)
		_check(w.ground_type(spot) == w.T.GRASS and w.cover_at(spot) == tile, "with the grass still below")
		_check(not w.building.can_place(id, spot) and w.is_walkable(w.ground.map_to_local(spot)), "once, and you can walk on it")
		_strike(spot, 3)
		_check(w.get_tile(spot) == w.T.GRASS and (w.inventory.count(id) == had or (id == "floor" and w.inventory.count("wood") == 1)), "hitting it gives it back, a floor as wood")
		_check(not state.places.has(spot) or w._base[spot] != w.T.GRASS, "and leaves nothing to save")

	print("Three things on one tile")
	_clear()
	w.inventory.remove("wood", w.inventory.count("wood"))   # room in the hotbar
	_hold("sand_block")
	_need("shovel")
	w.blocks.lay("sand_block", spot)
	_hold("cobbles")
	w.controls.secondary()
	_hold("wall")
	w.controls.secondary()
	_check(w.data.at(spot) == [w.T.SAND, TileDefs.id_of("COBBLES"), w.T.WALL], "sand, cobbles and a wall")
	_check(w.blocks.why_not("dirt_block", spot) != "", "no digging below them")
	_strike(spot, 4)
	_check(w.get_tile(spot) == TileDefs.id_of("COBBLES"), "the wall comes off")
	var cobbles: int = w.inventory.count("cobbles")
	_hold("bricks")
	w.controls.secondary()
	_check(w.get_tile(spot) == TileDefs.id_of("BRICKS") and w.inventory.count("cobbles") == cobbles + 1, "another path takes its place")
	_strike(spot, 3)
	_check(w.get_tile(spot) == w.T.SAND, "then the sand")

	print("Under your feet, not in pits")
	_clear()
	_check(w.building.can_place("cobbles", here) and not w.building.can_place("wall", here), "a path fits where you stand")
	w.set_tile(spot, w.T.DIG_2)
	_check(not w.building.can_place("cobbles", spot), "not over a pit")
	w.set_tile(spot, w.T.WATER)
	_check(not w.building.can_place("cobbles", spot), "not on water")

	print("Pictures")
	_clear()
	var middle := here + Vector2i(0, -3)
	for cell: Vector2i in [middle, middle + Vector2i.RIGHT, middle + Vector2i.DOWN]:
		w.set_tile(cell, TileDefs.id_of("COBBLES"))
	_check(w._chunks._open.decor.get_cell_atlas_coords(middle).x == 6, "a path joins its neighbours")
	w.set_tile(middle + Vector2i.RIGHT, w.T.GRASS)
	_check(w._chunks._open.decor.get_cell_atlas_coords(middle).x == 4, "and closes when one is lifted")

	print("Saving")
	w.set_tile(spot, w.T.SAND)
	w.set_tile(spot, w.T.FLOOR)
	w.set_tile(spot, w.T.STORAGE)
	_check(w._saver.save(), "saved")
	var before: Dictionary = state.places.duplicate(true)
	_check(state.load_game() == "" and state.places == before, "all three slots come back")

	print("A save from version 6")
	var old: Dictionary = load("res://tests/scenes/old_saves.gd").to_v7(JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.path)))
	var at := [spot.x, spot.y]
	old["version"] = 6
	old["tiles"] = [at + [w.T.BED], [spot.x, spot.y + 1, w.T.FLOOR], [spot.x, spot.y + 2, w.T.WALL], [spot.x, spot.y + 3, w.T.DIG_2], [spot.x, spot.y + 4, 9999]]
	old["under"] = [at + [w.T.SAND], at + [w.T.FLOOR], [spot.x, spot.y + 1, w.T.STUMP]]
	var file := FileAccess.open(SaveSystem.path, FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	_check(state.load_game() == "", "opens")
	_check(state.places[spot] == [w.T.SAND, w.T.FLOOR, w.T.BED], "a bed on a floor on sand")
	_check(state.places[spot + Vector2i(0, 1)] == [w.T.STUMP, w.T.FLOOR, -1], "a floor over a stump")
	_check(state.places[spot + Vector2i(0, 2)] == [-1, -1, w.T.WALL], "a wall from before the ground was kept")
	_check(state.places[spot + Vector2i(0, 3)] == [w.T.DIG_2, -1, -1], "a pit")
	_check(not state.places.has(spot + Vector2i(0, 4)), "an unknown tile is left out")
	w.free()
	await _open()
	_check(w.get_tile(spot) == w.T.BED and w.cover_at(spot) == w.T.FLOOR, "the world shows it")
	var wall := spot + Vector2i(0, 2)
	_check(w.get_tile(wall) == w.T.WALL and TileDefs.is_walkable(w.data.below_top(wall)), "breaking the old wall leaves open ground")
	_check(w._saver.save(), "saving upgrades the file")
	var kept: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.path + ".old"))
	_check(kept != null and int(kept["version"]) == 6, "and keeps a copy of the old one")
	_check(int(JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.path))["version"]) == SaveSystem.VERSION, "the newest version")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _open() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	w.spawner.despawn_all()
	w.animals.set_process(false)
	for a: Node in w.animals.animals():
		a.free()
	here = w.world_to_cell(w.player.position)
	w.player.position = w.ground.map_to_local(here)


func _clear() -> void:
	for x in range(-5, 6):
		for y in range(-5, 6):
			var cell := here + Vector2i(x, y)
			w._base[cell] = w.T.GRASS
			w.set_tile(cell, w.T.GRASS)
	w.effects.clear(here + Vector2i(1, 0))
	w.controls.mouse_aim = false
	w.player.facing = Vector2i.RIGHT


func _need(id: String) -> void:
	if w.inventory.count(id) == 0:
		w.inventory.add(id, 1 if ItemDefs.has_item(id) and id == "shovel" else 2)


func _hold(id: String) -> void:
	_need(id)
	for i in w.inventory.slots.size():
		if w.inventory.slots[i] != null and w.inventory.slots[i][0] == id:
			w.inventory.select(i)
			return


func _strike(cell: Vector2i, times: int) -> void:
	for i in times:
		w.building.strike(cell)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
