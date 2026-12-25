extends SceneTree
## Hotbar, inventory screen, holding tools, smart aim, block breaking and the HUD.
## godot --headless --path . -s tests/controls_test.gd

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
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
	w.player.facing = Vector2i.LEFT
	_check(c.smart and c.target_cell() == tree or TileDefs.harvest(w.get_tile(c.target_cell())).get("sound") == "chop",
		"smart aim locks on to a tree behind you")
	var target: Vector2i = c.target_cell()
	c.primary()
	_check(w.effects.damage[target]["hits"] == 1 and w.get_tile(target) == forest, "one hit cracks it")
	c.primary()
	c.primary()
	_check(w.get_tile(target) != forest and not w.effects.damage.has(target), "third hit fells it")

	# a rock needs the pickaxe in your hand
	var rock := here + Vector2i.DOWN
	w.set_tile(rock, TileDefs.id_of("ROCK"))
	inv.add("pickaxe", 1)
	inv.select(0)
	c.smart = false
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

	for name: String in w.creative_menu.BRUSHES:
		TileDefs.id_of(name)
	_check(w.creative_menu.BRUSHES.all(func(n: String) -> bool: return TileDefs._ids.has(n)),
		"every creative brush is a real tile")

	_check(w.hud._help.text == Hud.HELP_HINT, "controls start hidden")
	w.hud.toggle_help()
	_check(w.hud._help.text == Hud.HELP, "F1 shows them")

	var layout: Array = inv.layout()
	var hand: int = inv.selected
	_check(w._saver.save(), "saves")
	w.free()
	_check(state.load_game() == "", "loads")
	_check(state.inventory.layout() == layout and state.inventory.selected == hand, "layout and hand are kept")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(1 if _failed else 0)


func _key(code: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)


func _open(world_seed: int) -> Node:
	var w = load("res://main.tscn").instantiate()
	w.world_seed = world_seed
	root.add_child(w)
	await process_frame
	await process_frame
	return w
