extends SceneTree
## Loot on the ground: dropping, picking up, merging, a full bag, saving.
## godot --headless --path . -s tests/drops_test.gd

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
	SaveSystem.base = "user://drops_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://drops_test_settings.cfg"
	Totals.path = "user://drops_test_totals.json"
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await _frames(5)
	var inv: Inventory = w.inventory
	var here: Vector2i = w.world_to_cell(w.player.position)
	for x in range(-4, 5):
		for y in range(-4, 5):
			w.set_tile(here + Vector2i(x, y), TileDefs.id_of("GRASS"))
	w.player.position = w.ground.map_to_local(here)
	var far: Vector2 = w.player.position + Vector2(48, 0)

	var wood: int = inv.count("wood")
	# loot lands 6 to 12 px away in any direction, so two throws can miss each other (A-36)
	w._gathering.give([{"item": "wood", "min": 3, "max": 3}], far)
	await _frames(20)
	_check(w.drops.list().size() == 1 and inv.count("wood") == wood, "loot out of reach stays on the ground")
	w.drops.list()[0].position = far
	w._gathering.give([{"item": "wood", "min": 2, "max": 2}], far)
	await _frames(40)
	_check(w.drops.list().size() == 1 and w.drops.list()[0].amount == 5, "same items merge")

	_check(w._saver.save(), "saving works with loot on the ground")
	w.free()
	var state = root.get_node("GameState")
	var error: String = state.load_game()
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await _frames(5)
	inv = w.inventory
	_check(error == "" and w.drops.list().size() == 1 and w.drops.list()[0].amount == 5, "loot is saved and loaded")
	far = w.drops.list()[0].position

	wood = inv.count("wood")
	w.player.position = far + Vector2(-12, 0)
	await _frames(30)
	_check(inv.count("wood") == wood + 5 and w.drops.list().is_empty(), "walking close picks it up")

	for i in Inventory.SIZE:
		inv.add("stone", Inventory.STACK)
	var stone: int = inv.count("stone")
	w.drops.spawn("fiber", 4, 0, w.player.position)
	await _frames(20)
	_check(w.drops.list().size() == 1 and inv.count("fiber") == 0, "a full bag leaves it lying")
	inv.remove("stone", stone)
	await _frames(20)
	_check(inv.count("fiber") == 4 and w.drops.list().is_empty(), "it is picked up once there is room")

	w.drops.spawn("wood", 1, 0, w.player.position + Vector2(48, 0)).age = 599.99
	w.drops.spawn("axe", 1, 0, w.player.position + Vector2(-48, 0)).age = 599.99
	await _frames(5)
	_check(w.drops.list().size() == 1 and w.drops.list()[0].id == "axe", "old materials despawn, gear stays")
	w.drops.list()[0].queue_free()

	var water: Vector2i = here + Vector2i(4, 0)
	w.set_tile(water, w.T.WATER)
	var drop = w.drops.spawn("wood", 1, 0, w.ground.map_to_local(water))
	_check(w.is_walkable(drop.position), "loot never lands in water")

	# stacking
	for d in w.drops.list():
		d.free()
	var spot: Vector2 = w.player.position + Vector2(-48, 0)
	w.drops.spawn("wood", 60, 0, spot)
	w.drops.spawn("wood", 60, 0, spot + Vector2(8, 0))
	await _frames(20)
	var amounts: Array = w.drops.list().map(func(d: Node) -> int: return d.amount)
	amounts.sort()
	_check(amounts == [21, 99], "nearby piles stack until one is full")
	for d in w.drops.list():
		d.free()
	w.drops.spawn("axe", 1, 0, spot)
	w.drops.spawn("axe", 1, 0, spot)
	await _frames(20)
	_check(w.drops.list().size() == 2, "gear doesn't stack")

	# the toss and the hover card
	for d in w.drops.list():
		d.free()
	var tossed = w.drops.spawn("wood", 7, 0, spot, false, w.player.position)
	_check(not tossed.landed(), "loot arcs to where it lands")
	await _frames(30)
	_check(tossed.landed() and w.drops.at_point(tossed.position + tossed.offset) == tossed,
		"pointing at a far pile finds it")
	w.drops.set_process(false)
	w.drops.hover(tossed, 0.0)
	w.drops.hover(tossed, 0.1)
	_check(w.drops._card == null, "no card straight away")
	w.drops.hover(tossed, 0.4)
	_check(w.drops._card.visible and w.drops._card_text.text.begins_with("Oak log x7"), "resting on it shows its details")
	w.drops.hover(null, 0.1)
	_check(not w.drops._card.visible, "moving away hides it")

	# dropping things yourself
	w.set_tile(water, TileDefs.id_of("GRASS"))
	for d in w.drops.list():
		d.free()
	w.player.position = w.ground.map_to_local(here)
	w.player.facing = Vector2i.RIGHT
	inv.take_from(0, Inventory.STACK)
	var had: int = inv.count("berries")
	inv.add("berries", 5)
	var slot := -1
	for i in Inventory.SIZE:
		if inv.slots[i] != null and inv.slots[i][0] == "berries":
			slot = i
	inv.move(slot, 0)
	inv.select(0)
	_key(KEY_Q)
	await _frames(2)
	_check(inv.count("berries") == had + 4 and w.drops.list().size() == 1, "Q drops one from your hand")
	w.player.position = w.drops.list()[0].position
	await _frames(30)
	_check(w.drops.list().size() == 1, "what you just dropped waits a second")
	await _frames(45)
	_check(w.drops.list().is_empty() and inv.count("berries") == had + 5, "then you can take it back")
	w.player.position = w.ground.map_to_local(here)
	_key(KEY_Q, true)
	await _frames(2)
	_check(inv.slots[0] == null and w.drops.list()[0].amount == had + 5, "Ctrl+Q drops the stack")

	inv.add("iron_boots", 1)
	inv.set_quality("iron_boots", 2)
	w.survival.wear("iron_boots")
	for i in Inventory.SIZE:
		if inv.slots[i] != null and inv.slots[i][0] == "iron_boots":
			slot = i
	w.bag.set_open(true)
	w.bag.click(slot)
	w.bag.throw_carried()
	w.bag.set_open(false)
	_check(inv.count("iron_boots") == 0 and not state.equipment.has("feet"), "dropping what you wear takes it off")
	_check(w.drops.list().any(func(d: Node) -> bool: return d.id == "iron_boots" and d.quality == 2),
		"dropped gear keeps its quality")

	# the chest screen
	state.equipment.clear()
	for i in Inventory.SIZE:
		inv.take_from(i, Inventory.STACK)
	var menu = w.storage_menu
	var chest: int = menu.CHEST
	inv.add("wood", 30)
	inv.add("iron_boots", 1)
	inv.set_quality("iron_boots", 2)
	w.survival.wear("iron_boots")
	var wood_at := 0
	var boots_at := 0
	for i in Inventory.SIZE:
		if inv.slots[i] != null and inv.slots[i][0] == "wood":
			wood_at = i
		elif inv.slots[i] != null:
			boots_at = i
	menu.open_chest(here)
	menu.click(wood_at, true)
	menu.click(chest + 5)
	_check(inv.count("wood") == 15 and menu.slots()[5] == ["wood", 15, 0], "right click splits into the chest")
	menu.click(chest + 5)
	menu.click(chest + 2)
	_check(menu.slots()[2] == ["wood", 15, 0] and menu.slots()[5] == null, "stacks move inside the chest")
	menu.click(boots_at)
	menu.click(chest + 2)
	_check(menu.slots()[2] == ["iron_boots", 1, 2] and inv.slots[boots_at] == ["wood", 15]
		and inv.count("wood") == 30, "different stacks swap")
	_check(not state.equipment.has("feet"), "storing what you wear takes it off")
	menu.click(chest + 2, false, true)
	_check(inv.count("iron_boots") == 1 and inv.quality("iron_boots") == 2 and not state.storage.has(here),
		"shift click brings it back with its quality")
	menu.send(wood_at, 99)
	menu.click(chest)
	menu.click(20)
	_check(inv.slots[20] != null and inv.slots[20][0] == "wood", "a chest stack goes to the slot you pick")
	var total: int = inv.count("wood") + int(menu.contents().get("wood", 0))
	_check(total == 30, "nothing is lost or copied")
	menu.send(20, 99)
	menu.click(chest)
	menu.throw_carried()
	_check(int(menu.contents().get("wood", 0)) + inv.count("wood") < 30
		and w.drops.list().any(func(d: Node) -> bool: return d.id == "wood"), "a chest stack can be dropped outside")

	# the chest buttons
	for i in Inventory.SIZE:
		inv.take_from(i, Inventory.STACK)
	state.storage.erase(here)
	inv.add("wood", 5)
	for i in Inventory.SIZE:
		if inv.slots[i] != null and i < Inventory.HOTBAR:
			inv.move(i, 0)
	inv.add("stone", 8)
	for i in range(1, Inventory.HOTBAR):
		if inv.slots[i] != null:
			inv.move(i, 20)
	menu.refresh()
	menu.deposit_all()
	_check(menu.contents() == {"stone": 8} and inv.count("wood") == 5, "deposit all leaves the hotbar")
	inv.add("stone", 3)
	inv.add("fiber", 2)
	inv.move(1, 9)
	inv.move(2, 10)
	menu.quick_stack()
	_check(menu.contents() == {"stone": 11} and inv.count("fiber") == 2, "stack stores only what the chest has")
	inv.add("stone", 1)
	state.storage[here][5] = ["axe", 1, 0]
	menu.restock()
	_check(inv.count("stone") == 12 and menu.contents() == {"axe": 1}, "restock takes only what you carry")
	menu.take_all()
	_check(inv.count("axe") == 1 and not state.storage.has(here), "take all empties the chest")
	state.storage[here] = ChestSlots.empty()
	state.storage[here][4] = ["wood", 3, 0]
	state.storage[here][8] = ["stone", 9, 0]
	state.storage[here][20] = ["wood", 4, 0]
	menu.sort_chest()
	_check(menu.slots()[0] == ["stone", 9, 0] and menu.slots()[1] == ["wood", 7, 0] and menu.slots()[2] == null,
		"sort by name merges stacks")
	menu.sort_chest()
	menu.sort_chest()
	_check(menu.slots()[0][0] == "stone" and menu.contents() == {"stone": 9, "wood": 7}, "sort by amount, nothing lost")
	var carried: Dictionary = inv.all().duplicate()
	var hotbar: Array = inv.slots.slice(0, Inventory.HOTBAR).duplicate(true)
	menu.sort_pack()
	_check(inv.all() == carried and inv.slots.slice(0, Inventory.HOTBAR) == hotbar, "sorting the backpack keeps everything")

	menu._tools.toggle_search()
	menu._tools.search.text = "woo"
	menu._dim()
	_check(menu._chest_buttons[0].modulate.a < 1.0 and menu._chest_buttons[1].modulate.a == 1.0,
		"search fades what doesn't match")
	menu._tools.search.text = ""
	_type(KEY_E, "e")
	_type(KEY_Q, "q")
	await _frames(2)
	_check(menu.is_open and menu._tools.search.text == "eq", "E and Q are letters while searching")
	_type(KEY_ESCAPE, "")
	await _frames(2)
	_check(menu.is_open and not menu._tools.search.has_focus() and not w.pause_menu.is_open, "Esc leaves the search box")
	_type(KEY_ESCAPE, "")
	await _frames(2)
	_check(not menu.is_open, "Esc again closes the chest")

	# hotkeys, shift click to wear, filter and tooltips
	for i in Inventory.SIZE:
		inv.take_from(i, Inventory.STACK)
	state.equipment.clear()
	state.storage.erase(here)
	var bag = w.bag
	inv.add("wood", 6)
	inv.add("iron_boots", 1)
	bag.set_open(true)
	bag.hotkey(0, 4)
	_check(inv.slots[4] != null and inv.slots[4][0] == "wood" and inv.slots[0] == null, "a number key moves to that slot")
	bag.hotkey(1, 4)
	_check(inv.slots[4][0] == "iron_boots" and inv.slots[1][0] == "wood", "and swaps what was there")
	bag.hotkey(20, 4)
	_check(inv.slots[20][0] == "iron_boots" and inv.slots[4] == null, "over an empty slot it brings the hotbar item")
	bag.click(20, false, true)
	_check(state.equipment.get("feet", "") == "iron_boots", "shift click wears armour")
	bag.click(20, false, true)
	_check(not state.equipment.has("feet") and inv.count("iron_boots") == 1, "and takes it off again")
	bag._tools.next_filter()
	bag._tools.next_filter()
	_check(bag._buttons[1].modulate.a < 1.0 and bag._buttons[20].modulate.a == 1.0, "the filter shows armour only")
	await _frames(2)
	await process_frame
	await process_frame
	_check(bag._model.texture != null, "the character shows in the inventory")
	bag.set_open(false)
	menu.open_chest(here)
	_check(menu._tools.category == 0, "filters reset when a screen opens")
	menu.put("wood", 6)
	menu._hover = chest
	var press := InputEventKey.new()
	press.physical_keycode = KEY_3
	press.pressed = true
	root.push_input(press)
	_check(inv.slots[2] != null and inv.slots[2][0] == "wood" and not state.storage.has(here),
		"a number key over a chest item brings it to the hotbar")
	_check(menu.describe(2).begins_with("Oak log"), "slots have a tooltip")
	menu._tools.tip.visible = false
	menu._tools._pointed = menu._tools._search_button
	menu._tools.update_tip("", Vector2.ZERO, Vector2(480, 270), 0.1)
	_check(not menu._tools.tip.visible, "a button's name waits")
	menu._tools.update_tip("", Vector2.ZERO, Vector2(480, 270), 0.5)
	_check(menu._tools.tip.visible and menu._tools._tip_text.text == "Search", "then shows")
	menu.set_open(false)

	state.equipment.clear()
	GameSettings.keys = {"map": KEY_Q}
	_check(Keybinds.name_of("drop") == Keybinds.NO_KEY and Keybinds.upgrade({"map": KEY_Q}) == {"map": KEY_Q},
		"a key already on Q is left alone")
	GameSettings.keys = {}

	SaveSystem.delete()
	print("RESULT: ", "PASS" if _failed == 0 else "FAIL (%d)" % _failed)
	quit(1 if _failed > 0 else 0)


func _key(code: Key, ctrl: bool = false) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.ctrl_pressed = ctrl
		event.pressed = down
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _type(code: Key, letter: String) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.unicode = letter.unicode_at(0) if letter != "" else 0
		event.pressed = down
		root.push_input(event)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
