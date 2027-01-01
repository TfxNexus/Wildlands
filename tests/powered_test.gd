extends SceneTree
## Doors, plates, lifts, carts and traps on power (3.2, D-154).
## Run: godot --headless --path . -s tests/powered_test.gd

var _failures := 0
var _world
var _state: Node
var _m
var _power
var _here: Vector2i


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	_failures += int(not ok)


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _hold(id: String, amount: int = 1) -> void:
	var bag: Dictionary = _world.inventory.all()
	for other: String in bag:
		_world.inventory.remove(other, bag[other])
	_world.inventory.select(0)
	if id != "":
		_world.inventory.add(id, amount)


func _count(id: String) -> int:
	return _world.inventory.count(id)


func _at(x: int, y: int) -> Vector2i:
	return _here + Vector2i(x, y)


func _put(id: String, x: int, y: int) -> void:
	_world.building.put(id, _at(x, y))


func _belt(from: Vector2i, to: Vector2i) -> void:
	_world.building.drag.start("conveyor", from)
	_world.building.drag.move(to)
	_world.building.drag.finish()


func _in_chest(x: int, y: int) -> Dictionary:
	return ChestSlots.totals(_state.storage.get(_at(x, y), []))


func _fill(x: int, y: int, things: Dictionary) -> void:
	var slots := ChestSlots.empty()
	for id: String in things:
		ChestSlots.add(slots, id, things[id], 0)
	_state.storage[_at(x, y)] = slots


func _pass(seconds: float) -> void:
	for i in int(seconds / 0.5):
		_power.advance(0.5)
		_m.advance(0.5)


## Lets carts, doors and plates go on for some seconds too.
func _live(seconds: float) -> void:
	for i in int(seconds / 0.05):
		_power.advance(0.05)
		_m.advance(0.05)
		_world.carts.update(0.05)
		_world.defence.advance(0.05)


func _source(x: int, y: int) -> void:
	_put("burner", x, y)
	_state.power[_at(x, y)]["fuel"] = 1200.0


func _tile(x: int, y: int) -> String:
	return TileDefs.get_def(_world.get_tile(_at(x, y)))["name"]


func _clear() -> void:
	_world.carts.settle()
	_state.belts.clear()
	_state.wires.clear()
	_state.storage.clear()
	for drop: Node in _world.drops.all():
		drop.free()
	for x in range(-13, 14):
		for y in range(-11, 12):
			if _world.data.at(_at(x, y)) != [_world.T.GRASS, -1, -1]:
				_world.set_place(_at(x, y), [_world.T.GRASS, -1, -1])
				if _world.data.at(_at(x, y))[2] != -1:
					_world.set_tile(_at(x, y), _world.T.GRASS)
	_power._dirty = true
	_m._changes += 1


func _run() -> void:
	_state = root.get_node("GameState")
	SaveSystem.base = "user://powered_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://powered_test.cfg"
	Totals.path = "user://powered_test_totals.json"
	GameSettings.load_once()
	load("res://drops.gd").instant = true
	root.size = Vector2i(1440, 810)
	_world = load("res://main.tscn").instantiate()
	_world.world_seed = 12345
	root.add_child(_world)
	await _frames(5)
	_world.spawner.enabled = false
	_world.animals.enabled = false
	_world.small_life.enabled = false
	_world.clock.running = false
	_world.clock.set_clock(2, 0.5)
	_world.controls.mouse_aim = false
	_world.set_process(false)
	_world.survival.set_process(false)
	_m = _world.machines
	_power = _world.power
	_here = _world.world_to_cell(_world.player.position)
	_clear()
	await _frames(3)

	print("Things")
	for id: String in ["electric_door", "pressure_plate", "electric_rails", "shock_trap"]:
		_check(ItemDefs.has_item(id) and Crafting.recipes().any(func(r: Dictionary) -> bool: return r["output"].has(id)), "%s can be made" % id)

	print("Doors")
	_put("electric_door", 2, 2)
	_live(1.0)
	_check(_tile(2, 2) == "ELECTRIC_DOOR" and not _world.is_open(_at(2, 2)), "shut without power")
	_check(not _world.siege.is_weak(_at(2, 2)) and _world.building.is_wall(_at(2, 2)), "raiders can't hack through, and it closes a room")
	_put("power_switch", 3, 2)
	_source(4, 2)
	_live(1.0)
	_check(_tile(2, 2) == "ELECTRIC_DOOR_OPEN" and _world.is_open(_at(2, 2)), "power opens it")
	_check(_world.building.piece_at(_at(2, 2)) == "electric_door" and _state.power.has(_at(2, 2)), "it is still the same door")
	_hold("")
	_power.use(_at(3, 2))
	_live(0.6)
	_check(_tile(2, 2) == "ELECTRIC_DOOR", "the switch shuts it")
	_power.use(_at(2, 2))
	_check(_tile(2, 2) == "ELECTRIC_DOOR_OPEN", "turned round it is open without power")
	_world.player.position = _world.cell_to_world(_at(2, 2))
	_power.use(_at(3, 2))
	_live(1.0)
	_check(_tile(2, 2) == "ELECTRIC_DOOR_OPEN", "it never shuts on you")
	_world.player.position = _world.cell_to_world(_here)
	_live(1.0)
	_check(_tile(2, 2) == "ELECTRIC_DOOR", "but when you are through")
	_world.building.put("iron_wall", _at(6, 6))
	_check(_world.building.can_place("electric_door", _at(6, 6)), "it goes into a wall")
	_clear()

	print("Pressure plate")
	_put("electric_door", 2, 2)
	_put("pressure_plate", 3, 2)
	_source(4, 2)
	_live(1.0)
	_check(_tile(2, 2) == "ELECTRIC_DOOR", "nobody there: shut")
	_world.player.position = _world.cell_to_world(_at(3, 2))
	_live(0.3)
	_check(_tile(2, 2) == "ELECTRIC_DOOR_OPEN" and _power.column(_at(3, 2)) == 1, "you step on it: open")
	_world.player.position = _world.cell_to_world(_here)
	_live(1.5)
	_check(_tile(2, 2) == "ELECTRIC_DOOR_OPEN", "a moment to walk through")
	_live(2.5)
	_check(_tile(2, 2) == "ELECTRIC_DOOR", "then it shuts")
	_power.use(_at(3, 2))
	_check(not _state.power[_at(3, 2)]["on"], "right click doesn't switch a plate")
	_clear()

	print("Carts")
	for x in range(2, 11):
		_put("electric_rails" if x in [2, 10] else "rails", x, 3)
	_check(_world.carts.has_rails(_at(2, 3)) and _world.carts.mask(_at(2, 3)) == 2 and _world.carts.mask(_at(9, 3)) == 10, "they join plain rails")
	_put("storage", 0, 3)
	_put("hopper", 1, 3)
	_put("chest_cart", 2, 3)
	_put("hopper", 11, 3)
	_put("storage", 12, 3)
	for x: int in [1, 11]:
		_state.machines[_at(x, 3)]["way"] = 1
	_fill(0, 3, {"stone": 9})
	_live(9.0)
	_check(_world.carts.is_cart(_world.get_tile(_at(2, 3))) and _in_chest(2, 3).get("stone", 0) >= 5, "without power it stands, and is loaded")
	_source(2, 2)
	for x in range(3, 11):
		_power.lay(_at(x, 2))
	_check(_power.net_at(_at(2, 3)) == _power.net_at(_at(10, 3)), "both ends are on one line")
	_live(3.0)
	_check(_in_chest(2, 3).get("stone", 0) >= 7, "it waits while it is loaded")
	_live(9.0)
	_check(_world.carts.is_cart(_world.get_tile(_at(10, 3))) and not _world.carts.is_cart(_world.get_tile(_at(2, 3))), "then goes to the other end by itself")
	_live(14.0)
	_check(_in_chest(12, 3).get("stone", 0) == 9, "and is unloaded there: %s" % _in_chest(12, 3))
	_live(6.0)
	_check(_world.carts.is_cart(_world.get_tile(_at(2, 3))) or _world.carts._rolling.size() == 1, "and comes back: %s" % _world.carts._stands)
	_clear()
	for x in range(2, 11):
		_put("electric_rails" if x == 5 else "rails", x, 3)
	_put("mine_cart", 2, 3)
	_world.carts.shove(_at(2, 3), Vector2i.RIGHT, 180.0)
	_live(2.0)
	_check(_world.carts.is_cart(_world.get_tile(_at(5, 3))), "electric rails without power stop a cart")
	_source(5, 2)
	_live(6.0)
	_check(_world.carts.is_cart(_world.get_tile(_at(10, 3))), "with power it goes on the way it was going")
	_clear()

	print("Shock traps")
	_put("shock_trap", 3, 3)
	var foe: Creature = _world.spawner.spawn_at(_at(3, 3)) if _world.spawner.has_method("spawn_at") else null
	if foe != null:
		foe.set_physics_process(false)
		foe.set_process(false)
		foe.hp = 100
		_live(1.0)
		_check(foe.hp == 100, "nothing without power")
		_source(4, 3)
		_live(1.0)
		_check(foe.hp == 92, "a shock with power: %d" % foe.hp)
		_check(_world.defence.is_charging(_at(3, 3)) and _power.net_at(_at(3, 3)).asked == 3.0, "then it charges")
		foe.position += Vector2(5, 0)
		_world.defence.advance(0.1)
		_check(foe.position == _world.defence._was[foe.get_instance_id()] and not _world.defence._stunned.is_empty(), "and it can't move")
		_live(3.5)
		_check(foe.hp == 84, "after three seconds again: %d" % foe.hp)
		foe.free()
	else:
		_check(false, "an enemy for the trap")
	_live(5.0)
	_check(_power.net_at(_at(3, 3)).asked == 0.0 and _world.defence.column(_at(3, 3)) == 1, "ready, it takes nothing")
	_world.player.position = _world.cell_to_world(_at(3, 3))
	var hp: int = _world.stats.hp if "hp" in _world.stats else 0
	_live(1.0)
	_check((_world.stats.hp if "hp" in _world.stats else 0) == hp and _world.defence.column(_at(3, 3)) == 1, "you walk over it")
	_world.player.position = _world.cell_to_world(_here)
	_clear()

	print("Lifts")
	var top := _at(4, 4)
	_check(_world.lifts.problem(top) == "", "room for a lift")
	_put("lift", 4, 4)
	var under := Levels.on(top, -1)
	_check(_state.machines.has(top) and _state.machines.has(under) and _power.net_at(top) == _power.net_at(under), "power goes down the shaft")
	_check(_world.lifts.far_end(top) == under and _world.lifts.far_end(under) == top, "and goods from end to end")
	_put("storage", 5, 4)
	_check(_m.hand_to(under, "ore", 0, 0), "ore goes in below")
	_pass(3.0)
	_check(_in_chest(5, 4).is_empty(), "no power: it waits")
	_source(4, 3)
	_pass(3.0)
	_check(_in_chest(5, 4) == {"ore": 1}, "it comes out above, into the chest")
	_world.building.put("lift", under)
	var deep := Levels.on(top, -2)
	_check(_world.lifts.far_end(top) == deep and _world.lifts.far_end(deep) == top and _world.lifts.far_end(under) == top, "three levels: the whole way")
	_check(_power.net_at(top) == _power.net_at(deep), "power too")
	_m.hand_to(top, "wood", 0, 2)
	_pass(2.0)
	_check(_state.machines[deep]["out"] == [["wood", 0]], "down as well")
	_m.hand_to(deep, "coal", 0, 0)
	_pass(2.0)
	_check(_in_chest(5, 4).get("coal", 0) == 1, "and up from the Deeps")
	_hold("")
	_check(not _m.use(top) and not _power.use(top), "right click still rides it")
	var rows: Array = _state.places.keys()
	_check(_power.from_rows([], _state.places).has(top) and _m.from_rows([], _state.places).has(top) and rows.has(top), "lifts of an older save get power")
	_world.set_place(top, [_world.T.GRASS, -1, -1])
	_clear()

	print("Creative mode")
	_check(_power.make_moving(_here + Vector2i(0, 1)), "everything that moves, round you")
	_live(60.0)
	_check(_in_chest(7, -2).get("stone", 0) > 4, "the cart brings stone: %s" % _in_chest(7, -2))

	print("Far away")
	_clear()
	_world.player.position = _world.cell_to_world(_here)
	for x in range(2, 11):
		_put("electric_rails" if x in [2, 10] else "rails", x, 3)
	_put("storage", 0, 3)
	_put("hopper", 1, 3)
	_put("chest_cart", 2, 3)
	_put("hopper", 11, 3)
	_put("storage", 12, 3)
	for x: int in [1, 11]:
		_state.machines[_at(x, 3)]["way"] = 1
	_source(2, 2)
	for x in range(3, 11):
		_power.lay(_at(x, 2))
	_fill(0, 3, {"stone": 12})
	_put("auto_miner", 6, 0)
	_put("electric_door", 4, 0)
	_put("power_switch", 4, 1)
	_put("storage", 7, 0)
	_world.set_tile(_at(6, -1), TileDefs.id_of("ORE"))
	_power.lay(_at(5, 0))
	_power.lay(_at(5, 1))
	_state.power[_at(2, 2)]["fuel"] = 1200.0
	_put("harvester", 7, 6)
	_put("storage", 8, 6)
	_put("electric_sprinkler", 7, 7)
	_source(6, 6)
	_world.field_things._plant(_at(7, 5), "wheat")
	_state.farm[_at(7, 5)]["grown"] = 9999.0
	_state.farm[_at(7, 5)]["wet"] = 0.0
	_world.map.update(_here + Vector2i(900, 0))
	_check(not _world._grid.has(_at(2, 3)) and not _world._grid.has(_at(10, 3)), "the land there is not loaded")
	_live(5.0)   # a door that moves loads its land once
	var loads: int = _world.map.loads
	var began := Time.get_ticks_usec()
	_live(60.0)
	var took := (Time.get_ticks_usec() - began) / 1200000.0
	_check(_in_chest(12, 3).get("stone", 0) == 12, "the cart brings all of it: %s" % _in_chest(12, 3))
	_check(_in_chest(7, 0).get("ore", 0) >= 1, "the miner digs: %s" % _in_chest(7, 0))
	_check(_state.places[_at(4, 0)][2] == TileDefs.id_of("ELECTRIC_DOOR_OPEN"), "the door got its power")
	_check(_world.map.loads == loads, "without loading the land again and again (%d)" % (_world.map.loads - loads))
	_check(took < 3.0, "quickly: %.2f ms a step" % took)
	_world.field_things.advance(2.0)
	_check(_in_chest(8, 6).get("wheat", 0) >= 1 and _world.farm.crop_at(_at(7, 5)) == "wheat" and _world.farm.is_wet(_at(7, 5)), "fields are reaped, sown and watered: %s" % _in_chest(8, 6))
	_check(_state.power[_at(2, 2)]["fuel"] < 1150.0, "and the fuel was burnt")
	_world.map.update(_here)
	_world.map.ensure(_at(2, 3))
	_world.map.ensure(_at(10, 3))
	_check(_world.carts._rolling.size() == 1 or _world.carts.is_cart(_world.get_tile(_at(2, 3))) or _world.carts.is_cart(_world.get_tile(_at(10, 3))), "you come back: the cart is there")

	# last: loading swaps the map under the running world
	print("Saving")
	for i in 200:
		if _world.carts._rolling.size() == 1 and absf(_world.carts._rolling[0].along - 8.0) > 2.0:
			break
		_live(0.1)
	_check(_world.carts._rolling.size() == 1, "a cart is on its way")
	var roll: RefCounted = _world.carts._rolling[0]
	var was := [roll.cell, roll.along, roll.speed]
	_world._saver.save()
	_check(_world.carts._rolling == [roll] and was == [roll.cell, roll.along, roll.speed] and not _world.carts.is_cart(_world.get_tile(roll.cell)), "saving doesn't stop it")
	var before: Dictionary = _state.power.duplicate(true)
	_state.power = {}
	_check(_state.load_game() == "" and _state.power.size() == before.size(), "it loads")
	_check(before.keys().all(func(cell: Vector2i) -> bool: return _state.power[cell]["on"] == before[cell]["on"]), "as it was")
	_check(_state.rolling.size() == 1 and _world.carts.is_cart(WorldData.top(_state.places[Levels.from_row(_state.rolling[0])])), "the save knows where it was going")
	_check(not SaveSystem._is_row([1, 2], 6), "nonsense is thrown out")
	await _frames(3)
	print("RESULT: PASS" if _failures == 0 else "RESULT: FAIL (%d)" % _failures)
	_world.queue_free()
	await _frames(2)
	SaveSystem.delete()
	quit(_failures)
