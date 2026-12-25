extends SceneTree
## The underground inside the running game (roadmap 1.4).
## godot --headless --path . -s tests/cave_test.gd

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
	Drops.instant = true  # loot goes straight to the bag; drops_test.gd covers the ground
	SaveSystem.base = "user://cave_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://cave_test_settings.cfg"
	Totals.path = "user://cave_test_totals.json"
	var w = await _open(12345)
	var state = root.get_node("GameState")
	var T = w.T
	var inv = w.inventory
	w.stats.invincible = true

	_check(w.landmarks._world.creative.find_site("cave"), "a cave mouth can be found")
	var mouth := Vector2i.ZERO
	for site: Dictionary in w.landmarks.sites:
		var here: Vector2i = w.world_to_cell(w.player.position)
		if site["type"] == "cave" and Vector2(here - site["cell"]).length() < 8.0:
			mouth = site["cell"]
	_check(w.landmarks.interact(mouth), "E on the cave mouth")
	await process_frame
	var ladder := mouth + Vector2i(0, CaveGenerator.DEPTH)
	_check(w.caves.under and w.get_tile(ladder) == T.CAVE_EXIT, "you are underground by a ladder")
	_check(w.world_to_cell(w.player.position) == ladder + Vector2i.DOWN, "standing below the ladder")
	_check(w.clock.color == DayNight.CAVE_COLOR and w.spawner.underground, "it is dark and slimes may come")

	var found := {}
	for x in range(-80, 81):
		for y in range(-80, 81):
			found[w.get_tile(ladder + Vector2i(x, y))] = true
	for tile in [T.CAVE_WALL, T.CAVE_FLOOR, T.COPPER_ORE, T.COAL, T.IRON_ORE, T.GOLD_ORE]:
		_check(found.has(tile), "underground has %s" % TileDefs.get_def(tile)["name"])
	_check(not found.has(T.WATER) and not found.has(T.GRASS), "and nothing from the surface")

	# tool tiers: the ore stays until the pick is good enough
	var spot := ladder + Vector2i(2, 1)
	for step: Array in [["pickaxe", T.COPPER_ORE, true], ["pickaxe", T.IRON_ORE, false],
			["copper_pickaxe", T.IRON_ORE, true], ["copper_pickaxe", T.GOLD_ORE, false],
			["iron_pickaxe", T.GOLD_ORE, true]]:
		w.set_tile(spot, step[1])
		_hold(inv, step[0])
		await _mine(w, spot)
		_check((w.get_tile(spot) == T.CAVE_FLOOR) == step[2], "%s %s %s" % [step[0],
			"mines" if step[2] else "cannot mine", TileDefs.get_def(step[1])["name"]])
	_check(inv.count("copper_ore") > 0 and inv.count("ore") > 0 and inv.count("gold_ore") > 0, "ores are carried")

	# smelting needs a furnace close by
	inv.add("wood", 10)
	inv.add("copper_ore", 10)
	var smelt := _recipe("copper_ingot")
	var before: int = inv.count("copper_ingot")
	w._actions.craft(smelt)
	_check(inv.count("copper_ingot") == before, "no smelting without a furnace")
	w.set_tile(spot, T.FURNACE)
	w._actions.craft(smelt)
	_check(inv.count("copper_ingot") == before + 1, "a furnace makes a copper ingot")

	var torch := ladder + Vector2i(-2, 1)
	w.set_tile(torch, T.TORCH)
	_check(w.lights.torches.has(torch) and not w.lights.covers(w.ground.map_to_local(torch)),
		"a torch gives light but no safe zone")

	var below: Vector2 = w.player.position
	_check(w._saver.save(), "saves underground")
	w.free()
	_check(state.load_game() == "", "loads again")
	var w2 = await _open(0)
	_check(w2.caves.under and w2.player.position == below, "still underground after loading")
	_check(w2.get_tile(spot) == T.FURNACE and w2.lights.torches.has(torch), "furnace and torch are kept")
	_check(w2.caves.interact(ladder), "E on the ladder")
	await process_frame
	var up: Vector2i = w2.world_to_cell(w2.player.position)
	_check(not w2.caves.under and Vector2(up - mouth).length() < 3.0, "back at the cave mouth")
	_check(w2.is_walkable(w2.player.position), "on open ground")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(1 if _failed > 0 else 0)


func _open(world_seed: int) -> Node:
	var w = load("res://main.tscn").instantiate()
	w.world_seed = world_seed
	root.add_child(w)
	await process_frame
	await process_frame
	return w


func _hold(inv: Inventory, id: String) -> void:
	for other in ["pickaxe", "copper_pickaxe", "iron_pickaxe"]:
		inv.remove(other, inv.count(other))
	inv.add(id, 1)
	for i in inv.slots.size():
		if inv.slots[i] != null and inv.slots[i][0] == id:
			inv.select(i)


## Strikes a cell until it breaks or it clearly never will.
func _mine(w: Node, cell: Vector2i) -> void:
	for i in 8:
		w.stats.stamina = 100.0
		w.stats.exhausted = false
		w.player.facing = Vector2i.UP
		w.player.position = w.ground.map_to_local(cell + Vector2i.DOWN)
		w.controls.smart = false
		w.controls.mouse_aim = false
		w._gathering.interact()
		await process_frame


func _recipe(id: String) -> Dictionary:
	for recipe in Crafting.recipes():
		if recipe["id"] == id:
			return recipe
	return {}
