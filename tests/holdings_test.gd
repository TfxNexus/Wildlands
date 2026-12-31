extends SceneTree
## The map of everything you own (3.0, D-145).
## Run: godot --headless --path . -s tests/holdings_test.gd

var _failures := 0
var _world
var _state: Node


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	_failures += int(not ok)


func _initialize() -> void:
	_run.call_deferred()


func _ticks(count: int) -> void:
	for i in count:
		await process_frame


func _put(cell: Vector2i, tile: String) -> void:
	_world.set_tile(cell, TileDefs.id_of(tile))


func _clear(box: Rect2i) -> void:
	for x in range(box.position.x, box.end.x):
		for y in range(box.position.y, box.end.y):
			_world.set_place(Vector2i(x, y), [TileDefs.id_of("GRASS"), -1, -1])


func _run() -> void:
	_state = root.get_node("GameState")
	SaveSystem.base = "user://holdings_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://holdings_test.cfg"
	Totals.path = "user://holdings_test_totals.json"
	GameSettings.load_once()
	GameSettings.raids = 0
	root.size = Vector2i(1440, 810)
	_world = load("res://main.tscn").instantiate()
	_world.world_seed = 12345
	root.add_child(_world)
	await _ticks(5)
	for node in [_world.spawner, _world.animals, _world.small_life, _world.wayfarers]:
		node.enabled = false
	_world.clock.running = false
	_world.creative.god = true
	var Holdings: GDScript = load("res://holdings.gd")
	var map = _world.minimap
	var here: Vector2i = _world.world_to_cell(_world.player.position)

	_check(Holdings.all(_world, here).is_empty(), "at first nothing is yours, also not what villagers have")
	map.set_full(true)
	map.screen._tabs[1].pressed.emit()
	await _ticks(3)
	var page = map.screen.holdings
	_check(page.is_visible_in_tree() and not map.screen._places.visible and page._list.get_child_count() == 1, "a click opens the page, which says so")
	map.set_full(false)

	# --- A settlement and what stands in it ---------------------------------------------------------
	_clear(Rect2i(here - Vector2i(14, 14), Vector2i(29, 29)))
	_check(_world.settlement.make_camp(here), "a camp")
	var town: Vector2i = _world.settlement.mine()
	_world.settlement.settle_more(3, true)
	for x in 4:
		_put(here + Vector2i(x, 6), "TILLED")
		_world.farm.sow("wheat", here + Vector2i(x, 6))
	_put(here + Vector2i(6, 6), "GUARD_TOWER")
	var places: Array = Holdings.all(_world, here)
	_check(places.size() == 1 and places[0].is_town and places[0].cell == town, "it is one place")
	_check(Holdings.many(places[0], "bed") == 3 and Holdings.many(places[0], "field") == 4 and Holdings.many(places[0], "defence") == 1, "with 3 beds, 4 fields and a tower")
	var lines: Array = Holdings.news(_world, places[0]).map(func(line: Array) -> String: return line[0])
	_check(lines.any(func(line: String) -> bool: return line.begins_with("3 of 5 settlers")), "how many live there: " + "; ".join(lines))
	_check("4 without water" in lines, "and what is wrong")
	for cell: Vector2i in places[0].parts["field"]:
		_state.farm[cell]["wet"] = 99999.0
		_state.farm[cell]["grown"] = 99999.0
	lines = Holdings.news(_world, places[0]).map(func(line: Array) -> String: return line[0])
	_check(not "4 without water" in lines, "watered: " + "; ".join(lines))

	# --- Outposts -----------------------------------------------------------------------------------------
	var far := here + Vector2i(90, 0)
	_world.map.ensure(far)
	_clear(Rect2i(far - Vector2i(6, 6), Vector2i(13, 13)))
	_world.player.position = _world.cell_to_world(far + Vector2i(0, 5))
	_world.map.update(far)
	_check(_world.settlement.make_outpost(far), "an outpost")
	var deep: Vector2i = Levels.on(far, -1)
	_put(deep, "STORAGE")
	places = Holdings.all(_world, here)
	_check(places.size() == 3 and places[0].is_town and places[1].cell.distance_to(far) < 6 and Holdings.title(places[1]) == "Outpost", "is a place of its own: %d" % places.size())
	_check(Levels.layer(places[2].cell) == -1 and Holdings.title(places[2]) == "Store", "a chest in the cave below it is another")
	_check(Holdings.news(_world, places[1]).any(func(line: Array) -> bool: return line[0] == "1 chest, 20 things"), "what lies in its chest")
	load("res://waypoints.gd").add(far, "East hut")
	_check(Holdings.title(places[1]) == "East hut", "it takes the name of your waypoint")
	_put(far + Vector2i(40, 0), "WALL")
	_put(far + Vector2i(40, 1), "TORCH")
	_check(Holdings.all(_world, here).size() == 3, "a lone wall or torch is no place")

	# --- On the map ------------------------------------------------------------------------------------------
	_world.player.position = _world.cell_to_world(here)
	map.set_full(true)
	map.screen.show_yours(true)
	await _ticks(3)
	_check(page._entries.size() == 3, "three entries")
	page._entries[places[1].cell].pressed.emit()
	await _ticks(3)
	var view = map.screen.view
	_check(view.centre == Vector2(places[1].cell) and view.zoom >= 2, "a click moves the map there")
	_check(page._list.get_children().any(func(row: Node) -> bool: return row is MarginContainer and "20 things" in row.get_child(0).text), "and tells how things are")
	var wide: Array = Holdings.marks(places, 0, 4.0)
	var near_: Array = Holdings.marks(places, 0, 0.5)
	_check(wide.any(func(mark: Array) -> bool: return mark[0] == "field" and mark[3] == 4), "four fields side by side are one icon with a number")
	_check(near_.size() < wide.size() and near_.any(func(mark: Array) -> bool: return mark[1] == "settlement"), "far out only what matters most: %d of %d" % [near_.size(), wide.size()])
	page._kinds["field"].pressed.emit()
	_check(not Holdings.marks(places, 0, 4.0).any(func(mark: Array) -> bool: return mark[0] == "field"), "a kind can be hidden")
	page._kinds["field"].pressed.emit()
	page._entries[places[2].cell].pressed.emit()
	await _ticks(3)
	_check(map.screen._layer.text == "Map: Caves", "the one below shows the caves")
	map.screen._tabs[0].pressed.emit()
	_check(map.screen._places.visible and not page.visible, "and back to the waypoints")
	map.set_full(false)
	_world.settlement_menu.open(town, 0)
	_world.settlement_menu._on_map()
	await _ticks(2)
	_check(map.full_open and view.shows_yours and page.chosen == town, "\"Show on map\" of a settlement opens it here")
	map.set_full(false)

	# --- A village far away, after loading -----------------------------------------------------------------------
	var home: Dictionary = {}
	for i in 40:
		var area := Vector2i(2 + i % 8, i / 8)
		_world.landmarks.plan_region(area * 4)
		if not _world.landmarks.homes.all.is_empty():
			home = _world.landmarks.homes.all.values()[0]
			if home["places"].keys().any(func(cell: Vector2i) -> bool: return Holdings.group_of(WorldData.top(home["places"][cell])) != ""):
				break
	_check(not home.is_empty(), "someone lives out there")
	var count: int = Holdings.all(_world, here).size()
	_check(count == 3, "their things aren't yours")
	_check(_state.save_game() and _state.load_game() == "", "saved and loaded")
	_world.queue_free()
	await _ticks(3)
	_world = load("res://main.tscn").instantiate()
	_state.pending_load = true
	root.add_child(_world)
	await _ticks(5)
	map = _world.minimap
	map.set_full(true)
	map.screen.show_yours(true)
	var most := 0
	for i in 900:
		await process_frame
		most = maxi(most, map.screen.holdings.places.size())
		if i > 10 and Holdings.waiting.is_empty():
			break
	_check(Holdings.waiting.is_empty() and most <= 3, "still not after loading: %d places" % most)
	_check(map.screen.holdings.places.size() == 3, "and yours are all there")

	# --- Quick even with a lot ----------------------------------------------------------------------------------------
	for x in 200:
		for y in 200:
			_state.places[Vector2i(3000 + x, 3000 + y)] = [_world.T.GRASS, -1, TileDefs.id_of("BED") if (x + y) % 40 == 0 else -1]
	var from := Time.get_ticks_msec()
	places = Holdings.all(_world, here)
	Holdings.marks(places, 0, 1.0)
	var took := Time.get_ticks_msec() - from
	_check(took < 250, "40000 changed tiles take %d ms" % took)
	_end()


func _end() -> void:
	SaveSystem.delete()
	print("RESULT: " + ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(0 if _failures == 0 else 1)
