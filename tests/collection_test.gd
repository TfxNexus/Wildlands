extends SceneTree
## The collection book (3.5, D-169): what goes in, its pages, prizes and the save.
## Run: godot --headless --path . -s tests/collection_test.gd

var _failures := 0
var _world
var _book
var _menu
var _state: Node


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	_failures += int(not ok)


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
	await _frames(2)


func _has(page: String, id: String) -> bool:
	return _state.collected.has(page + ":" + id)


func _ids(page: String) -> Array:
	var out := []
	for group: Array in _book.groups(page):
		for one: Dictionary in group[1]:
			out.append(one["id"])
	return out


func _run() -> void:
	_state = root.get_node("GameState")
	SaveSystem.base = "user://collection_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://collection_test.cfg"
	Totals.path = "user://collection_test_totals.json"
	GameSettings.load_once()
	root.size = Vector2i(1440, 810)
	_state.new_run()
	_world = load("res://main.tscn").instantiate()
	_world.world_seed = 12345
	root.add_child(_world)
	await _frames(5)
	_world.spawner.enabled = false
	_world.stats.invincible = true
	_book = _world.collection
	_menu = _world.collection_menu

	_pages()
	await _recording()
	await _window()
	await _prizes()
	_saving()

	SaveSystem.delete()
	print("RESULT: " + ("PASS" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)


func _pages() -> void:
	print("What can be found")
	var pages: Array = _book.PAGES
	var bad := []
	for page: String in pages:
		var seen := {}
		for group: Array in _book.groups(page):
			if group[1].is_empty():
				bad.append("empty " + group[0])
			for one: Dictionary in group[1]:
				if seen.has(one["id"]) or one["name"] == "" or String(one["about"]).length() < 6 or String(one["hint"]).length() < 6 or _book.picture(page, one["id"]) == null:
					bad.append([page, one])
				if String(one["hint"]).contains(String(one["name"]) + " ") and page == "creatures":
					bad.append("says its name: %s" % one)
				seen[one["id"]] = true
	_check(bad.is_empty(), "everything has a name, a picture and a hint, and is in there once %s" % [bad.slice(0, 5)])
	var fish: Array = ItemDefs.load_json("res://data/fish.json").map(func(one: Dictionary) -> String: return one["item"])
	_check(fish.all(func(id: String) -> bool: return id in _ids("fish")), "every fish that bites")
	_check(load("res://farm.gd").crops().keys().all(func(id: String) -> bool: return id in _ids("plants")), "every crop and fruit tree")
	_check(ItemDefs.load_json("res://data/creatures.json").all(func(one: Dictionary) -> bool: return one["id"] in _ids("creatures")), "every animal")
	_check(_world.bosses.ids().all(func(id: String) -> bool: return id in _ids("creatures")), "every boss")
	_check(load("res://discoveries.gd").kinds().all(func(id: String) -> bool: return id in _ids("places")), "every kind of place in the journal")
	_check(load("res://plans.gd").ready_made().keys().all(func(id: String) -> bool: return id in _ids("blueprints")), "every plan")
	for page: String in pages:
		for prize: Dictionary in _book.prizes(page):
			if not ItemDefs.has_item(prize["item"]) or prize["need"] < 1 or prize["need"] > _book.size_of(page):
				bad.append([page, prize])
		_check(_book.prizes(page).back()["need"] == _book.size_of(page), "the last prize of %s is for all %d" % [page, _book.size_of(page)])
	_check(bad.is_empty(), "every prize exists and can be reached %s" % [bad])


func _recording() -> void:
	print("What goes in by itself")
	_book.empty()
	for one in _world.animals.animals():
		one.queue_free()
	await _frames(2)
	_book.look_around()
	_check(_has("places", _world.biome_at(_world.world_to_cell(_world.player.position))), "the land you stand on")
	_world.inventory.add("berries", 2)
	_world.inventory.add("shell", 1)
	_world.inventory.add("trout", 1)
	_book.look_around()
	_check(_has("plants", "berries") and _has("fish", "shell"), "plants and shells in your bag")
	_check(not _has("fish", "trout"), "but a fish has to be caught")
	_world.fishing.fish = "trout"
	_world._gathering.on_fishing_finished(true)
	_check(_has("fish", "trout") and _state.collected["fish:trout"][1] >= 1, "a trout on your hook counts")
	var at: Vector2 = _world.player.position
	var far = null
	for i in 400:   # the first open spot around you
		if far == null:
			far = _world.animals.spawn_at(_world.world_to_cell(at) + Vector2i(i % 20 - 10, i / 20 - 10), "rabbit")
	if far == null:
		_check(false, "a rabbit could be put down")
	else:
		far.position = at + Vector2(300, 0)
		_book.look_around()
		_check(not _has("creatures", "rabbit"), "a rabbit far off is not in the book")
		far.position = at + Vector2(40, 0)
		_book.look_around()
		_check(_has("creatures", "rabbit") and _state.collected["creatures:rabbit"][1] == 0, "one close by is")
		far.hurt(999)
		_check(_state.collected["creatures:rabbit"][1] == 1, "and it counts those you beat")
	_state.found[Vector2i(5000, 5000)] = {"type": "ruin", "name": "", "day": 1, "been": true, "land": "forest"}
	_state.plans["temple"] = true
	_book.look_around()
	_check(_has("places", "ruin"), "a place of the journal")
	_check(_has("blueprints", "temple"), "an old plan you learned")
	_check(not _has("blueprints", "hut"), "a plan for the hammer has to be built")
	var plans = _world.building.hammer.plans
	plans.pick("hut")
	_check(_book.add("blueprints", plans.chosen, 1) and not _book.add("blueprints", plans.chosen, 1) and _state.collected["blueprints:hut"][1] == 2, "built twice, new once")
	_check(not _book.add("blueprints", "own:My house", 1) and not _book.add("creatures", "nobody"), "what isn't in the book stays out")
	_world.hud._found.visible = false
	_book._tell()
	_check(_world.hud.is_telling(), "a line below the map tells you")
	var level: int = _world.level
	_world.caves.arrive(Levels.on(_world.world_to_cell(_world.player.position), -1))
	await _frames(3)
	_book.look_around()
	_check(_state.collected.keys().any(func(key: String) -> bool: return key.ends_with("caves") or key.ends_with("halls") or key.ends_with("bogs")), "the kind of cave you are in")
	_check(_world.level == -1 and level == 0, "(below the ground)")


func _window() -> void:
	print("The window")
	await _key(KEY_K)
	_check(_menu.is_open and _world.player.locked, "K opens the book")
	await _key(KEY_3)
	_check(_menu.page == 2 and _menu._cards.size() == _book.size_of("creatures"), "3 shows all creatures")
	_menu.pick("yeti")
	var words: String = " ".join(_menu._side.find_children("*", "Label", true, false).map(func(one: Label) -> String: return one.text))
	_check(words.contains("???") and not words.to_lower().contains("yeti"), "what you haven't met keeps its name to itself")
	_menu.pick("rabbit")
	words = " ".join(_menu._side.find_children("*", "Label", true, false).map(func(one: Label) -> String: return one.text))
	_check(words.contains("Rabbit") and words.contains("beaten: 1"), "what you met tells you all")
	_menu._search.text = "rabbit"
	_menu._fill()
	_check(_menu._cards.size() == 1, "the search finds it")
	_menu._search.text = "yeti"
	_menu._fill()
	_check(_menu._cards.is_empty(), "but doesn't give away the rest")
	_menu._search.text = ""
	_menu._missing_only = true
	_menu._fill()
	_check(not _menu._cards.has("rabbit") and _menu._cards.has("yeti"), "only what is missing")
	_menu._missing_only = false
	for i in 5:
		_menu.show_page(i)
		for id: String in _menu._cards:
			_menu.pick(id)
		await _frames(1)
	root.size = Vector2i(1440, 810)
	await _frames(2)
	var panel: Control = _menu._root.get_child(1).get_child(0)
	_check(panel.size.x <= 480 and panel.size.y <= 270, "it fits the smallest screen (%s)" % panel.size)
	await _key(KEY_J)
	_check(_world.journal.is_open and not _menu.is_open, "J goes to the journal")
	await _key(KEY_K)
	_check(_menu.is_open and not _world.journal.is_open, "and K back again")
	await _key(KEY_E)
	_check(not _menu.is_open and not _world.player.locked and not _world.bag.is_open, "E closes it")


func _prizes() -> void:
	print("Prizes")
	_book.empty()
	_check(not _book.take("fish", 0) and not _book.is_waiting("fish"), "nothing to take from an empty page")
	_book.fill()
	_check(_book.found_in_all() < _book.total() and _book.is_waiting("fish"), "creative mode fills most of it")
	var before: int = _world.inventory.count("iron_rod")
	Drops.instant = true
	_check(_book.take("fish", 1) and _world.inventory.count("iron_rod") == before + 1, "the second prize is an iron rod")
	_check(not _book.take("fish", 1) and not _book.take("fish", 2), "once, and not the last one yet")
	await _frames(1)


func _saving() -> void:
	print("Saving")
	_state.collected["fish:trout"] = [7, 12]
	var many: int = _state.collected.size()
	_check(_world._saver.save(), "saved")
	_state.collected = {}
	_state.prizes = {}
	_check(_state.load_game() == "" and _state.collected.size() == many and _state.collected["fish:trout"] == [7, 12] and _state.prizes.has("fish:1"), "the book comes back as it was")
	_check(SaveSystem._is_collected([["fish:trout", 1, 2]]) and not SaveSystem._is_collected([["fish:trout", "x", 2]]) and not SaveSystem._is_collected({}), "a damaged book is noticed")
	_state.new_run()
	_check(_state.collected.is_empty() and _state.prizes.is_empty(), "a new game begins with an empty book")
