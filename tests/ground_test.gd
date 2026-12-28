extends SceneTree
## Ground blocks (2.3): dig them up, carry them, lay them, and lead water into pits.
##   godot --headless --path . -s tests/ground_test.gd

const BLOCKS: Array[String] = ["dirt", "grass", "forest", "swamp", "sand", "desert", "snow", "ice", "clay", "mud", "gravel", "rock", "stone"]

var _failed := 0
var w
var here: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Drops.instant = true
	SaveSystem.base = "user://ground_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://ground_test_settings.cfg"
	Totals.path = "user://ground_test_totals.json"
	var state = root.get_node("GameState")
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
	_clear()

	print("Every block")
	var spot := here + Vector2i(1, 0)
	for soil in BLOCKS:
		var id := soil + "_block"
		_check(ItemDefs.has_item(id) and w.blocks.is_block(id), id + " is an item and a ground")
		w.set_tile(spot, w.T.DIRT if soil != "dirt" else w.T.GRASS)
		state.laid.clear()
		_give("shovel")
		_give(id)
		var had: int = w.inventory.count(id)
		_check(w.blocks.lay(id, spot) and w.inventory.count(id) == had - 1, "laying it costs one")
		_check(w.get_tile(spot) == w.blocks.ground_of(id) and w.is_walkable(spot), "you can walk on it")
		_dig(spot)
		_check(w.inventory.count(id) == had and w.get_tile(spot) == w.T.DIG_1, "and dig it up again")

	print("Holes remember")
	_clear()
	w.set_tile(spot, w.T.GRASS)
	for i in 4:
		_dig(spot)
	_check(w.get_tile(spot) == w.T.DUG_HOLE, "a hole")
	var pile := ["clay_block", "gravel_block", "sand_block", "snow_block"]
	for id: String in pile:
		_give(id)
		_check(w.blocks.lay(id, spot), "%s goes in" % id)
	_check(w.get_tile(spot) == w.T.SNOW, "the last one is the surface")
	var bytes: String = JSON.stringify(state.laid.get(spot))
	_check(state.save_game(), "saved")
	state.laid.clear()
	_check(state.load_game() == "" and JSON.stringify(state.laid.get(spot)) == bytes, "a save keeps what is below (%s)" % bytes)
	for i in 4:
		var id: String = pile[3 - i]
		var had: int = w.inventory.count(id)
		_dig(spot)
		_check(w.inventory.count(id) == had + 1, "%s comes out again" % id)

	print("Old saves")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.path))
	data.erase("laid")
	_check(SaveSystem.write(data) and state.load_game() == "" and state.laid.is_empty(), "a save without ground blocks opens")

	print("What is in the way")
	_clear()
	w.set_tile(spot, w.T.WALL)
	_check(w.blocks.why_not("dirt_block", spot) != "", "a wall")
	w.set_tile(spot, w.T.FOREST)
	_check(w.blocks.why_not("dirt_block", spot) != "", "a tree")
	w.set_tile(spot, w.T.GRASS)
	_check(w.blocks.why_not("grass_block", spot) != "", "the same ground")
	_check(w.blocks.why_not("dirt_block", spot + Vector2i(0, CaveGenerator.DEPTH)) != "", "caves")

	print("Climate")
	var was: String = w.biome_at(here)
	_give("desert_block")
	w.blocks.lay("desert_block", here)
	_check(w.get_tile(here) == w.T.DESERT and w.biome_at(here) == was, "laid desert sand does not make it hot")

	print("Water")
	_clear()
	var sea := here + Vector2i(-5, 2)
	w._base[sea] = w.T.WATER
	w.set_tile(sea, w.T.WATER)
	for i in range(1, 10):
		var cell := sea + Vector2i(i, 0)
		_dig(cell)
		_check(w.get_tile(cell) == w.T.DIG_1, "one strike stays dry")
		_dig(cell)
		_check(w.get_tile(cell) == (w.T.WATER if i <= 7 else w.T.DIG_2), "channel tile %d" % i)
	_give("dirt_block")
	_check(w.blocks.lay("dirt_block", sea + Vector2i(3, 0)) and w.is_walkable(sea + Vector2i(3, 0)), "a block makes land in water")
	_give("dirt_block")
	_check(w.blocks.lay("dirt_block", sea), "in natural water too")
	_dig(sea)
	_check(w.get_tile(sea) == w.T.WATER, "and digging that up gives the water back")

	print("Someone in the pit")
	_clear()
	w._base[sea] = w.T.WATER
	w.set_tile(sea, w.T.WATER)
	var pit := sea + Vector2i(0, 1)
	w.player.position = w.ground.map_to_local(pit)
	_dig(pit)
	_dig(pit)
	_check(w.get_tile(pit) == w.T.DIG_2, "no water while you stand in it")
	w.player.position = w.ground.map_to_local(here)
	w.blocks.update()
	_check(w.get_tile(pit) == w.T.WATER, "it comes when you step out")

	print("With the mouse")
	_clear()
	w.controls.mouse_aim = false
	w.player.facing = Vector2i.RIGHT
	_give("sand_block")
	for i in Inventory.HOTBAR:
		if w.inventory.slots[i] != null and w.inventory.slots[i][0] == "sand_block":
			w.inventory.select(i)
	if w.inventory.held() == "sand_block":
		w.controls.secondary()
		_check(w.get_tile(spot) == w.T.SAND, "right click lays the block you hold")
	else:
		_check(false, "sand is in the hotbar")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _clear() -> void:
	for x in range(-8, 9):
		for y in range(-5, 6):
			var cell := here + Vector2i(x, y)
			w._base[cell] = w.T.GRASS
			w.set_tile(cell, w.T.GRASS)
	root.get_node("GameState").laid.clear()


func _dig(cell: Vector2i) -> void:
	w.stats.stamina = 100.0
	w.digging.let_go()
	var was = w.inventory.slots[w.inventory.selected]
	var soft: bool = w.digging.judge(cell, "mine") != "ok"
	w.inventory.slots[w.inventory.selected] = ["shovel" if soft else "gold_pickaxe", 1, 0]
	w.digging.dig(cell)
	w.inventory.slots[w.inventory.selected] = was


func _give(id: String) -> void:
	if w.inventory.count(id) == 0:
		w.inventory.add(id, 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
