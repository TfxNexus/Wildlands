extends SceneTree
## Hotbar, inventory screen, holding tools, swinging, block breaking and the HUD.
## godot --headless --path . -s tests/controls_test.gd

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
	Drops.instant = true  # loot goes straight to the bag; drops_test.gd covers the ground
	SaveSystem.base = "user://controls_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://controls_test_settings.cfg"
	Totals.path = "user://controls_test_totals.json"
	var w = await _open(12345)
	var state = root.get_node("GameState")
	var inv = w.inventory
	var c = w.controls

	inv.add("wood", 150)
	_check(inv.slots[0] == ["wood", 99] and inv.slots[1] == ["wood", 51], "stacks of 99 fill the hotbar first")
	inv.add("axe", 1)
	_key(KEY_3)
	await process_frame
	_check(inv.selected == 2 and inv.held() == "axe", "key 3 holds the third slot")
	w.bag.set_open(true)
	_check(w.bag.is_open and w.player.locked, "I screen locks the player")
	w.bag.click(2)
	w.bag.click(20)
	_check(inv.slots[20] == ["axe", 1] and inv.slots[2] == null, "move a stack")
	w.bag.click(20, false, true)
	_check(inv.slots[2] == ["axe", 1], "shift click back to the hotbar")
	w.bag.click(1, true)
	w.bag.click(25)
	_check(inv.slots[25] == ["wood", 26] and inv.slots[1] == ["wood", 25], "right click splits")
	_check(inv.count("wood") == 150 and inv.count("axe") == 1, "nothing lost or copied")
	w.bag.set_open(false)

	# a tree next to the player
	var here: Vector2i = w.world_to_cell(w.player.position)
	var tree := here + Vector2i.RIGHT
	var forest := TileDefs.id_of("FOREST")
	w.set_tile(tree, forest)
	w.player.facing = Vector2i.RIGHT
	inv.select(0)
	_check(w._gathering.hits_needed(TileDefs.harvest(forest)) == 5, "bare hands: 5 hits")
	inv.select(2)
	_check(w._gathering.hits_needed(TileDefs.harvest(forest)) == 3, "axe in hand: 3 hits")
	c.mouse_aim = false
	w.player.facing = Vector2i.LEFT
	_check(c.target_cell() != tree, "a tree behind you is never the target")
	w.player.facing = Vector2i.RIGHT
	_check(c.target_cell() == tree, "the tree in front of you is")
	var target: Vector2i = c.target_cell()
	c.primary()
	_check(w.effects.damage[target]["hits"] == 1 and w.get_tile(target) == forest, "one hit cracks it")
	c.mouse_aim = false
	c.primary()
	c.primary()
	_check(w.get_tile(target) != forest and not w.effects.damage.has(target), "third hit fells it")

	# one swing hits the creature and the tree it stands by (D-040)
	for click: bool in [true, false]:
		c.mouse_aim = false
		w.set_tile(tree, forest)
		w.effects.clear(tree)
		w.player.facing = Vector2i.RIGHT
		w.player.position = w.ground.map_to_local(here)
		var slime = w.spawner._add(w.ground.map_to_local(tree), false)
		slime.hp = 99
		var stamina: float = w.stats.stamina
		var cost: float = w._gathering.stamina_cost(TileDefs.harvest(forest)) / 3.0
		if click:
			c.primary()
		else:
			_key(KEY_SPACE)
		_check(slime.hp < 99 and w.effects.damage.get(tree, {}).get("hits", 0) == 1,
			"one %s hits the slime and the tree" % ("click" if click else "Space"))
		_check(is_equal_approx(w.stats.stamina, stamina - cost), "stamina is charged once")
		slime.free()
		w.effects.clear(tree)

	# a slime behind you: only strong help turns to it, and then leaves the tree alone
	GameSettings.aim_help = 1
	w.player.facing = Vector2i.RIGHT
	var behind = w.spawner._add(w.ground.map_to_local(here + Vector2i.LEFT), false)
	behind.hp = 99
	w.set_tile(here + Vector2i.LEFT, TileDefs.id_of("GRASS"))
	c.primary()
	_check(behind.hp == 99 and w.effects.damage.has(tree), "light help never turns you round")
	w.effects.clear(tree)
	w.player.facing = Vector2i.RIGHT
	GameSettings.aim_help = 2
	c.primary()
	GameSettings.aim_help = 1
	_check(behind.hp < 99 and not w.effects.damage.has(tree), "no chopping on the other side of the swing")
	behind.free()
	w.set_tile(tree, TileDefs.id_of("GRASS"))

	# a rock needs the pickaxe in your hand
	var rock := here + Vector2i.DOWN
	w.set_tile(rock, TileDefs.id_of("ROCK"))
	inv.add("pickaxe", 1)
	inv.select(0)
	GameSettings.aim_help = 0
	w.player.facing = Vector2i.DOWN
	w._gathering.interact()
	_check(not w.effects.damage.has(rock), "a pickaxe in the bag is not enough")

	inv.add("wall", 1)
	for i in 9:
		if inv.slots[i] != null and inv.slots[i][0] == "wall":
			inv.select(i)
	var spot := here + Vector2i.LEFT
	w.set_tile(spot, TileDefs.id_of("GRASS"))
	w.player.facing = Vector2i.LEFT
	c.secondary()
	_check(w.get_tile(spot) == w.T.WALL and inv.count("wall") == 0, "right click places the held piece")

	# punching built pieces gives them back (D-041). The wall above is still there.
	GameSettings.aim_help = 1
	c.mouse_aim = false
	w.player.position = w.ground.map_to_local(here)
	inv.select(7)
	_check(inv.held() == "", "an empty hand")
	w.player.facing = Vector2i.LEFT
	w._gathering.interact()
	_check(not w.effects.damage.has(spot), "F (use) never damages a wall")
	for i in 3:
		c.primary()
	var wood: int = inv.count("wood")
	_check(w.get_tile(spot) == w.T.WALL and w.effects.damage[spot]["hits"] == 3, "a wall survives 3 punches")
	c.primary()
	_check(w.get_tile(spot) == w.T.GRASS and inv.count("wood") == wood + 1, "the 4th breaks it and returns its wood")
	for id: String in w.building.HITS:
		if id == "bridge":
			continue   # tests/bridge_test.gd
		var back: Dictionary = load("res://hammer.gd").worth(id)   # built pieces come back as wood
		var raw: String = back.keys()[0]
		var had: int = inv.count(raw)
		w.set_tile(spot, TileDefs.id_of(w.building.PIECES[id]))
		for i in w.building.HITS[id]:
			w.player.facing = Vector2i.LEFT
			c.primary()
		_check(w.get_tile(spot) != TileDefs.id_of(w.building.PIECES[id]) and inv.count(raw) == had + int(back[raw]),
			"%s breaks by hand and comes back" % id)
		w.set_tile(spot, TileDefs.id_of("GRASS"))
	_check(w.building.PIECES.keys().all(func(id: String) -> bool: return w.building.hits_needed(id) >= 2), "every piece can be broken")

	# an axe is faster, and the aim stays on the wall you face, not a tree further off
	for i in inv.slots.size():
		if inv.slots[i] != null and inv.slots[i][0] == "axe":
			inv.select(i)
	w.set_tile(spot, w.T.WALL)
	w.set_tile(here + Vector2i(0, -2), forest)
	w.player.facing = Vector2i.LEFT
	_check(w.building.hits_needed("wall") < 4 and w.building.hits_needed("floor") >= 2, "an axe needs fewer hits")
	_check(c.target_cell() == spot, "help does not skip past a wall")
	w.set_tile(here + Vector2i(0, -2), TileDefs.id_of("GRASS"))

	state.storage[spot] = {"stone": 1}
	w.set_tile(spot, w.T.STORAGE)
	for i in 5:
		c.primary()
	_check(w.get_tile(spot) == w.T.STORAGE and not w.effects.damage.has(spot), "a full chest can't be broken")
	state.storage.erase(spot)
	w.set_tile(spot, w.T.WALL)
	w.effects.clear(spot)
	_check(not InputMap.has_action("pickup"), "X take back is gone")

	_check(TileDefs.names().all(func(n: String) -> bool: return load("res://creative_pictures.gd").tile(TileDefs.id_of(n)) != null),
		"every tile has a picture in the creative panel")

	_check(not w.hud._help_panel.visible, "controls start hidden")
	w.hud.toggle_help()
	_check(w.hud._help_panel.visible, "F1 shows them")

	# How to Play names the current keys
	var title = load("res://title_screen.gd").new()
	var how: String = title._info_text(title._how)
	_check(how.contains("Space: swing") and how.contains("or F: use") and how.contains("E inventory and close")
		and how.contains("F1 controls"), "How to Play lists the 1.4 controls")
	Keybinds.bind("interact", KEY_G)
	_check(title._info_text(title._how).contains("or G: use"), "How to Play follows rebound keys")
	Keybinds.reset()
	title.free()

	# default keys (D-039)
	_check(Keybinds.name_of("inventory") == "E" and Keybinds.name_of("interact") == "F"
		and Keybinds.name_of("eat") == Keybinds.NO_KEY and Keybinds.name_of("view_out") == "-" and Keybinds.name_of("view_in") == "+" and InputMap.action_get_events("eat").is_empty(),
		"E is the inventory, F uses, eating has no key")
	_key(KEY_E)
	_check(w.bag.is_open, "E opens the inventory")
	_key(KEY_E)
	_check(not w.bag.is_open and not w.player.locked, "E closes it")
	for screen: Array in [["crafting", KEY_C], ["the map", KEY_M], ["stats", KEY_TAB], ["pause", KEY_ESCAPE]]:
		_key(screen[1])
		await process_frame
		_key(KEY_E)
		await process_frame
		_check(not (w.craft_menu.is_open or w.minimap.full_open or w.stats_screen.is_open
			or w.pause_menu.is_open or w.bag.is_open or paused), "E closes %s" % screen[0])
	w.storage_menu.open_chest(spot)
	_key(KEY_E)
	_check(not w.storage_menu.is_open and not w.bag.is_open, "E closes a chest")
	inv.add("wood", 1)
	w.storage_menu.open_chest(spot)
	for i in inv.slots.size():
		if inv.slots[i] != null and inv.slots[i][0] == "wood":
			w.storage_menu.cursor = i
	var carried: int = inv.count("wood")
	var stack: int = inv.slots[w.storage_menu.cursor][1]
	_key(KEY_F)
	_check(inv.count("wood") == carried - 1, "F moves one into a chest")
	_key(KEY_F, true)
	_check(inv.count("wood") == carried - stack, "Shift+F moves the stack")
	w.storage_menu.take("wood", 999)
	w.storage_menu.set_open(false)
	for id in ["calling_stone", "portal", "anvil", "electric_door", "pressure_plate", "electric_rails", "shock_trap", "hopper", "auto_miner", "sawmill", "auto_furnace", "harvester", "electric_sprinkler", "water_wheel", "windmill", "burner", "solar_panel", "battery", "power_switch", "electric_lamp", "street_lamp", "guard_tower", "spike_trap", "sticky_trap", "trading_post", "boat_landing", "harbour", "market", "great_hall", "lighthouse"]:   # room in a full bag
		inv.remove(id, inv.count(id))
	inv.add("berries", 1)
	for i in inv.slots.size():
		if inv.slots[i] != null and inv.slots[i][0] == "berries":
			w.bag.click(i)
			w.bag.click(8)
	inv.select(8)
	w.stats.hunger = 50.0
	c.secondary()
	_check(inv.count("berries") == 0 and w.stats.hunger > 50.0, "right click eats")

	# keys saved by an older version
	_check(Keybinds.upgrade({"interact": KEY_E, "map": KEY_N}) == {"map": KEY_N}, "old Use key dropped, own keys kept")
	_check(Keybinds.upgrade({"move_up": KEY_E, "move_down": KEY_W, "interact": KEY_S}).is_empty(), "clashing old keys reset")

	var layout: Array = inv.layout()
	var hand: int = inv.selected
	_check(w._saver.save(), "saves")
	w.free()
	_check(state.load_game() == "", "loads")
	_check(state.inventory.layout() == layout and state.inventory.selected == hand, "layout and hand are kept")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(1 if _failed else 0)


func _key(code: int, shift: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.shift_pressed = shift
	event.pressed = true
	root.push_input(event)


func _open(world_seed: int) -> Node:
	var w = load("res://main.tscn").instantiate()
	w.world_seed = world_seed
	root.add_child(w)
	await process_frame
	await process_frame
	return w
