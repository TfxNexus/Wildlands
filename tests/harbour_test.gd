extends SceneTree
## Docks, harbours, lighthouses at sea and currents (3.1).
##   godot --headless --path . -s tests/harbour_test.gd

var _failures := 0
var _world
var _state: Node
var _build


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	_failures += int(not ok)


func _initialize() -> void:
	_run.call_deferred()


func _ticks(count: int) -> void:
	for i in count:
		await process_frame


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _start() -> void:
	_world = load("res://main.tscn").instantiate()
	_world.world_seed = 12345
	root.add_child(_world)
	await _ticks(5)
	for node in [_world.spawner, _world.animals, _world.small_life, _world.wayfarers, _world.water_life]:
		node.enabled = false
	_world.clock.running = false
	_world.creative.god = true
	_build = _world.building


func _put_at(at: Vector2) -> void:
	_world.player.position = at
	_world.map.update(_world.world_to_cell(at))
	_world.refresh_view()
	_world.seabed.finish()
	_world.beacons.refresh()


## A cell of open shore with ten cells of sea straight out from it, as [cell, way].
func _find_shore() -> Array:
	for ring in range(4, 90, 2):
		for i in ring * 2:
			var cell: Vector2i = _world.world_to_cell(_world.player.position) + Vector2i((Vector2.from_angle(TAU * i / (ring * 2.0)) * ring * 2.0).round())
			if _world.map.generator.is_water(cell):
				continue
			for way: Vector2i in _world.DIRS4:
				var side := Vector2i(way.y, way.x)
				if range(1, 13).all(func(k: int) -> bool: return range(-3, 4).all(func(s: int) -> bool: return _world.map.generator.is_water(cell + way * k + side * s))) \
						and _world.is_open(cell) and _world.heights.at(cell) == 0 and _world.is_open(cell - way):
					return [cell, way]
	return []


func _run() -> void:
	_state = root.get_node("GameState")
	load("res://save_system.gd").path = "user://harbour_test.json"
	await _start()
	await _docks()
	await _harbour()
	await _lighthouse()
	await _currents()
	await _save()
	load("res://save_system.gd").delete()
	print("RESULT: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(_failures)


func _docks() -> void:
	print("Docks")
	var found := _find_shore()
	if found.is_empty():
		_check(false, "found a shore")
		return
	var shore: Vector2i = found[0]
	var way: Vector2i = found[1]
	var side := Vector2i(way.y, way.x)
	_put_at(_world.cell_to_world(shore - way))
	await _ticks(3)
	var inv = _world.inventory
	inv.add("wood", 20)
	var recipe: Dictionary = load("res://crafting.gd").recipes().filter(func(r: Dictionary) -> bool: return r["id"] == "dock")[0]
	_check(load("res://crafting.gd").craft(recipe, inv) and inv.count("dock") == 2, "two wood make two docks")
	inv.add("dock", 30)
	_check(_build.why_not("dock", shore + way) == "", "a dock begins at the shore")
	_check("shore" in _build.why_not("dock", shore + way * 3), "not out in the water by itself")
	_check("water" in _build.why_not("dock", shore), "and not on land")
	var depth_before: int = _world.water_depth(shore + way * 8 + side)
	var drag = _build.drag
	_check(drag.start("dock", shore + way), "you can drag it")
	drag.move(shore + way * 9)
	_check(drag.plan().values().all(func(state: int) -> bool: return state == 0) and drag.plan().size() == 9, "nine boards follow each other")
	_check(drag.finish() == 9 and inv.count("dock") == 23, "and are paid for")
	var end := shore + way * 9
	_check(range(1, 10).all(func(k: int) -> bool: return _world.is_open(shore + way * k)), "you can walk on all of them")
	_check(_world.water_depth(shore + way * 8 + side) == depth_before and _world.is_wet(end), "the water under it stays as deep")
	_check(_world._chunks._open.decor.get_cell_source_id(end) == 6, "the boards are drawn")
	_check("floor enough" in _build.why_not("floor", end), "no floor on top")
	_check(_build.why_not("torch", end) == "" and _build.why_not("storage", end) == "", "but a torch or a chest")
	_check(_build.why_not("lift", end) != "" and _build.why_not("mine_shaft", end) != "", "no mine in the water")
	_build.put("torch", end)
	_check(_build.piece_at(end) == "torch", "a torch stands on it")
	for i in _build.hits_needed("torch"):
		_build.strike(end)
	_check(_build.piece_at(end) == "dock", "breaking it leaves the dock")
	_world.player.position = _world.cell_to_world(shore + way * 6)
	for i in 8:
		_build.strike(shore + way * 6, true)
	_check(_build.piece_at(shore + way * 6) == "dock", "the board under your feet stays")
	_check(not _world.diving.can_swim(end), "divers go round it")
	# a boat beside it
	var boat: Dictionary = _world.boats.make("sailing_boat", _world.cell_to_world(shore + way * 7 + side * 3), Vector2i(1, 0))
	_check(_world.boats.fits(boat["at"], Vector2(20, 9)), "there is room for a boat beside it")
	_check("boat" in _build.why_not("dock", shore + way * 7 + side * 3), "nothing is built where a boat lies")
	_world.player.position = _world.cell_to_world(shore + way * 7)
	_world.boats.board(boat)
	_world.controls.mouse_aim = false
	await _ticks(2)
	_check(_world.player.boating, "you board it from the dock")
	_world.player.position = boat["at"]
	_world.boats.land(shore + way * 7)
	await _ticks(2)
	_check(not _world.player.boating and _world.is_walkable(_world.player.position), "and step off it again")
	_world.player.position = _world.cell_to_world(shore - way)
	_check(drag.undo() and not _build.piece_at(end) == "dock", "Ctrl+Z takes it back")
	_check(_world.get_tile(end) == _world.T.WATER and not _state.places.has(end), "nothing of it is left")
	_state.boats.clear()
	_put_at(_world.cell_to_world(shore - way))


func _harbour() -> void:
	print("Harbours")
	var found := _find_shore()
	var shore: Vector2i = found[0]
	var way: Vector2i = found[1]
	var boats = _world.boats
	var banner := shore - way * 3
	for cell: Vector2i in [banner, shore, shore - way + Vector2i(way.y, way.x)]:
		_world.set_tile(cell, _world.T.SAND)
	_world.set_tile(banner, load("res://tile_defs.gd").id_of("SETTLEMENT_BANNER"))
	await _ticks(3)
	var boat: Dictionary = boats.make("cargo_ship", _world.cell_to_world(shore + way * 6), Vector2i(1, 0))
	_check(_state.settlements.size() == 1 and boats.haven(boat) == Vector2i(2147483647, 0) or boats.haven(boat) == load("res://trade.gd").NONE, "no haven without a landing")
	_world.set_tile(shore, load("res://tile_defs.gd").id_of("BOAT_LANDING"))
	var town: Vector2i = boats.haven(boat)
	_check(_state.settlements.has(town), "a landing makes a haven")
	boat["hold"][0] = ["wood", 30, 0]
	boat["hold"][4] = ["iron_ingot", 5, 0]
	_check(boats.unload(boat) == 0 and boat["hold"][0][1] == 30, "without a chest nothing is unloaded")
	var chest: Vector2i = shore - way + Vector2i(way.y, way.x)
	_world.set_tile(chest, load("res://tile_defs.gd").id_of("STORAGE"))
	await _ticks(40)
	_check(boats.unload(boat) == 35 and load("res://boats.gd").full_slots(boat) == 0, "the hold goes into the chests of the town")
	_check(_world.settlers.stock(town).get("wood", 0) == 30, "and is there")
	boats.hurt(boat, 0.0)
	boat["health"] = 100.0
	boats.advance(20.0)
	_check(boat["health"] == 100.0, "a landing alone mends nothing")
	var spot := banner - way
	_state.works[spot] = {"kind": "harbour", "given": {}, "work": 100.0}
	var far: bool = not boats.is_cared_for(boat)
	if not far:
		boats.advance(20.0)
		_check(boat["health"] >= 109.0 and boat["health"] <= 111.0, "a harbour mends 1 health every 2 seconds (%.0f)" % boat["health"])
		boats.advance(100000.0)
		_check(boat["health"] == 220.0, "until it is whole")
	else:
		_check(false, "the harbour cares for it")
	_state.works.erase(spot)
	boats.board(boat)
	_world.boat_menu.open(boat)
	await _ticks(2)
	_check(_world.boat_menu._unload.visible, "the page has a button for it")
	_world.boat_menu.set_open(false)
	boats.leave()
	_state.boats.clear()
	_world.player.set_boating(false)
	_state.boating = false


func _lighthouse() -> void:
	print("Lighthouses")
	var beacons = _world.beacons
	var spot: Vector2i = beacons.nearest(_world.world_to_cell(_world.player.position))
	_check(spot != beacons.NOWHERE, "there is one, %d tiles away" % Vector2(spot).length())
	_check(_world.creative.goto_site("sea lighthouse") if _world.creative.has_method("goto_site") else _world.creative.find_site("sea lighthouse"), "creative mode finds it")
	_put_at(_world.player.position)
	await _ticks(40)
	_check(beacons._shown.has(spot), "it is drawn")
	_check(_state.found.has(spot), "and on your map")
	var at: Vector2 = _world.cell_to_world(spot)
	_check(_world.seabed.blocks(at) and not _world.seabed.is_rock(at), "it stops a boat without harm")
	var rocks := 0
	for x in range(-10, 11):
		for y in range(-10, 11):
			rocks += int(_world.seabed.rock_at(spot + Vector2i(x, y)))
	_check(rocks >= 4, "%d rocks around it" % rocks)
	_check(range(2, 12).all(func(k: int) -> bool: return not _world.seabed.is_rock(at + Vector2(0, 16 * k))), "the way in from the south is free")
	_world.controls.mouse_aim = false
	_world.player.position = at + Vector2(0, 30)
	var inv = _world.inventory
	inv.remove("resin", inv.count("resin")); inv.remove("torch", inv.count("torch"))
	load("res://crafting.gd").costless = false
	_check(beacons.use(spot) and not beacons.is_lit(spot), "no light without fuel")
	inv.add("resin", 6)
	inv.add("torch", 1)
	var seen: int = _state.found.size()
	_check(beacons.use(spot) and beacons.is_lit(spot) and inv.count("resin") == 0, "fuel lights it")
	_check(_world.minimap.is_explored(spot + Vector2i(60, 0)), "it shows the sea around")
	_check(_state.found.size() == seen + 1, "and where the next one is")
	_check(beacons.shines_on(spot + Vector2i(30, 0)) and not beacons.shines_on(spot + Vector2i(60, 0)), "its light reaches 40 tiles")
	_check(beacons._shown[spot].region_rect.position.x == 112.0 and beacons._lamps.has(spot), "the lamp burns")
	_world.water_life.enabled = true
	for i in 30:
		_world.water_life._process(99.0)
	_check(_world.water_life.all().all(func(one) -> bool: return one.behaviour() != "chase"), "no sharks in its light (%d others)" % _world.water_life.all().size())
	_world.water_life.enabled = false


func _currents() -> void:
	print("Currents")
	var flows = _world.currents
	var cell: Vector2i = flows.nearest(_world.world_to_cell(_world.player.position))
	_check(cell.x != 2147483647, "there is a current")
	if cell.x == 2147483647:
		return
	_put_at(_world.cell_to_world(cell))
	_world.player.set_boating(true)
	_state.boating = true
	await _ticks(3)
	_check(flows.flow(_world.player.position).length() > 0.5, "strong in the middle")
	var from: Vector2 = _world.player.position
	var way: Vector2 = flows.flow(from)
	await _physics(60)
	var went: Vector2 = _world.player.position - from
	_check(went.length() > 25.0 and went.normalized().dot(way.normalized()) > 0.8, "it carries you %d px in a second" % went.length())
	_check(not flows._lines.is_empty(), "you see it")
	_world.inventory.add("rod", 1)
	for i in 9:
		_world.inventory.select(i)
		if _world.inventory.held() == "rod":
			break
	if _world.inventory.held() == "rod":
		_check(flows.push() == Vector2.ZERO, "with a rod in hand you lie at anchor")
	else:
		_check(false, "the rod is in your hand")
	_check(flows.flow(_world.cell_to_world(_world.map.spawn)) == Vector2.ZERO, "nothing flows on land")


func _save() -> void:
	print("Saving")
	var lit: Array = _state.beacons.duplicate()
	_check(_world._saver.save() and lit.size() == 1, "saved")
	_state.beacons.clear()
	_check(_state.load_game() == "" and _state.beacons == lit, "a lit lamp stays lit")
