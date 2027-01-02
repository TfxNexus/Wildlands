extends SceneTree
## The creative workshop (2.4): the lists come from the data, building with undo, blueprints,
## flying, the world and creature controls, and the test rooms.
## godot --headless --path . -s tests/workshop_test.gd

const N := WorldData.NOTHING

var _failed := 0
var w: Node
var c: Node
var t: Node
var home: Vector2i


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
	SaveSystem.base = "user://workshop_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://workshop_test_settings.cfg"
	Totals.path = "user://workshop_test_totals.json"
	Blueprint.folder = "user://workshop_test_blueprints"
	GameSettings.favourites = []
	root.get_node("GameState").setup_creative = true
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	w.spawner.set_process(false)
	w.animals.set_process(false)
	w.water_life.set_process(false)
	c = w.creative
	t = c.tools
	c.clear_enemies()
	home = w.world_to_cell(w.player.position) + Vector2i(0, -20)
	for cell in t.filled(Rect2i(home - Vector2i(16, 12), Vector2i(33, 25))):
		w.set_place(cell, [w.T.GRASS, N, N])
	_lists()
	_drawing()
	_layers()
	_copying()
	_blueprints()
	await _real_mouse()
	await _flying()
	await _world_and_life()
	_rooms()
	_check(w._saver.save(), "and it all saves")
	for file in DirAccess.get_files_at(Blueprint.folder):
		DirAccess.remove_absolute(Blueprint.folder.path_join(file))
	DirAccess.remove_absolute(Blueprint.folder)
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(1 if _failed else 0)


## Every id in the data files has its picture in the panel (A-27).
func _lists() -> void:
	print("Lists")
	var menu = w.creative_menu
	menu.set_open(true)
	var keys := func(tab: String) -> Array:
		menu._tab = menu.TABS.find(tab)
		menu._kind = 0
		menu._build()
		for entry in menu._cards:
			if tab != "Try out" and entry["card"].get_child(0).texture == null:
				_check(false, "%s has a picture" % entry["key"])
			if menu.KINDS.has(tab):
				_check(entry["kind"] in menu._kinds(), "%s is under a filter" % entry["key"]) if not entry["kind"] in menu._kinds() else null
		return menu._cards.filter(func(e: Dictionary) -> bool: return not e.has("heading")).map(func(e: Dictionary) -> String: return e["key"])
	var ids := func(path: String, prefix: String, key: String = "id") -> Array:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		return (data["items"] if data is Dictionary else data).map(func(e: Dictionary) -> String: return prefix + String(e[key]))
	var missing := func(wanted: Array, shown: Array) -> Array: return wanted.filter(func(k: String) -> bool: return not k in shown)
	_check(missing.call(ids.call("res://data/items.json", "item:"), keys.call("Items")).is_empty(), "every item is listed")
	_check(missing.call(ids.call("res://data/tiles.json", "tile:", "name").filter(func(k: String) -> bool: return not TileDefs.get_def(TileDefs.id_of(k.trim_prefix("tile:"))).get("hidden", false)), keys.call("Build")).is_empty(), "every tile is listed")
	var alive: Array = keys.call("Creatures")
	for file in ["creatures", "water_creatures", "bosses"]:
		_check(missing.call(ids.call("res://data/%s.json" % file, "life:"), alive).is_empty(), "every one of %s is listed" % file)
	_check(Families.ids().all(func(id: String) -> bool: return "life:" + id in alive), "and every enemy family")
	var go: Array = keys.call("Travel")
	_check(["biome:forest", "biome:swamp", "site:chest", "site:mine", "site:grotto"].all(func(k: String) -> bool: return k in go),
		"forest, swamp, chests, mines and grottos can be found")
	var tries: Array = keys.call("Try out")
	_check(tries.size() > 40 and not tries.any(func(k: String) -> bool: return tries.count(k) > 1), "%d things to try, each with a name of its own" % tries.size())
	_check(menu._tries.all().all(func(one: Dictionary) -> bool: return one["about"] != "" and one["kind"] in menu._kinds()), "all explained, and in a group")
	menu.set_open(false)
	menu.set_open(true)
	_check(menu.about("Travel").contains("(M)"), "the key for the map is in the explanation")
	keys.call("Items")
	menu._use("item:rope", func() -> void: pass)
	menu._kind = 2
	menu._filter()
	_check(menu._cards.filter(func(e: Dictionary) -> bool: return e["card"].visible).map(func(e: Dictionary) -> String: return e["key"]) == ["item:rope"], "what you used is under Recent")
	w.creative.pace = 6.0
	w.creative.season = "winter"
	w.creative.back_to_normal()
	_check(w.clock.pace == 1.0 and w.seasons.forced == "", "one button puts the world back to normal")
	w.inventory.add("rope", 3)
	menu._ask("bag", w.creative.empty_bag)
	_check(w.inventory.count("rope") > 0, "emptying the bag asks first")
	menu._ask("bag", w.creative.empty_bag)
	_check(w.inventory.all().is_empty(), "and then does it")
	keys.call("Build")
	menu.star_it("tile:WALL")
	menu._kind = 1
	menu._filter()
	_check(menu._cards.filter(func(e: Dictionary) -> bool: return e["card"].visible).size() == 1, "a starred tile is under Starred")
	_check(not menu.star_it("tile:WALL"), "and the star comes off again")
	menu.set_open(false)


func _drag(from: Vector2i, to: Vector2i, button: int = MOUSE_BUTTON_LEFT) -> void:
	t.press(button, from)
	t.drag(to)
	t.release(to)


func _count(tile: String, area: Rect2i) -> int:
	return t.filled(area).filter(func(cell: Vector2i) -> bool: return w.get_tile(cell) == TileDefs.id_of(tile)).size()


func _drawing() -> void:
	print("Drawing")
	var around := Rect2i(home - Vector2i(16, 12), Vector2i(33, 25))
	t.hold("COBBLES")
	_check(t.active and t.tool == "brush", "picking a tile starts the brush")
	_drag(home, home + Vector2i(6, 0))
	_check(_count("COBBLES", around) == 7, "a quick stroke leaves no gaps")
	t.next_size()
	_drag(home, home)
	_check(_count("COBBLES", around) == 7 + 7, "a brush of 3 by 3")
	t.undo()
	t.undo()
	_check(_count("COBBLES", around) == 0 and w.data.places.get(home, [0, N, N])[1] == N, "two steps back")
	t.redo()
	_check(_count("COBBLES", around) == 7, "one forward")
	t.undo()
	t.size = 0
	t.choose("line")
	_drag(home, home + Vector2i(5, 3))
	_check(_count("COBBLES", around) == 9, "a line has no diagonal gaps")
	t.undo()
	t.hold("WALL")
	t.choose("frame")
	_drag(home + Vector2i(4, 4), home)
	_check(_count("WALL", around) == 16, "a frame, dragged backwards")
	t.choose("fill")
	t.hold("FLOOR")
	_check(t.tool == "fill", "another tile keeps the tool")
	t.press(MOUSE_BUTTON_LEFT, home + Vector2i(2, 2))
	_check(_count("FLOOR", around) == 9, "fill stops at the walls")
	t.hold("STORAGE")
	t.choose("replace")
	t.selection = Rect2i(home, Vector2i(5, 2))
	t.press(MOUSE_BUTTON_LEFT, home + Vector2i(1, 1))
	_check(_count("STORAGE", around) == 3 and w.data.cover(home + Vector2i(1, 1)) == w.T.FLOOR, "replace, only in the selection")
	t.selection = t.NONE
	t.press(MOUSE_BUTTON_MIDDLE, home)
	_check(c.brush == "WALL", "the middle button picks a tile")
	t.choose("box")
	_drag(home + Vector2i(8, 0), home + Vector2i(10, 1))
	_check(_count("WALL", Rect2i(home + Vector2i(8, 0), Vector2i(3, 2))) == 6, "a box")
	while t.can_undo():
		t.undo()
	_check(_count("GRASS", around) == around.get_area(), "everything undone")
	for i in 60:
		t.hold("DIRT" if i % 2 == 0 else "CLAY")
		_drag(home, home)
	_check(t._undo.size() == 50, "50 steps are kept")
	while t.can_undo():
		t.undo()
	w.set_place(home, [w.T.GRASS, N, N])
	t._redo.clear()


func _layers() -> void:
	print("Layers")
	var state = root.get_node("GameState")
	w.set_place(home, [w.T.GRASS, w.T.FLOOR, w.T.STORAGE])
	state.storage[home] = [{"id": "wood", "count": 5}]
	_drag(home, home, MOUSE_BUTTON_RIGHT)
	_check(w.get_tile(home) == w.T.FLOOR and not state.storage.has(home), "the right button takes the chest, not the floor")
	t.undo()
	_check(w.get_tile(home) == w.T.STORAGE and state.storage[home][0]["count"] == 5, "undo brings it back with what was in it")
	t.layer = 2
	_drag(home, home, MOUSE_BUTTON_RIGHT)
	_check(w.data.at(home) == [w.T.GRASS, N, w.T.STORAGE], "or only the floor below it")
	t.undo()
	t.layer = 0
	t.reset([home] as Array[Vector2i])
	_check(w.get_tile(home) == w.original_tile(home) and not w.data.places.has(home), "reset: as the world was made")
	t.undo()
	_check(w.get_tile(home) == w.T.STORAGE, "and undone")
	w.set_place(home, [w.T.GRASS, N, N])
	state.storage.erase(home)
	var mine: Vector2i = w.world_to_cell(w.player.position)
	var under: int = w.get_tile(mine)
	t.hold("WALL")
	_drag(mine, mine)
	_check(w.get_tile(mine) == under, "no wall on top of yourself")


func _copying() -> void:
	print("Copying")
	w.set_place(home, [w.T.DIRT, w.T.FLOOR, w.T.BED])
	w.set_place(home + Vector2i(2, 0), [w.T.GRASS, N, w.T.TORCH])
	t.choose("select")
	_drag(home, home + Vector2i(2, 1))
	_check(t.selection == Rect2i(home, Vector2i(3, 2)) and t.copy() and t.tool == "paste", "select and copy")
	var to := home + Vector2i(8, 0)
	t.press(MOUSE_BUTTON_LEFT, to)
	var corner: Vector2i = to - Vector2i(1, 1)
	_check(w.data.at(corner) == [w.T.DIRT, w.T.FLOOR, w.T.BED] and w.get_tile(corner + Vector2i(2, 0)) == w.T.TORCH, "paste, all three layers")
	t.undo()
	t.turn()
	_check(t.clipboard.size == Vector2i(2, 3) and t.clipboard.cells[Vector2i(1, 0)][2] == w.T.BED, "a quarter turn")
	t.mirror()
	_check(t.clipboard.cells[Vector2i(0, 0)][2] == w.T.BED, "mirrored")
	t.layer = 3
	t.press(MOUSE_BUTTON_LEFT, to)
	_check(w.data.at(to - Vector2i(1, 1)) == [w.T.GRASS, N, w.T.BED], "only the things")
	t.undo()
	t.layer = 0


func _blueprints() -> void:
	print("Blueprints")
	var plan := Blueprint.copy(w, Rect2i(home, Vector2i(3, 2)))
	_check(plan.save(" My: bed / torch ") and Blueprint.exists("My: bed / torch"), "saved, whatever the name")
	var text := FileAccess.get_file_as_string(Blueprint._path(plan.title))
	_check("\"BED\"" in text and not ("\"%d\"" % w.T.BED) in text, "with names, not ids")
	var back := Blueprint.own()
	_check(back.size() == 1 and back[0].cells == plan.cells and back[0].size == plan.size and back[0].title == plan.title, "and read back the same")
	Blueprint.remove(plan.title)
	_check(Blueprint.own().is_empty(), "deleted")
	var bad := FileAccess.open(Blueprint.folder.path_join("bad.json"), FileAccess.WRITE)
	bad.store_string("{\"size\": [4")
	bad.close()
	_check(Blueprint.own().is_empty() and Blueprint.from_dict({"size": [900, 1], "levels": [{}]}) == null
		and Blueprint.from_dict({"size": ["a", 1], "levels": [{}]}) == null, "broken files are skipped")
	var odd := Blueprint.from_dict({"size": [1, 1], "levels": [{"ground": ["NO_SUCH"], "object": ["GRASS"], "cover": ["FLOOR"]}]})
	_check(odd.cells[Vector2i.ZERO] == [N, w.T.FLOOR, N], "unknown and misplaced tiles too")
	var names := {}
	for entry: Dictionary in ItemDefs.load_json(Blueprint.READY):
		names[entry["name"]] = true
		_check(Blueprint.from_dict(entry) != null and JSON.stringify(Blueprint.from_dict(entry).to_dict()["levels"][0]["object"]) == JSON.stringify(entry["levels"][0]["object"]),
			"ready-made: %s" % entry["name"])
	# "done when": a small village, by hand, without placing tiles one by one
	var plans := {}
	for ready_plan in Blueprint.ready_made():
		plans[ready_plan.title] = ready_plan
	var clicks := 0
	for place: Array in [["Village square", Vector2i(0, 0)], ["Cabin", Vector2i(-11, -4)], ["Brick house", Vector2i(11, -4)], ["Garden", Vector2i(0, 9)]]:
		t.hold_blueprint(plans[place[0]])
		t.press(MOUSE_BUTTON_LEFT, home + place[1])
		clicks += 1
	_check(_count("DOOR", Rect2i(home - Vector2i(16, 12), Vector2i(33, 25))) == 1 and w.get_tile(home) == w.T.WATER and clicks == 4, "a village in four clicks")
	t.stop()


func _real_mouse() -> void:
	print("Mouse and keys")
	var at := root.get_visible_rect().size / 2.0 + Vector2(60, 40)
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	t.hold("COBBLES")
	await process_frame
	var cell: Vector2i = w.world_to_cell(w.get_global_mouse_position())
	var was: int = w.get_tile(cell)
	var click := InputEventMouseButton.new()
	click.position = at
	click.global_position = at
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	await process_frame
	_check(w.get_tile(cell) == w.T.COBBLES and not w.controls._holding, "a click builds, and your hands stay still")
	var key := InputEventKey.new()
	key.keycode = KEY_Z
	key.physical_keycode = KEY_Z
	key.ctrl_pressed = true
	key.pressed = true
	var help := GameSettings.aim_help
	root.push_input(key, true)
	await process_frame
	_check(w.get_tile(cell) == was and GameSettings.aim_help == help, "Ctrl+Z undoes, and nothing else")
	var out := InputEventAction.new()
	out.action = "ui_cancel"
	out.pressed = true
	root.push_input(out, true)
	_check(not t.active and not w.pause_menu.is_open, "Esc stops building before it pauses")


func _flying() -> void:
	print("Flying")
	var jump := InputEventKey.new()
	jump.physical_keycode = KEY_SPACE
	jump.pressed = true
	c._unhandled_input(jump)
	_check(not c.noclip, "one press doesn't fly")
	c._unhandled_input(jump)
	_check(c.noclip and w.player.noclip, "twice does")
	w.player.position = w.ground.map_to_local(home)  # over the pond
	c._unhandled_input(jump)
	c._unhandled_input(jump)
	_check(not w.player.noclip and w.can_move_to(w.player.position), "landing over water puts you ashore")
	c.roam(true)
	var stood: Vector2 = w.player.position
	Input.action_press("move_right")
	for i in 20:
		await physics_frame
	Input.action_release("move_right")
	_check(c.away.x > 0.0 and w.player.position == stood, "the free camera moves, you don't")
	c.roam(false)
	_check(c.away == Vector2.ZERO and not w.player.rooted, "and comes back")
	c.change_level(true)
	_check(Levels.is_cave(w.world_to_cell(w.player.position)), "a level down")
	c.change_level(false)
	_check(not Levels.is_cave(w.world_to_cell(w.player.position)), "and up")


func _world_and_life() -> void:
	print("World and life")
	c.pace = 0.0
	c.apply()
	var now: float = w.clock.time
	w.clock._process(5.0)
	_check(w.clock.time == now, "time stopped")
	c.pace = 6.0
	c.apply()
	w.clock._process(1.0)
	_check(is_equal_approx(w.clock.time, now + 6.0 / DayNight.DAY_SECONDS), "or six times as fast")
	c.pace = 1.0
	c.danger = 20
	c.spawning = false
	c.apply()
	_check(w.difficulty_level() == 20 and not w.spawner.enabled and not w.animals.enabled and not w.water_life.enabled, "danger chosen, nothing comes by itself")
	c.danger = -1
	c.spawning = true
	c.apply()
	w.player.position = w.ground.map_to_local(home + Vector2i(0, 5))
	c.amount = 3
	c.mood = "still"
	_check(c.spawn("wolf") and c.spawn("spitter") and c.life().size() == 6, "three wolves and three spitters")
	var before: Array = c.life().map(func(one: Node2D) -> Vector2: return one.position)
	for i in 20:
		await physics_frame
	_check(c.life().map(func(one: Node2D) -> Vector2: return one.position) == before, "they stand still")
	_check(c.clear_kind("spitter") == 3, "one kind taken away")
	await process_frame
	c.set_all_moods("follow")
	var wolf: Node2D = c.life()[0]
	wolf.position = w.player.position + Vector2(60, 0)
	for i in 40:
		await process_frame
		c._lead(0.05)
	_check(wolf.position.distance_to(w.player.position) < 60.0 and w.stats.health == w.stats.MAX_HEALTH, "a follower comes closer")
	c.set_enabled(false)
	_check(wolf.mood == "" and wolf.is_physics_processing() and w.spawner.enabled and w.difficulty_level() == 0, "switching creative off makes all normal")
	c.set_enabled(true)
	c.amount = 1
	c.mood = ""
	c.clear_enemies()
	await process_frame


func _rooms() -> void:
	print("Test rooms")
	var stood: Vector2 = w.player.position
	var changed: int = w.data.places.size()
	var built := TileDefs.names().filter(func(n: String) -> bool: return TileDefs.get_def(TileDefs.id_of(n)).get("built", false))
	var wanted := [ItemDefs.order(), built.filter(func(n: String) -> bool: return not c.rooms.is_of_set(n)),
		TileDefs.names().filter(func(n: String) -> bool: return not TileDefs.get_def(TileDefs.id_of(n)).get("built", false)),
		w.creative_menu.creatures(w).map(func(e: Array) -> String: return e[0]), ["slime"], built.filter(c.rooms.is_of_set)]
	for i in c.rooms.ROOMS.size():
		var start := Time.get_ticks_msec()
		_check(c.rooms.visit(i), c.rooms.ROOMS[i])
		var lost: Array = wanted[i].filter(func(id: String) -> bool: return not c.rooms.shown.has(id))
		_check(lost.is_empty(), "  holds everything %s(%d ms)" % ["" if lost.is_empty() else "but %s " % [lost], Time.get_ticks_msec() - start])
		if i in [1, 2, 5]:
			var there := {}
			for cell in c.rooms._area():
				for type: int in w.data.at(cell) + w.data.at(Levels.on(cell, 1)):
					there[type] = true
			_check(wanted[i].all(func(n: String) -> bool: return there.has(TileDefs.id_of(n))), "  and it really stands there")
	_check(not w.spawner.enabled, "nothing wanders in")
	c.rooms.leave()
	_check(w.player.position == stood and w.data.places.size() == changed and w.spawner.enabled, "leaving takes it all away")
