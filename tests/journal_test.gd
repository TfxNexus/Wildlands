extends SceneTree
## Found places on the map and in the journal (2.8, D-132).
## Run: godot --headless --path . -s tests/journal_test.gd

var _failures := 0
var _world
# loaded in _run(): classes that know GameState can't be named here
var _found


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


func _go(cell: Vector2i) -> void:
	_world.level = Levels.of(cell)
	_world.player.position = _world.cell_to_world(cell)
	_world.map.ensure(cell)
	await _frames(3)
	_world.minimap.update()
	_world.discoveries.look_around()


func _run() -> void:
	_found = load("res://discoveries.gd")
	var state: Node = root.get_node("GameState")
	SaveSystem.base = "user://journal_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://journal_test.cfg"
	Totals.path = "user://journal_test_totals.json"
	GameSettings.load_once()
	root.size = Vector2i(1440, 810)

	print("Kinds")
	var bad := []
	for type: String in _found.kinds():
		var info: Dictionary = _found.info(type)
		for part: String in ["name", "group", "icon", "about", "good"]:
			if String(info.get(part, "")) == "":
				bad.append("%s has no %s" % [type, part])
		if not info["icon"] in _found._icons:
			bad.append("no icon for " + type)
		if not info["group"] in _found.GROUPS:
			bad.append("no page for " + type)
	_check(bad.is_empty(), "each of %d has words, an icon and a page %s" % [_found.kinds().size(), str(bad)])
	var homes = load("res://homes.gd")
	for one: Dictionary in homes.people()["people"]:
		if not _found.data()["people"].has(one["id"]):
			bad.append(one["id"])
	_check(bad.is_empty(), "everyone who can live somewhere is known")
	_check(_found.info("chest").is_empty(), "a chest is no place")

	var w: Node2D = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	_world = w
	await _frames(5)
	w.clock.running = false
	w.spawner.enabled = false
	w.animals.enabled = false
	w.survival.set_process(false)
	w.stats.invincible = true

	print("Finding")
	w.creative.find_site("shrine")
	await _frames(2)
	var shrine := {}
	for site: Dictionary in w.landmarks.sites:
		if site["type"] == "shrine" and (shrine.is_empty() or Vector2(site["cell"] - w.world_to_cell(w.player.position)).length() < 9.0):
			shrine = site
	var at: Vector2i = shrine["cell"]
	state.found.clear()
	state.explored_chunks.clear()
	await _go(at + Vector2i(40, 0))
	_check(not state.found.has(at), "unknown from afar")
	await _go(at + Vector2i(0, 11))
	_check(state.found.has(at) and not state.found[at]["been"], "on the map once you see it")
	_check(w.hud._found.visible, "a note says so")
	await _go(at + Vector2i(0, 3))
	_check(state.found[at]["been"] and state.found[at]["day"] == w.clock.day, "and visited when you come near")
	_check(w.discoveries.days_left(at) == 0, "its blessing waits")
	w.landmarks.interact(at)
	_check(w.discoveries.days_left(at) == 1, "tomorrow again")

	var t := Time.get_ticks_usec()
	for i in 20:
		w.discoveries.look_around()
	var each := (Time.get_ticks_usec() - t) / 20000.0
	print("  %.2f ms for a look, %d places known to the world" % [each, w.landmarks.sites.size()])
	_check(each < 4.0, "looking is quick")

	w.creative.find_site("village")
	await _go(w.world_to_cell(w.player.position))
	var village := Vector2i.MAX
	for cell: Vector2i in state.found:
		if state.found[cell]["type"] == "village":
			village = cell
	_check(village != Vector2i.MAX and state.found[village]["name"] != "", "a village goes in with its name")
	var inside: Array = state.found.values().filter(func(one: Dictionary) -> bool: return String(one["type"]).ends_with("home"))
	_check(inside.is_empty() and w.discoveries.homes_of(state.found[village]["name"]).size() >= 3, "its homes don't, the village knows them")

	for who: String in ["farmer", "fisher", "smith", "healer", "trader", "explorer", "hermit", "guard"]:   # some live in the village
		w.creative.find_site(who + "'s home")
		await _go(w.world_to_cell(w.player.position))
		if state.found.values().any(func(one: Dictionary) -> bool: return String(one["type"]).ends_with("home")):
			break
	inside = state.found.values().filter(func(one: Dictionary) -> bool: return String(one["type"]).ends_with("home"))
	_check(not inside.is_empty() and inside[0]["name"] != "", "a lone home goes in with who lives there")

	print("Below")
	w.creative.find_site("collapsed mine")
	await _go(w.world_to_cell(w.player.position))
	var mines: Array = state.found.keys().filter(func(cell: Vector2i) -> bool: return state.found[cell]["type"] == "collapsed mine")
	_check(mines.size() == 1 and Levels.layer(mines[0]) == -1, "a place in the caves, on the map of the caves")
	await _go(w.world_to_cell(w.player.position) + Vector2i(1, 0))
	_check(state.found.values().filter(func(one: Dictionary) -> bool: return one["type"] == "collapsed mine").size() == 1, "once, wherever you stand in it")
	w.creative.find_site("grotto")
	await _go(w.world_to_cell(w.player.position))
	var grottos: Array = state.found.keys().filter(func(cell: Vector2i) -> bool: return state.found[cell]["type"] == "grotto")
	_check(grottos.size() == 1 and w.caves.place_at(grottos[0])[0] == "grotto", "a grotto, marked in its middle")
	w.creative.find_site("deep shaft")
	await _go(w.world_to_cell(w.player.position))
	_check(state.found.values().any(func(one: Dictionary) -> bool: return one["type"] == "deep shaft"), "a shaft to the Deeps")
	var below: Array = _found.shown_with(mines[0])
	_check(mines[0] in below and not at in below and at in _found.shown_with(at), "each on the map of its own level")

	print("The map")
	await _go(at + Vector2i(0, 3))
	await _key(KEY_M)
	var view = w.minimap.screen.view
	await _frames(3)
	if view._shown.is_empty():
		view._draw_places(at)   # nothing is drawn without a screen
	_check(view.place_at(view.point_of(at)) == at, "an icon on the big map that you can point at")
	view.place_picked.emit(at)
	await _frames(2)
	var journal = w.journal
	_check(journal.is_open and not w.minimap.full_open and journal.picked == at, "a click on it opens the journal there")
	_check(w.player.locked, "you stand still while you read")
	load("res://waypoints.gd").add(at, "Mine", "star", 0)
	_check(not at in _found.shown_with(at), "your own waypoint takes the place of the icon")
	state.waypoints.clear()

	print("The journal")
	_check(journal._rows.size() == state.found.size(), "everything is listed")
	_check(journal._root.get_child(1).get_child(0).size.y <= 270 and journal._root.get_child(1).get_child(0).size.x <= 480,
		"it fits the smallest screen: %s" % journal._root.get_child(1).get_child(0).size)
	await _key(KEY_5)
	_check(journal._group == 4 and journal.listed().all(func(cell: Vector2i) -> bool: return Levels.is_cave(cell)) and not journal.listed().is_empty(), "5 shows the caves")
	await _key(KEY_1)
	journal._query = "shrine"
	journal._fill()
	_check(at in journal.listed() and journal.listed().all(func(cell: Vector2i) -> bool: return "shrine" in state.found[cell]["type"]), "the search finds the shrine")
	journal._query = ""
	journal._nearest = true
	journal._fill()
	_check(journal.listed()[0] == at, "the nearest first")
	for cell: Vector2i in state.found:
		journal.pick(cell)
		await _frames(2)   # the lines wrap once they know their width
		if journal._page.get_combined_minimum_size().y > journal.LIST.y:
			bad.append("%s %s" % [state.found[cell]["type"], journal._page.get_combined_minimum_size()])
	_check(bad.is_empty(), "every page fits %s" % str(bad))
	journal.pick(at)
	journal._flip_mark()
	_check(state.waypoints.size() == 1 and state.waypoints[0]["cell"] == at, "a waypoint from the journal")
	journal._flip_mark()
	_check(state.waypoints.is_empty(), "and gone again")
	journal._show_on_map()
	_check(w.minimap.full_open and not journal.is_open and view.centre == Vector2(at), "show it on the map")
	await _key(KEY_J)
	_check(journal.is_open and not w.minimap.full_open, "J opens it, also from the map")
	await _key(KEY_J)
	_check(not journal.is_open and not w.player.locked, "and closes it")
	await _key(KEY_J)
	await _key(KEY_E)
	_check(not journal.is_open and not w.bag.is_open, "so does E")

	print("Saving")
	var before: Dictionary = state.found.duplicate(true)
	_check(w._saver.save(), "it saves")
	w.free()
	_check(state.load_game() == "" and state.found == before, "%d places come back as they were" % before.size())
	var data: Dictionary = SaveSystem.read()["data"]
	data["found"].append([1, 1, 0, "castle in the air", "", 1, true, ""])
	SaveSystem.write(data)
	_check(state.load_game() == "" and state.found.size() == before.size(), "a place nobody knows is left out")
	data["found"] = [[1, 2]]
	SaveSystem.write(data)
	_check(state.load_game() != "", "a damaged list is noticed")
	data.erase("found")
	SaveSystem.write(data)
	_check(state.load_game() == "" and state.found.is_empty(), "an older save opens with an empty journal")
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)
