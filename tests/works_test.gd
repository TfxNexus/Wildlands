extends SceneTree
## The great works of a town (3.0, D-144).
## Run: godot --headless --path . -s tests/works_test.gd

var _failures := 0
var _world
var _state: Node
var _works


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
	SaveSystem.base = "user://works_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://works_test.cfg"
	Totals.path = "user://works_test_totals.json"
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
	_works = _world.works
	var Works: GDScript = load("res://works.gd")
	var Settlement: GDScript = load("res://settlement.gd")
	var Settlers: GDScript = load("res://settlers.gd")
	var Trade: GDScript = load("res://trade.gd")
	var Moods: GDScript = load("res://moods.gd")

	# --- The data ------------------------------------------------------------------------------------
	for one: Dictionary in Works.data()["works"]:
		_check(one["needs"].keys().all(func(id: String) -> bool: return ItemDefs.has_item(id)) and Works.def(one["id"]) == one, one["id"] + " is made of things there are")
	_check("pine_log" in Works.takes("wood") and "wood" in Works.takes("wood") and "plant_cloth" in Works.takes("cotton_cloth"), "any log and any cloth will do")

	# --- A town ---------------------------------------------------------------------------------------
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	_clear(Rect2i(here - Vector2i(36, 36), Vector2i(73, 73)))
	_check(_world.settlement.make_camp(here), "a camp")
	var town: Vector2i = _world.settlement.mine()
	_check("begin with a town" in _works.problem(town, "market"), "a camp can't build great works")
	while _state.settlements[town]["rank"] < Settlement.TOWN:
		_world.settlement.raise(town)
	_check(_works.problem(town, "market") == "", "a town can")
	var inv = _world.inventory

	# --- Where it may stand ------------------------------------------------------------------------------
	var hall: Vector2i = town + Vector2i(12, 12)
	_world.player.position = _world.cell_to_world(hall + Vector2i(0, 2))
	_check(_world.building.why_not("great_hall", hall) == "", "a great hall on open ground: " + _world.building.why_not("great_hall", hall))
	_check(_world.building.why_not("great_hall", town + Vector2i(200, 0)) != "", "not far away")
	_put(hall + Vector2i(3, -2), "WATER")
	_check("water" in _works.spot_problem("great_hall", hall), "not in water")
	_check(_works.spot_problem("harbour", hall) != "" and "beside the water" in _works.spot_problem("harbour", hall + Vector2i(-20, 3)), "a harbour only beside water")
	_clear(Rect2i(hall - Vector2i(6, 6), Vector2i(13, 8)))
	_put(hall + Vector2i(-2, -3), "FOREST")

	# --- From the page to the ground -----------------------------------------------------------------------
	_world.settlement_menu.open(town, 5)
	var page = _world.settlement_menu._works
	await _ticks(3)
	_check(page.visible and page._cards.size() == 5, "a page with five great works")
	page._cards["great_hall"].pressed.emit()
	_check(page.chosen == "great_hall" and not page._go.disabled, "a click chooses one")
	page._go.pressed.emit()
	_check(inv.count("great_hall") == 1 and not _world.settlement_menu.is_open, "it gives you the plan, once")
	page.refresh()
	_check(page._go.disabled, "and no second one")
	_check(not _world.building.put("great_hall", hall).is_empty(), "you put it down")
	_check(_state.works.has(hall) and inv.count("great_hall") == 0, "and it begins")
	_check(TileDefs.harvest(_world.get_tile(hall + Vector2i(-2, -3))).is_empty(), "a tree in the way is cleared")
	_check(_works.at(hall + Vector2i(4, -4)) == hall and _works.at(hall + Vector2i(5, 0)) == Works.NONE, "it takes 9 x 5 tiles")
	_check(_world.building.why_not("bed", hall + Vector2i(2, -2)) != "", "nothing else fits there")
	_check(not _world.can_move_to(_world.cell_to_world(hall + Vector2i(1, -2))), "and you can't walk through")
	_check("first" in _works.problem(town, "market"), "one at a time: " + _works.problem(town, "market"))
	_check(Works.stage(_state.works[hall]) == 0, "at first only marked ground")

	# --- Materials and work ------------------------------------------------------------------------------------
	var why: String = _works.labour(town, 5.0)
	_check("Needs" in why and _state.works[hall]["work"] == 0.0, "without materials nothing happens: " + why)
	inv.add("pine_log", 30)
	_check(_works.give(hall) == 30 and _state.works[hall]["given"]["wood"] == 30, "what you carry goes in, pine too")
	_check(_works.labour(town, 500.0) != "" and absf(_state.works[hall]["work"] - 140.0 * 30.0 / 336.0) < 0.5, "and they get as far as it lasts")
	for pair: Array in [["wood", 300], ["stone", 300], ["cotton_cloth", 40], ["glass", 40]]:
		_world.settlers.store(town, pair[0], pair[1])
	_state.kept_items["glass"] = true
	for i in 200:
		_works.labour(town, 1.0)
	_check(int(_state.works[hall]["given"].get("glass", 0)) == 0 and "glass" in _state.works[hall]["why"], "locked things stay in the chests: " + _state.works[hall]["why"])
	_check(Works.stage(_state.works[hall]) == 2, "it grows in stages")
	inv.add("hammer", 1)
	for i in 9:
		if inv.slots[i] != null and inv.slots[i][0] == "hammer":
			inv.select(i)
	_world.settlers.store(town, "glass", 1)
	var hits: float = _state.works[hall]["work"]
	_check(inv.held() == "hammer" and _works.hit(hall + Vector2i(1, 0)) and _state.works.has(hall), "your hammer works on it, and never breaks it")
	_works.hit(hall)
	_works.hit(hall)
	_state.kept_items.erase("glass")
	_works.hit(hall)
	_works.hit(hall)
	_works.hit(hall)
	_check(_state.works[hall]["work"] > hits, "each hit helps")

	# --- Settlers build ------------------------------------------------------------------------------------------
	_world.settlement.settle_more(6, true)
	var before: float = _state.works[hall]["work"]
	for one: Dictionary in _state.folk.values():
		one["job"] = "build"
	_check(_works.where_to_build(town).size() > 6, "builders stand around it")
	_world.settlers.advance(DayNight.DAY_SECONDS / 4.0)
	_check(_state.works.has(hall) and _state.works[hall]["work"] > before, "builders go on with it")
	var saved: bool = Works.is_done(hall)
	_check(_state.save_game(), "the game is saved")
	var kept: Dictionary = _state.works[hall].duplicate(true)
	_check(_state.load_game() == "", "and loaded")
	_world.data.places = _state.places
	_check(_state.works.has(hall) and _state.works[hall]["given"] == kept["given"] and absf(_state.works[hall]["work"] - kept["work"]) < 0.01, "with all that was in it")
	var room: int = 25
	if not saved:
		_check(Settlers.room(town) == room, "room for 25 in a town")
		_check(_works.finish_now(town) == "Great hall", "finished")
	_check(Settlers.room(town) == room + 10, "the great hall has room for ten more")
	_check(int(_state.settlements[town]["projects"]) == 1, "and counts as the great project of a city")
	var someone: Dictionary = _state.folk.values()[0]
	_check(Moods.parts(someone).any(func(part: Array) -> bool: return part[0] == "hall"), "people like it")
	_check(_world.building.piece_at(hall + Vector2i(2, -1)) == "great_hall", "every part of it is the hall")
	_check(_works.use(hall) and _world.settlement_menu.is_open, "a right click opens its page")
	_world.settlement_menu.set_open(false)

	# --- Harbour ----------------------------------------------------------------------------------------------------
	var shore: Vector2i = town + Vector2i(-14, 14)
	for x in range(-6, 7):
		for y in range(1, 6):
			_put(shore + Vector2i(x, y), "WATER")
	_put(shore, "HARBOUR")
	_check(Trade.stand(town, "boat") == Settlement.NONE, "an unfinished harbour is no landing")
	var routes: int = Trade.room(town)
	_works.finish_now(town)
	_check(Trade.stand(town, "boat") == shore and Trade.room(town) == routes + 2, "a harbour is a landing, with two routes more")
	_check(Trade.room_on(town, "boat") == int(Trade.data()["carry"]["boat"]) * 2 and Trade.room_on(town, "road") == int(Trade.data()["carry"]["road"]), "and boats carry double")

	# --- Market -------------------------------------------------------------------------------------------------------
	var market: Vector2i = town + Vector2i(12, -10)
	var dear: float = Trade.asks("wheat", town)
	_put(market, "MARKET")
	_check(not _world.can_move_to(_world.cell_to_world(market + Vector2i(0, -2))), "a building site is closed")
	_works.finish_now(town)
	_check(Trade.asks("wheat", town) < dear, "with a market villages ask nothing extra")
	_check(_world.can_move_to(_world.cell_to_world(market + Vector2i(-2, -2))), "and you walk between the stalls")
	_check(not _world.can_move_to(_world.cell_to_world(market + Vector2i(2, 0)) + Vector2(4, -4)), "not through them")
	_world.player.position = _world.cell_to_world(market + Vector2i(0, 2))
	_world.clock.set_clock(3, 0.5)
	for i in 600:
		await process_frame
		if _works._traders.get(market, []).size() == 2:
			break
	_check(_works._traders.get(market, []).size() == 2, "two traders by day")
	await _ticks(60)
	_check(_works._traders[market].all(func(one: Variant) -> bool: return is_instance_valid(one) and _world.world_to_cell(one.position).y == market.y - 2), "behind the stalls")

	# --- Lighthouse ------------------------------------------------------------------------------------------------------
	var tower: Vector2i = town + Vector2i(-12, -10)
	_put(tower, "LIGHTHOUSE")
	_check(not _works.is_lit(tower + Vector2i(9, 9)), "dark until it is finished")
	_works.finish_now(town)
	_check(_works.is_lit(tower + Vector2i(20, 20)) and not _works.is_lit(tower + Vector2i(60, 0)), "nothing appears in its light")
	_check(_world.minimap.is_explored(tower + Vector2i(100, 0)), "and the land around is on the map")
	var route := {"from": town, "by": "boat", "time": 100.0}
	_check(absf(Trade.lasts(route) - 80.0) < 0.01, "boats are faster")
	_check(_works._lamps.has(tower), "it shines")

	# --- The wall ------------------------------------------------------------------------------------------------------------
	_check(_works.problem(town, "town_wall") == "", "a wall can begin")
	_works.begin_wall(town)
	var work: Dictionary = _state.works[town]
	work["given"] = {"stone": 130, "wood": 20, "iron_ingot": 6}
	_works.labour(town, 40.0)
	var ring: Array = Works.ring_of(town)
	var laid: int = work["laid"]
	_check(laid > 0 and laid < ring.size(), "it grows tile by tile: %d of %d" % [laid, ring.size()])
	_works.finish_now(town)
	var wall := 0
	var doors := 0
	for cell: Vector2i in ring:
		wall += int(_world.get_tile(cell) == TileDefs.id_of("GRANITE_WALL"))
		doors += int(_world.get_tile(cell) == TileDefs.id_of("GRANITE_DOOR"))
	_check(wall > ring.size() * 0.8 and doors >= 3, "granite all round (%d), with gates (%d)" % [wall, doors])
	var land: Rect2i = Settlement.land(town)
	_check(_state.towers.keys().filter(func(cell: Vector2i) -> bool: return land.has_point(cell)).size() == 4, "and four towers")
	_check(int(_state.settlements[town]["projects"]) == 5, "five great works")
	_world.settlement.raise(town)
	_check(Works.ring_of(town) == ring, "a city keeps the wall of its town")

	# --- Saved once more, and taken down ------------------------------------------------------------------------------------------
	_check(_state.save_game() and _state.load_game() == "" and _state.works.size() == 5, "all five are saved")
	_world.data.places = _state.places
	_check(Works.is_done(town) and Works.is_done(tower), "finished")
	inv = _world.inventory
	_put(tower, "GRASS")
	_check(not _state.works.has(tower) and _works.at(tower) == Works.NONE and _world.can_move_to(_world.cell_to_world(tower + Vector2i(0, -1))), "one you break is gone")
	_check(int(_state.settlements[town]["projects"]) == 5, "but was built")
	_end()


func _end() -> void:
	SaveSystem.delete()
	print("RESULT: " + ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(0 if _failures == 0 else 1)
