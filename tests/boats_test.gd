extends SceneTree
## Your boats (3.1): launching, sailing, rocks, sharks, the hold, building in, repairs, sinking
## and diving for what went down, saving.   godot --headless --path . -s tests/boats_test.gd

var _failures := 0
var _world
var _state: Node
var _boats: RefCounted
var _bed


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	_failures += int(not ok)


func _initialize() -> void:
	_run.call_deferred()


func _ticks(count: int) -> void:
	for i in count:
		await process_frame


func _filled(area: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			cells.append(Vector2i(x, y))
	return cells


func _start() -> void:
	_world = load("res://main.tscn").instantiate()
	_world.world_seed = 12345
	root.add_child(_world)
	await _ticks(5)
	for node in [_world.spawner, _world.animals, _world.small_life, _world.wayfarers, _world.water_life]:
		node.enabled = false
	_world.clock.running = false
	_world.creative.god = true
	_boats = _world.boats



func _put_at(at: Vector2) -> void:
	_world.player.position = at
	_world.map.update(_world.world_to_cell(at))
	_world.refresh_view()
	_world.seabed.finish()


## Open sea without rocks near it, and a beach beside deep water.
func _open_sea() -> Vector2i:
	return _world.seabed.nearest_deep(_world.world_to_cell(_world.player.position))


func _hold_key(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _go(action: String, seconds: float) -> void:
	_hold_key(action, true)
	for i in int(seconds * 60.0):
		_world.player._physics_process(1.0 / 60.0)
	_hold_key(action, false)


func _in_hand(id: String) -> void:
	var inv: Object = _world.inventory
	if inv.count(id) == 0:
		inv.add(id, 1)
	for i: int in inv.slots.size():
		if inv.slots[i] != null and inv.slots[i][0] == id:
			if i < 9:
				inv.select(i)
			else:
				inv.move(i, inv.selected)
			return


func _run() -> void:
	_state = root.get_node("GameState")
	SaveSystem.base = "user://boats_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://boats_test.cfg"
	Totals.path = "user://boats_test_totals.json"
	await _start()
	_world.player.set_physics_process(false)
	_world.creative.costless = false
	root.get_node("GameState").creative = false
	var crafting: Variant = load("res://crafting.gd")
	crafting.costless = false
	_world.stats.invincible = false
	_world.controls.mouse_aim = false
	var inv: Object = _world.inventory

	print("Launching")
	# from a beach: walk along the coast until a cargo ship fits near it
	var shore := Vector2i.MAX
	var spawn: Vector2i = _world.map.spawn
	for ring in range(0, 12):
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				var cell := spawn + Vector2i(x, y) * 7
				if shore != Vector2i.MAX or maxi(absi(x), absi(y)) != ring or _world.get_tile(cell) != _world.T.SAND:
					continue
				for i in range(1, 7):
					var at := cell + Vector2i(i, 0)
					if _world.get_tile(at) == _world.T.WATER and _world.is_walkable(_world.cell_to_world(at + Vector2i.LEFT)) and _boats.fits(_world.cell_to_world(at + Vector2i(4, 0)), Vector2(30, 13)):
						shore = at + Vector2i.LEFT
						break
	_check(shore != Vector2i.MAX, "a beach with deep water beside it")
	for kind: String in ["canoe", "sailing_boat", "cargo_ship"]:
		_put_at(_world.cell_to_world(shore))
		_world.player.facing = Vector2i.RIGHT
		_in_hand(kind)
		_check(_world.controls.secondary() and _state.boating and _boats.mine().get("kind", "") == kind and inv.count(kind) == 0, "%s: right click water launches and boards it" % kind)
		var boat: Dictionary = _boats.mine()
		_check(_boats.fits(boat["at"], _world.player.hull) and boat["hold"].size() == {"canoe": 9, "sailing_boat": 18, "cargo_ship": 45}[kind], "it lies in water and has its hold")
		_world.player.facing = Vector2i.LEFT
		_world.controls.secondary()
		_check(not _state.boating and _state.boat == 0 and _world.is_walkable(_world.player.position), "right click land: ashore")
		_boats.update(0.1)
		_check(_boats._shown.has(boat["id"]) and boat["at"].distance_to(_world.player.position) < 90.0, "the boat stays where it was")
		_check(_boats.near(boat["at"], 4.0) == boat, "and can be found")
		_boats.board(boat)
		_boats.update(0.1)
		_check(_state.boat == boat["id"] and not _boats._shown.has(boat["id"]) and _world.player.position == boat["at"], "aboard again")
		_check(_boats.why_keep(boat) == "" and _boats.take_up(boat) and inv.count(kind) == 1 and _state.boats.is_empty() and not _state.boating, "taken out of the water")
		inv.remove(kind, 1)

	print("Sailing")
	var sea := _open_sea()
	_put_at(_world.cell_to_world(sea))
	var gone := {}
	for kind: String in ["canoe", "sailing_boat", "cargo_ship"]:
		var boat: Dictionary = _boats.make(kind, _world.cell_to_world(sea), Vector2i(1, 0))
		_boats.board(boat)
		_go("move_right", 1.0)
		gone[kind] = _world.player._drift.x
		_check(_world.player.boat_way() == Vector2i(1, 0), "%s goes %d px a second" % [kind, gone[kind]])
		var before: Vector2 = _world.player.position
		_world.player._physics_process(1.0 / 60.0)
		_check(_world.player.position.x > before.x, "it doesn't stop at once")
		Input.action_press("move_down")
		_go("move_right", 0.6)
		Input.action_release("move_down")
		_check(_world.player.boat_way() == Vector2i(1, 1), "it points between two directions")
		_boats.leave()
		_state.boats.clear()
		_put_at(_world.cell_to_world(sea))
	_check(gone["sailing_boat"] > gone["canoe"] and gone["canoe"] > gone["cargo_ship"], "the sailing boat is the fastest, the ship the slowest")

	print("Rocks")
	var rock: Vector2i = _world.seabed.nearest_rocks(_world.world_to_cell(_world.player.position))
	_check(rock.x != 2147483647, "there are rocks in the sea")
	var from: Vector2 = _world.cell_to_world(rock) + Vector2(-90, 0)
	_put_at(_world.cell_to_world(rock))
	_check(_world.seabed._rocks.size() > 0 and _world.seabed.is_rock(_world.cell_to_world(rock)), "they are drawn and solid")
	for i in 8:
		if _boats.fits(from, Vector2(20, 9)) :
			break
		from.x += 6.0
	var ship: Dictionary = _boats.make("sailing_boat", from, Vector2i(1, 0))
	_boats.board(ship)
	_world.player._drift = Vector2(190, 0)
	_go("move_right", 0.5)
	var lost: float = 110.0 - ship["health"]
	_check(lost > 10.0 and _world.player.position.x < _world.cell_to_world(rock).x - 20.0, "running into one at speed costs %d of 110" % lost)
	_check(_world.stats.health == 100.0, "you are unhurt")
	ship["health"] = 110.0
	ship["parts"].append("plates")
	_boats._pause = 0.0
	_world.player.position = from
	_world.player._drift = Vector2(190, 0)
	_go("move_right", 0.5)
	_check(110.0 - ship["health"] < lost * 0.7, "copper plates soften it")
	ship["parts"].clear()

	print("Sharks")
	_world._take_hit(14.0, _world.player.position + Vector2(20, 0))
	_check(_world.stats.health == 100.0 and ship["health"] < 110.0, "a bite lands on the boat")

	print("Repair and building in")
	ship["health"] = 50.0
	inv.add("wood", 20)
	inv.add("resin", 20)
	var wood: int = inv.count("wood")
	_check(_boats.repair(ship) and ship["health"] == 70.0 and inv.count("wood") == wood - 3, "3 wood and 1 resin mend 20")
	_check(not _boats.build_in(ship, "plates"), "no plates without copper")
	for id: String in ["copper_ingot", "resin", "iron_ingot", "silk_cloth", "rope", "glass", "wood"]:
		inv.add(id, 40)
	for part: String in ["speed", "plates", "room", "lamp"]:
		_check(_boats.build_in(ship, part) and part in ship["parts"], "%s built in" % part)
	_check(not _boats.build_in(ship, "room") and ship["hold"].size() == 27, "once each, 27 slots")
	_check(ship["health"] == 125.0 and load("res://boat_defs.gd").most_health(ship) == 165.0, "plates add health")
	_check(absf(_world.player._boat.pace - 3.0) < 0.01, "a silk sail is faster")

	print("The hold")
	_world.boat_menu.open(ship)
	_check(_world.boat_menu.is_open, "its page opens")
	_world.boat_menu._hold.pressed.emit()
	_check(_world.storage_menu.is_open and not _world.boat_menu.is_open and _world.storage_menu.slots().size() == 27, "the hold opens")
	inv.add("coral", 7)
	_check(_world.storage_menu.put("coral", 7) == 7 and inv.count("coral") == 0, "you can put things in")
	_world.storage_menu.sort_chest()
	_check(ship["hold"].size() == 27 and _world.storage_menu.contents() == {"coral": 7}, "sorting keeps its size")
	_world.storage_menu.set_open(false)
	_check(_boats.why_keep(ship) == "Empty the hold first", "a full boat stays in the water")
	_check(_state.storage.is_empty() or not _state.storage.has(Vector2i.ZERO), "no chest was touched")

	print("Diving beside it")
	var where: Vector2 = ship["at"]
	_check(_world.diving.dive() and _state.boat == 0 and _state.diving, "you leave it to dive")
	_world.player.position = where + Vector2(300, 0)
	inv.remove("raft", inv.count("raft"))
	_check(not _world.diving.come_up(), "far from it you can't come up")
	_world.player.position = where + Vector2(24, 6)
	_check(_world.diving.come_up() and _state.boat == ship["id"] and not _state.diving and _state.boating, "beside it you climb in")

	print("Saving")
	ship["way"] = Vector2i(-1, 1)
	_world.player._boat.heading = Vector2i(-1, 1)
	_check(_world._saver.save(), "saved")
	var at: Vector2 = _world.player.position
	_world.queue_free()
	await _ticks(3)
	_check(_state.load_game() == "", "loaded")
	_state.pending_load = true
	_world = load("res://main.tscn").instantiate()
	root.add_child(_world)
	await _ticks(4)
	for node in [_world.spawner, _world.animals, _world.small_life, _world.wayfarers, _world.water_life]:
		node.enabled = false
	_boats = _world.boats
	inv = _world.inventory
	_world.player.set_physics_process(false)
	_world.stats.invincible = false
	ship = _boats.mine()
	_check(ship.get("kind", "") == "sailing_boat" and _world.player.boating and _world.player.position.distance_to(at) < 1.0, "a new start puts you back on it")
	if ship.is_empty():
		_end()
		return
	_check(ship["parts"].size() == 4 and ship["hold"].size() == 27 and ship["hold"].any(func(slot: Variant) -> bool: return slot != null and slot[0] == "coral" and slot[1] == 7), "with all in it")
	_check(_world.player._boat.kind == "sailing_boat" and _world.player._boat.front.visible, "and it looks like it")

	print("Going down")
	_world.stats.health = 100.0
	_boats.hurt(ship, 1000.0)
	_check(ship["sunk"] and _state.boat == 0 and _state.boating and _world.player._boat.kind == "", "it sinks, you hold on to its planks")
	_check(_world.stats.health == 100.0 and _boats.near(ship["at"], 5.0).is_empty(), "nobody boards it again")
	_boats.update(0.1)
	_check(_boats._shown.has(ship["id"]), "you see it below")
	_check(_world.diving.dive(), "you dive after it")
	_world.controls.mouse_aim = false
	_world.player.position = ship["at"] + Vector2(-20, 0)
	_world.player.facing = Vector2i.RIGHT
	_check(_boats.open_sunk(_world.world_to_cell(ship["at"])) and _world.storage_menu.is_open, "its hold opens under water")
	_check(int(_world.storage_menu.contents().get("coral", 0)) == 7 and int(_world.storage_menu.contents().get("wood", 0)) == 30, "the cargo and some of its wood are there")
	_world.storage_menu.take_all()
	_boats.update(0.1)
	_check(_state.boats.size() == 1, "it stays while you look")
	for id: String in _world.storage_menu.contents():
		_world.storage_menu.boat["hold"].fill(null)
	_world.storage_menu.set_open(false)
	_boats.update(0.1)
	_check(_state.boats.is_empty(), "an empty wreck is gone")

	print("On the map")
	_state.boats.clear()
	_boats.make("canoe", _world.player.position, Vector2i(1, 0))
	var holdings: Variant = load("res://holdings.gd")
	_check(holdings.all(_world, _world.world_to_cell(_world.player.position)).any(func(one: Variant) -> bool: return one.parts.has("boat")), "the map lists your boats")
	_end()


func _end() -> void:
	SaveSystem.delete()
	print("RESULT: " + ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(0 if _failures == 0 else 1)
