extends SceneTree
## Second settlements, and trade routes by road and by boat (3.0, D-143).
## Run: godot --headless --path . -s tests/trade_test.gd

var _failures := 0
var _world
var _state: Node
var _trade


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


## Waits until a way is decided.
func _way(from: Vector2i, to: Vector2i, by: String):
	for i in 2000:
		var way = _trade.way(from, to, by)
		if way.state != "":
			return way
		await process_frame
	return _trade.way(from, to, by)


func _has(town: Vector2i, id: String) -> int:
	return int(_world.settlers.everything(town).get(id, 0))


func _run() -> void:
	_state = root.get_node("GameState")
	SaveSystem.base = "user://trade_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://trade_test.cfg"
	Totals.path = "user://trade_test_totals.json"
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
	_trade = _world.trade
	_trade.show_people = false
	var Trade: GDScript = load("res://trade.gd")
	var Settlement: GDScript = load("res://settlement.gd")

	# --- A second settlement --------------------------------------------------------------------
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	_clear(Rect2i(here - Vector2i(10, 10), Vector2i(21, 21)))
	_check(_world.settlement.make_camp(here), "a camp")
	var town := here + Vector2i(0, -2)
	_check(_state.settlements.has(town) and Settlement.allowed() == 1, "one settlement is allowed at first")
	var far := town + Vector2i(100, 0)
	for step in [Vector2i(100, 0), Vector2i(0, 100), Vector2i(-100, 0), Vector2i(0, -100), Vector2i(100, 100), Vector2i(-100, 100)]:   # one that can be walked to
		if not _trade.ways.is_wet(town + step):
			var way = await _way_free(town, town + step)
			if way.state == "found":
				far = town + step
				break
	_world.map.ensure(far)
	_clear(Rect2i(far - Vector2i(6, 6), Vector2i(13, 13)))
	_check("a town first" in _world.settlement.problem(far), "a second needs a town: %s" % _world.settlement.problem(far))
	_check(Trade.room(town) == 0, "and so does trade")
	_state.settlements[town]["rank"] = 3
	_check(Settlement.allowed() == 2, "a town may found another")
	_check(_world.settlement.problem(far) == "", "far away from the first")
	_world.building.put("settlement_banner", far)
	_check(_state.settlements.size() == 2, "there are two now")
	_check(_state.settlements[far]["name"] != _state.settlements[town]["name"], "with names of their own")
	_put(far + Vector2i(2, 0), "CAMPFIRE")
	_put(far + Vector2i(-2, 0), "BED")
	_world.settlement.look(far)
	_check(_state.settlements[far]["rank"] == 1, "the second becomes a camp")
	_check(Settlement.allowed() == 2, "but that allows no third")

	_world.settlers.bring(2, town, true)
	var key: Vector2i = _state.folk.keys()[0]
	_check(_world.settlers.move_problem(key, far) == "", "a settler can move there: " + _world.settlers.move_problem(key, far))
	_world.settlers.move_to(key, far)
	_check(_state.folk[key]["town"] == far and _state.folk[key]["comes"] == _world.clock.day + 1, "and comes the next morning")
	_check(_world.settlers.move_problem(_state.folk.keys()[1], far) != "", "no bed is left for another")
	_world.settlers._arrive(key)
	_check(_state.folk[key]["bed"] == far + Vector2i(-2, 0), "with a bed of their own there")

	# --- The way -----------------------------------------------------------------------------------
	_check(Trade.places_for(town).has(far), "one can trade with it")
	_check("trading post" in _trade.problem(town, far, "road"), "a trading post is missing")
	_world.building.put("trading_post", town + Vector2i(4, 2))
	_check(Trade.stand(town, "road") == town + Vector2i(4, 2), "now it is there")
	_check("no chest" in _trade.problem(town, far, "road"), "the other place has no chest")
	_put(far + Vector2i(0, 2), "STORAGE")
	_world.settlement.look(far)
	_check(_trade.problem(town, far, "road") == "", "nothing is missing any more")
	_check("boat landing" in _trade.problem(town, far, "boat"), "a boat needs a landing")
	_check(_world.building.why_not("boat_landing", town + Vector2i(3, 5)) == "It belongs beside the water", "which only stands by the water")
	var way = await _way(town, far, "road")
	_check(way.state == "found" and way.path.size() > 20, "a cart finds its way: %s, %d s, %d points" % [way.state, way.time, way.path.size()])
	var dry := true
	for cell in way.path:
		dry = dry and not _trade.ways.is_wet(cell)
	_check(dry, "over dry land")
	_check(way.path[0] == town + Vector2i(4, 2) and way.path[-1] == Vector2i(far), "from the post to the banner")

	# --- Goods between your own ----------------------------------------------------------------------
	_world.settlers.store(town, "wood", 50)
	_world.settlers.store(town, "stone", 10)
	_world.settlers.store(far, "wheat", 30)
	_state.kept_items["stone"] = true
	var route = _trade.begin(town, far, "road", way, ["wood", "stone"], ["wheat"])
	_check(Trade.status(route).begins_with("Loading"), "it loads: " + Trade.status(route))
	_trade.advance(19.0)
	_check(route["leg"] == 1 and _has(town, "wood") == 30, "and sets out with 20 wood")
	_check(not route["cargo"].has("stone"), "what you locked stays")
	_check(Trade.where(route).distance_to(Vector2(town)) < 14.0, "it begins at the town")
	_trade.advance(route["time"] / 2.0)
	var away: float = Trade.where(route).distance_to(Vector2(town))
	_check(away > 20.0 and Trade.where(route).distance_to(Vector2(far)) > 15.0, "is half way after half the time")

	# saved on the way
	_check(_state.save_game(), "the game is saved")
	var before: Dictionary = route.duplicate(true)
	_state.routes.clear()
	_check(_state.load_game() == "" and _state.routes.size() == 1, "and a route comes back")
	_world.data.places = _state.places   # as when a world begins from a save
	route = _state.routes[0]
	_check(route["path"] == before["path"] and route["cargo"] == before["cargo"] and route["leg"] == 1 and route["from"] == town and route["to"] == far, "just as it was")

	_trade.advance(route["time"] / 2.0 + 0.5)
	_check(route["leg"] == 2 and _has(far, "wood") == 20 and route["cargo"].is_empty(), "the wood is in the other chest")
	_trade.advance(19.0)
	_check(route["leg"] == 3 and _has(far, "wheat") == 15, "half of the wheat is loaded")
	_trade.advance(route["time"] + 0.5)
	_check(route["leg"] == 0 and _has(town, "wheat") == 15 and route["trips"] == 1, "and brought home")
	_trade.advance(3000.0)
	_check(route["trips"] >= 4 and _has(town, "wheat") + _has(far, "wheat") + int(route["cargo"].get("wheat", [0])[0]) == 30, "many trips in one long night lose nothing")
	_check(_has(town, "wood") + _has(far, "wood") + int(route["cargo"].get("wood", [0])[0]) == 50, "no wood either")
	_check(_has(town, "wood") >= 1, "one is always left")
	_trade.advance(9000.0)
	_check(route["leg"] == 0 and "Nothing to carry" in route["why"], "then it waits and says why: " + route["why"])

	# full chests: nothing is lost
	_world.settlers.store(town, "wood", 40)
	var chest: Vector2i = far + Vector2i(0, 2)
	var full := []
	for i in 27:
		full.append(["rope", ChestSlots.stack_limit("rope"), 0])
	_state.storage[chest] = full
	var wood := _has(town, "wood")
	_trade.advance(7.0)
	_check(route["leg"] == 1, "it goes again when there is something")
	_trade.advance(route["time"] * 2.0 + 60.0)
	_check(_has(far, "wood") == 0 and _has(town, "wood") + int(route["cargo"].get("wood", [0])[0]) == wood, "a full chest over there sends the goods home again")
	_state.storage.erase(chest)
	_trade.end(route)
	_check(_state.routes.is_empty() and _has(town, "wood") == wood, "ending a route gives back what it carried")

	# --- A road ------------------------------------------------------------------------------------------
	var slow: float = way.time
	for i in range(1, way.path.size() - 1):
		var at: Vector2i = way.path[i]
		for x in 2:
			for y in 2:
				_state.places[at + Vector2i(x, y)] = [-1, TileDefs.id_of("COBBLES"), -1]
	_trade.ways._ways.clear()
	_trade.ways._paved_at = -100000
	way = await _way(town, far, "road")
	_check(way.time < slow * 0.8 and way.road > 0.7, "a road of cobbles makes it faster: %d s instead of %d" % [way.time, slow])

	# --- A village ------------------------------------------------------------------------------------------
	var village := far + Vector2i(14, 9)
	_state.found[village] = {"type": "village", "name": "Testing", "day": 1, "been": true, "land": "forest"}
	_check(village in Trade.places_for(town), "a village you found is a place to trade with")
	var goods: Array = Trade.goods(village)
	_check(goods.size() >= 8 and goods.has("rope") and goods.has("resin"), "it sells what its land has, and more")
	for land in Trade.data()["sells"]:
		for id in Trade.data()["sells"][land]:
			if not ItemDefs.has_item(id) or Trade.worth(id) <= 0:
				_check(false, "%s is an item with a price" % id)
	way = await _way(town, village, "road")
	_check(way.state == "found", "there is a way there")
	_state.kept_items.clear()
	_world.settlers.store(town, "iron_ingot", 40)
	var ropes := _has(town, "rope")
	route = _trade.begin(town, village, "road", way, ["iron_ingot"], ["rope", "resin"])
	_trade.advance(19.0)
	var sold: int = route["cargo"]["iron_ingot"][0]
	_check(sold > 0 and sold < 20, "it takes only as much iron as it needs: %d" % sold)
	_trade.advance(route["time"] + 0.5)
	_check(route["cargo"].is_empty() and route["credit"] > 0.0, "the village owes for it: %.1f" % route["credit"])
	_trade.advance(19.0)
	_check(route["cargo"]["rope"][0] == 20 and route["cargo"]["resin"][0] == 20, "and gives 20 of each for it")
	_check(route["credit"] < Trade.pays(village, "iron_ingot"), "with little left over: %.1f" % route["credit"])
	_trade.advance(route["time"] + 0.5)
	_check(_has(town, "rope") == ropes + 20, "the rope is home")
	_world.settlers.fetch(town, "iron_ingot", _has(town, "iron_ingot"))
	_trade.advance(400.0)
	_check("Nothing to sell" in route["why"], "without iron it waits: " + route["why"])
	var post: Vector2i = Trade.stand(town, "road")
	_put(post, "GRASS")
	_trade.advance(7.0)
	_check("trading post" in route["why"], "and without its post: " + route["why"])

	# --- By boat ---------------------------------------------------------------------------------------------
	var shore := Vector2i.MAX
	var other := Vector2i.MAX
	var lake := town + Vector2i(-9, 14)
	for x in 60:
		for y in 14:
			_state.places[lake + Vector2i(x, y)] = [_world.T.WATER, -1, -1]
			_world._grid[lake + Vector2i(x, y)] = _world.T.WATER
	shore = lake + Vector2i(4, -1)
	other = lake + Vector2i(55, -1)
	_state.places[shore] = [TileDefs.id_of("GRASS"), -1, TileDefs.id_of("BOAT_LANDING")]
	_check(Trade.stand(town, "boat") == shore, "a landing by a lake")
	_check(_trade.landing_problem(shore) == "", "which is beside the water")
	_state.found[other] = {"type": "village", "name": "Lakeside", "day": 1, "been": true, "land": "beach"}
	_check(_trade.problem(town, other, "boat") == "", "a village needs no landing")
	way = await _way(town, other, "boat")
	var wet: bool = way.state == "found"
	for cell in way.path:
		wet = wet and _trade.ways.is_wet(cell)
	_check(wet, "a boat goes there over the water: %s, %d points" % [way.state, way.path.size()])
	_state.found[town + Vector2i(0, -60)] = {"type": "village", "name": "Dryton", "day": 1, "been": true, "land": "desert"}
	way = await _way(town, town + Vector2i(0, -60), "boat")
	print("  (Dryton by boat: %s)" % way.state)

	# --- The page ----------------------------------------------------------------------------------------------
	_world.player.position = _world.cell_to_world(town + Vector2i(0, 1))
	_world.building.put("trading_post", town + Vector2i(4, 2))
	_check(_world.controls.aim.is_usable(town + Vector2i(4, 2)), "right click does something with a trading post")
	_trade.use(town + Vector2i(4, 2))
	await _ticks(3)
	var menu = _world.settlement_menu
	_check(menu.is_open and menu._trade.visible, "it opens the page about trade")
	var page = menu._trade
	_check(page._states.size() == 1, "the route is on it")
	page._open({})
	for i in 400:
		await process_frame
		if _trade.ways._queue.is_empty():
			break
	page.refresh()
	_check(page._edit.visible and page._place.text != "", "a new route: " + page._place.text + ", " + page._news.text)
	page._to = far
	page._by = "road"
	page.refresh()
	for i in 400:
		await process_frame
		if _trade.ways._queue.is_empty():
			break
	page.refresh()
	_check(page._go.disabled, "it needs goods first")
	(page._slots["wood"] as Button).pressed.emit()
	_check(page._picked["out"] == ["wood"] and not page._go.disabled, "one click chooses wood")
	await _ticks(3)
	var panel: Control = menu._root.get_child(1).get_child(0)
	_check(panel.size.y <= 268.0 and panel.size.x <= 470.0, "the page fits (%d x %d)" % [panel.size.x, panel.size.y])
	page._go.pressed.emit()
	_check(_state.routes.size() == 2 and page._list.visible, "and off it goes")
	page.refresh()
	_check(page._new.disabled, "a town has two routes at most")
	await _ticks(3)
	_check(panel.size.y <= 268.0, "the list fits too (%d)" % panel.size.y)
	menu.set_open(false)

	# --- Who brings it --------------------------------------------------------------------------------------------
	route = _state.routes[1]
	_trade.advance(19.0)
	_check(route["leg"] == 1, "it is on the road")
	_trade.show_people = true
	var spot := Vector2i(Trade.where(route, 12.0).round())
	_world.player.position = _world.cell_to_world(spot)
	_world.map.update(spot)
	for i in 600:
		await process_frame
		if _trade._shown.has(int(route["id"])):
			break
	var one = _trade._shown.get(int(route["id"]))
	_check(one != null and "route" in one, "near the road you see a carrier")
	if one != null:
		var start: Vector2 = one.position
		await create_timer(4.0).timeout
		_check(is_instance_valid(one) and one.position.distance_to(start) > 20.0, "who walks")
		_check("oak log" in one.first_words, "and tells you what they carry: " + one.first_words)
	_trade.show_people = false

	# --- Taking it down ---------------------------------------------------------------------------------------------
	_world.map.ensure(far)
	_put(far, "GRASS")
	_check(not _state.settlements.has(far) and _state.routes.size() == 1, "a route ends with the place it goes to")
	_check(_state.folk[key]["town"] == Settlement.NONE, "its people wait for the banner")
	_put(town, "GRASS")
	_check(_state.routes.is_empty() and _state.settlements.is_empty(), "or with the town it comes from")
	_end()


func _way_free(from: Vector2i, to: Vector2i):
	for i in 2000:
		var way = _trade.ways.ask(from, to, "road")
		if way.state != "":
			return way
		await process_frame
	return _trade.ways.ask(from, to, "road")


func _end() -> void:
	SaveSystem.delete()
	print("RESULT: " + ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(0 if _failures == 0 else 1)
