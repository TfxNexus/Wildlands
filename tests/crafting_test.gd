extends SceneTree
## The crafting window, used with a real mouse and keyboard, and what it crafts.
##   godot --headless --path . -s tests/crafting_test.gd

var w: Node2D
var menu: CanvasLayer  # not typed: a test script can not name what uses GameState
var inv: Inventory
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Drops.instant = true
	SaveSystem.base = "user://test_craft_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_craft.cfg"
	Totals.path = "user://test_craft_totals.json"
	root.size = Vector2i(1280, 720)
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.spawner.set_process(false)
	w.animals.set_process(false)
	menu = w.craft_menu
	inv = w.inventory

	print("Tabs")
	_check(Crafting.tabs().size() == 9 and Crafting.listed().filter(func(r: Dictionary) -> bool: return r["id"] in ["salve", "gel_salve", "clay_salve"]).size() == 1,
		"nine tabs, and what can be made in several ways is listed once")
	for case: Array in [["waterskin", "Tools"], ["salve", "Food"], ["rope", "Materials"], ["iron_ingot", "Materials"], ["stepping_stones", "Build"], ["raft", "Special"]]:
		_check(_recipe(case[0])["tab"] == case[1], "%s is under %s" % case)
	_check(Crafting.recipes().all(func(r: Dictionary) -> bool: return r["inputs"].size() <= w.craft_menu._details.ROWS), "no recipe has more ingredients than fit")
	_only({"wood": 30, "birch_log": 4, "stone": 9, "fiber": 9})
	_key(KEY_C)
	await _frames()
	_check(menu.is_open and menu._cards.size() == Crafting.listed().size(), "C opens it on every recipe")
	_check(menu._cards.all(func(c: Dictionary) -> bool: return c["name"].visible and c["name"].text != ""), "each with its name")
	var states: Array = menu._cards.map(func(c: Dictionary) -> int: return c["state"])
	var sorted := states.duplicate()
	sorted.sort()
	_check(states == sorted and states[0] == 0 and states.has(2), "what you can make comes first, what is missing something last")
	_check(menu._tab_row.get_child(0).get_child(0).get_child(2).text == str(states.count(0)), "the number on All says how many you can make (%d)" % states.count(0))
	menu.show_names(false)
	await _frames()
	_check(menu._cards.size() == Crafting.listed().filter(func(r: Dictionary) -> bool: return r["tab"] != "Meals").size(), "with pictures only it shows every recipe at once, but the meals")
	_check(menu._list.get_combined_minimum_size().y <= menu._scroll.custom_minimum_size.y, "all of them without scrolling (%s)" % menu._list.get_combined_minimum_size())
	menu.show_names(true)
	_check(not w.hud._held.visible, "the line about what you hold is out of the way")
	for tab in menu._tabs.size():
		await _click(menu._tab_row.get_child(tab))
		var wanted := Crafting.listed().filter(func(r: Dictionary) -> bool: return tab == 0 or r["tab"] == menu._tabs[tab]).size()
		_check(menu._cards.size() == wanted, "a click on %s shows its %d" % [menu._tabs[tab], wanted])
	_key(KEY_1)
	await _frames()
	_check(menu._tab == 0 and inv.selected == 0, "1 goes to All, not to the hotbar")

	print("Size")
	var panel: Control = menu._scroll.get_parent().get_parent().get_parent().get_parent()
	var biggest := Vector2.ZERO
	GameSettings.interface_size = 2
	root.size = Vector2i(960, 540)
	await _frames()
	_check(menu._root.size.y == 270, "in the smallest view")
	for recipe in Crafting.listed():
		menu.choose(recipe)
		for way in Crafting.ways(recipe).size():
			menu._details._step_way(1)
			await process_frame
			if panel.get_combined_minimum_size().y > 270:
				print("    ", recipe["id"], " ", panel.get_combined_minimum_size().y, " ", menu._details._hint.text)
			biggest = biggest.max(panel.get_combined_minimum_size())
	_check(biggest.x <= 480 and biggest.y <= 270, "every recipe fits the smallest view (%s)" % biggest)
	GameSettings.interface_size = 1
	root.size = Vector2i(1280, 720)
	await _frames()

	print("Mouse")
	await _click(_card("pickaxe"))
	_check(menu._chosen["id"] == "pickaxe" and inv.count("pickaxe") == 0, "one click only shows it")
	await _click(menu._details._craft)
	_check(inv.count("pickaxe") == 1, "the button makes it")
	inv.add("pickaxe", 3)
	await _frames()
	_check(menu._details._craft.disabled and menu._details._craft.text == "You have 4", "and four are enough")
	inv.remove("pickaxe", 3)
	await _frames()
	await _click(_card("arrow"), true)
	_check(inv.count("arrow") == 8, "two clicks make it (%d)" % inv.count("arrow"))
	await _click(menu._details._max)
	_check(menu._details._times == Crafting.most(_recipe("arrow"), inv) and menu._details._times > 1, "Max is as many as you can (%d)" % menu._details._times)
	await _click(menu._details._less)
	var many: int = menu._details._times
	var before := inv.count("arrow")
	await _click(menu._details._craft)
	_check(inv.count("arrow") >= before + many * 5, "and all are made at once")
	_check(w.player.locked, "the player stays put meanwhile")

	print("Which kind")
	_only({"wood": 10, "birch_log": 10, "pine_log": 10, "coal": 1, "gel": 5})
	_only({"clay_block": 10, "white_clay_block": 10, "wood": 2})
	menu.choose(_recipe("bricks"))
	await _frames()
	var first := Crafting.output_id(_recipe("bricks"), inv)
	await _click(menu._details._rows[0]["right"])
	var second := Crafting.output_id(_recipe("bricks"), inv)
	_check(first != second and inv.count(Crafting.raw_for(_recipe("bricks"), inv)) == 10, "the arrow goes to another clay you have (%s, %s)" % [first, second])
	_check(_card_of("bricks")["name"].text == ItemDefs.display_name(second), "and so does the list")
	await _click(menu._details._rows[0]["left"])
	_check(Crafting.output_id(_recipe("bricks"), inv) == first, "and back")
	_only({"wood": 10, "birch_log": 10, "pine_log": 10, "coal": 1, "gel": 5})
	menu.choose(_recipe("wood_sword"))
	await _frames()
	_check(menu._details._rows[0]["name"].text == "Any wood", "a sword takes any wood")
	_key(KEY_Q)
	_key(KEY_Q)
	await _frames()
	var pick := Crafting.pick_of(_recipe("wood_sword"), "wood")
	await _click(menu._details._craft)
	_check(pick != "" and inv.count(pick) == 5 and inv.count("wood_sword") == 1, "Q picks a kind, and only that is used (%s)" % pick)
	menu.choose(_recipe("torch"))
	while Crafting.pick_of(_recipe("torch"), "coal") != "gel":
		Crafting.step_kind(_recipe("torch"), "coal", inv)
	_check(Crafting.craft(_recipe("torch"), inv) and inv.count("gel") == 4 and inv.count("coal") == 1, "a torch takes slime when you say so")
	_only({"wood": 10})
	Crafting.picked = {"wood": "marble_chunk", "torch:coal": "gel"}
	menu.set_open(false)
	menu.set_open(true)
	_check(Crafting.picked.is_empty(), "picks you ran out of are forgotten")
	_only({"herb": 1, "gel": 3})
	menu.choose(_recipe("salve"))
	_check(menu._details._way == 1 and Crafting.can_craft(menu._details._recipe(), inv), "the way you can use comes first")
	_only({"boar_meat": 2, "goat_meat": 3})
	var meat := _recipe("cooked_meat")
	var kinds := {}
	for i in 2:
		kinds[Crafting.output_id(meat, inv)] = true
		Crafting.step_kind(meat, "meat", inv)
	_check(kinds.size() == 2, "you can pick which meat to cook")
	Crafting.picked.clear()

	print("Finding")
	_only({"wood": 10, "ore": 2})
	menu._search.grab_focus()
	menu._search.edit()
	for key in [KEY_R, KEY_O, KEY_P, KEY_E]:
		_key(key, char(key + 32))
	await _frames()
	_check(menu.is_open and menu._search.text == "rope" and menu._cards.any(func(c: Dictionary) -> bool: return c["recipe"]["id"] == "bow"), "typing finds what is made of rope too")
	menu._search.text = "zzz"
	menu._on_typed("zzz")
	_check(menu._cards.is_empty(), "nonsense finds nothing")
	menu.show_tab(0)
	var anvil: Control = menu._place_row.get_child(menu.PLACES.find("anvil") - 1)
	await _click(anvil)
	_check(menu._cards.size() > 0 and menu._cards.all(func(c: Dictionary) -> bool: return c["recipe"].get("near", "") == "anvil"), "a click on the anvil shows what is made there")
	await _click(anvil)
	_check(menu._cards.size() == Crafting.listed().size(), "and a second click shows everything again")
	menu.choose(_recipe("iron_sword"))
	await _frames()
	await _click(menu._details._rows[1]["button"])
	_check(menu._chosen["id"] == "iron_ingot", "a click on an ingredient shows how to make that")
	await _frames()
	_check(menu._details._craft.text == "No furnace" and menu._details._craft.disabled, "it says a furnace is missing")
	_check(menu._details._hint.text.contains("furnace"), "and what to do about it: %s" % menu._details._hint.text)
	_check(menu._back.visible and menu._back.text == "Back to iron sword", "there is a way back")
	await _click(menu._back)
	_check(menu._chosen["id"] == "iron_sword" and not menu._back.visible, "which leads to the sword")
	_check(menu._details._hint.text.begins_with("You need "), "it says what is missing first: %s" % menu._details._hint.text)
	menu.choose(_recipe("iron_ingot"))
	w.set_tile(w.world_to_cell(w.player.position) + Vector2i.RIGHT, TileDefs.id_of("FURNACE"))
	await _frames()
	_check(not menu._details._craft.disabled, "and notices one")

	print("Where things come from")
	var unknown := {}
	for recipe in Crafting.recipes():
		for id: String in recipe["inputs"]:
			for kind: String in Crafting.takes(recipe, id):
				if Sources.recipe_for(kind).is_empty() and Sources.where(kind) == "":
					unknown[kind] = true
	_check(unknown.is_empty(), "every ingredient you can't make says where to find it (%s)" % ", ".join(unknown.keys()))

	print("Pin")
	_only({"wood": 1, "stone": 1})
	menu.choose(_recipe("stone_sword"))
	await _frames()
	await _click(menu._details._pin)
	var state := root.get_node("GameState")
	_check(state.pinned == "stone_sword", "the pin keeps a recipe")
	state.save_game()
	_check(SaveSystem.read()["data"].get("pinned", "") == "stone_sword", "also in the save")
	menu.set_open(false)
	await _frames()
	var note: Control = w.hud.find_children("*", "PanelContainer", true, false).filter(func(c: Node) -> bool: return c.get_script() == load("res://pinned_recipe.gd"))[0]
	_check(note.visible and not note._complete and note._lines.get_child_count() == 1 + _recipe("stone_sword")["inputs"].size(), "and what it needs is on the screen")
	_only({"wood": 50, "stone": 50, "fiber": 50, "rope": 20})
	_check(note._complete, "it notices when you have everything")
	menu.set_open(true)
	menu.choose(_recipe("stone_sword"))
	await _click(menu._details._pin)
	_check(state.pinned == "" and not note.visible, "a second click takes it off")

	print("Keys")
	menu.show_tab(0)
	menu.choose(_recipe("pickaxe"))
	await _frames()
	_key(KEY_S)
	await _frames()
	var wide: int = menu._cards[0]["button"].get_parent().columns
	_check(menu._chosen == menu._cards[wide]["recipe"], "S goes down")
	_key(KEY_D)
	await _frames()
	_check(menu._chosen == menu._cards[wide + 1]["recipe"], "D goes right")
	await _click(menu._root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool:
		return b.has_meta("about") and (b.get_meta("about") as Callable).call() == "Close")[0])
	_check(not menu.is_open and not w.player.locked and w.hud._held.visible == (inv.held() != ""), "the cross closes it")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _recipe(id: String) -> Dictionary:
	return Crafting.recipes().filter(func(r: Dictionary) -> bool: return r["id"] == id)[0]


func _card_of(id: String) -> Dictionary:
	return menu._cards.filter(func(c: Dictionary) -> bool: return c["recipe"]["id"] == id)[0]


func _card(id: String) -> Control:
	return _card_of(id)["button"]


func _only(items: Dictionary) -> void:
	for id: String in inv.all().keys():
		inv.remove(id, inv.count(id))
	for id: String in items:
		inv.add(id, items[id])


func _frames() -> void:
	for i in 3:
		await process_frame


func _key(code: Key, letter: String = "") -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.unicode = letter.unicode_at(0) if letter != "" else 0
		event.pressed = down
		root.push_input(event)


func _click(on: Control, twice: bool = false) -> void:
	await _frames()
	var at := on.get_global_transform_with_canvas() * (on.size / 2.0)
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	for i in 2 if twice else 1:
		for down in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = at
			event.global_position = at
			event.pressed = down
			event.double_click = down and i == 1
			root.push_input(event, true)
	await _frames()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
