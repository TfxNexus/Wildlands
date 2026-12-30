extends SceneTree
## Creative mode in the running game.
## godot --headless --path . -s tests/creative_test.gd

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
	Drops.instant = true  # loot goes straight to the bag; drops_test.gd covers the ground
	SaveSystem.base = "user://creative_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://creative_test_settings.cfg"
	Totals.path = "user://creative_test_totals.json"
	var w = await _open(12345)
	var state = root.get_node("GameState")
	var c = w.creative
	_check(not c.enabled() and not w.stats.invincible, "a normal game has no cheats")
	w.creative_menu.set_open(true)
	_check(not w.creative_menu.is_open, "the panel stays shut outside creative mode")
	w._on_creative_requested()
	_check(c.enabled() and w.stats.invincible, "switching on from the Esc menu")
	w.stats.damage(500.0)
	_check(not w.stats.is_dead and w.stats.health == w.stats.MAX_HEALTH, "nothing hurts")

	for tab in w.creative_menu.TABS.size():
		w.creative_menu.set_open(true)
		w.creative_menu._tab = tab
		w.creative_menu._build()
		w.creative_menu.set_open(false)
	_check(true, "every tab builds")
	var menu = w.creative_menu
	menu.set_open(true)
	menu._tab = menu.TABS.find("Things")
	menu._build()
	var shown := func() -> int: return menu._cards.filter(func(e: Dictionary) -> bool: return e["card"].visible).size()
	menu._filter()
	_check(shown.call() == ItemDefs.order().size(), "every item has a picture")
	menu._query = "IRON sw"
	menu._filter()
	_check(shown.call() == 1, "searching narrows them down")
	menu._query = ""
	menu._kind = menu._kinds().find("Wear")
	menu._filter()
	_check(shown.call() == ItemDefs.order().filter(func(id: String) -> bool: return ItemDefs.slot(id) != "").size(), "and so does the kind")
	menu._kind = 0
	var old_look: Dictionary = state.look
	menu._next_person()
	_check(state.look != old_look, "you can change character")
	menu.set_open(false)

	c.give("wood", 10)
	c.give("axe", 10)
	_check(w.inventory.count("wood") == 10 and w.inventory.count("axe") == 1, "items given, tools capped")
	var recipes: Array = load("res://crafting.gd").recipes()
	w._actions.craft(recipes[0])
	_check(w.inventory.count("wood") == 10, "crafting is free")
	c.give_all()

	for biome: String in c.biomes():
		var found: bool = c.find_biome(biome)
		var here: int = w.get_tile(w.world_to_cell(w.player.position))
		_check(found and w.is_walkable(w.player.position)
			and TileDefs.get_def(here)["biome"] == biome, "travel to %s" % biome)
	for site: String in c.sites():
		var there: bool = c.find_site(site)
		for i in 3:   # rare places take more than one search
			there = there or c.find_site(site)
		_check(there, "travel to a %s" % site)
	c.go_home()

	c.set_time(c.NIGHT)
	_check(w.clock.is_night() and w.spawner.active, "night on demand")
	_check(c.spawn("slime") and w.spawner.count() == 1, "slime spawned")
	_check(c.spawn("wolf"), "wolf spawned")
	c.set_time(c.NOON)
	c.clear_enemies()
	c.frozen = true
	c.apply()
	_check(not w.clock.running, "time can be frozen")

	var cell: Vector2i = w.world_to_cell(w.player.position) + Vector2i(2, 0)
	var before: int = w.get_tile(cell)
	c.tools.hold("WALL")
	c.tools.press(MOUSE_BUTTON_LEFT, cell)
	c.tools.release(cell)
	_check(w.get_tile(cell) == w.T.WALL, "paint a tile")
	c.tools.undo()
	_check(w.get_tile(cell) == before, "undo it")

	c.noclip = true
	c.apply()
	_check(w._saver.save(), "saves")
	w.free()
	_check(state.load_game() == "" and state.creative, "loads as creative")
	var w2 = await _open(0)
	_check(w2.stats.invincible, "cheats are back on after loading")
	w2._on_creative_requested()
	_check(not w2.stats.invincible and w2.clock.running and w2.player.cheat_speed == 1.0,
		"switching off removes every cheat")

	w2.inventory.add("wall", 2)
	var wall_count: int = w2.inventory.count("wall")
	state.build_choice = "wall"
	var placed := false
	for side: Vector2i in w2.DIRS4:
		var at: Vector2i = w2.world_to_cell(w2.player.position) + side
		if not placed and w2.building.can_place("wall", at):
			w2.player.facing = side
			w2.building.place()
			placed = true
	_check(placed and w2.inventory.count("wall") == wall_count - 1, "placing costs an item again")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(1 if _failed else 0)


func _open(world_seed: int) -> Node:
	var w = load("res://main.tscn").instantiate()
	w.world_seed = world_seed
	root.add_child(w)
	await process_frame
	await process_frame
	return w
