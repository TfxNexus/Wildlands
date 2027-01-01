extends SceneTree
## Conveyors, hoppers, auto-miner, sawmill, auto-furnace, harvester, electric sprinkler (3.2, D-153).
## Run: godot --headless --path . -s tests/machines_test.gd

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


func _clear() -> void:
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
	SaveSystem.base = "user://machines_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://machines_test.cfg"
	Totals.path = "user://machines_test_totals.json"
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
	for id: String in ["conveyor", "hopper", "auto_miner", "sawmill", "auto_furnace", "harvester", "electric_sprinkler"]:
		_check(ItemDefs.has_item(id) and Crafting.recipes().any(func(r: Dictionary) -> bool: return r["output"].has(id)), "%s can be made" % id)

	print("Conveyors")
	_hold("conveyor", 40)
	_belt(_at(1, 0), _at(6, 3))
	_check(_state.belts.size() == 9 and _count("conveyor") == 31, "round one corner: nine")
	_check(_state.belts[_at(1, 0)]["way"] == 1 and _state.belts[_at(5, 0)]["way"] == 1 and _state.belts[_at(6, 0)]["way"] == 2 and _state.belts[_at(6, 3)]["way"] == 2, "they run along the drag")
	_check(_m._bend(_at(6, 0), 2) != 0 and _m._bend(_at(3, 0), 1) == 0, "and bend at the corner")
	_put("storage", 6, 4)
	_check(_m.hand_to(_at(1, 0), "stone", 0, 1) and not _m.hand_to(_at(1, 0), "stone", 0, 1), "one thing each")
	_pass(6.0)
	_check(_in_chest(6, 4) == {"stone": 1} and _state.belts[_at(6, 3)]["id"] == "", "it arrives in the chest")
	_world.drops.spawn("wood", 3, 0, _world.cell_to_world(_at(2, 0)))
	_pass(8.0)
	_check(_in_chest(6, 4).get("wood", 0) == 3, "what you throw on it rides along")
	_state.store_rules[_at(6, 4)] = "food"
	_m.hand_to(_at(1, 0), "coal", 0, 1)
	_pass(8.0)
	_check(_state.belts[_at(6, 3)]["id"] == "coal", "a chest for food takes no coal: it waits")
	_hold("")
	_check(_m.use(_at(6, 3)) and _count("coal") == 1, "you can take it off")
	_state.store_rules.clear()
	_hold("conveyor", 20)
	_belt(_at(3, 0), _at(3, -3))
	_check(_state.belts[_at(3, 0)]["way"] == 0 and _state.belts[_at(3, -3)]["way"] == 0, "a drag from a conveyor turns that too")
	_check(_world.building.drag.undo() and _state.belts[_at(3, 0)]["way"] == 1 and not _state.belts.has(_at(3, -1)) and _count("conveyor") == 20, "Ctrl+Z takes both back")
	_check(_world.furniture.turn(_at(3, 0)) and _state.belts[_at(3, 0)]["way"] == 2, "R turns it")
	_check("conveyor" in _world.building.why_not("furnace", _at(2, 0)), "nothing is built on one")
	_check(_m.line_problem(_at(6, 4)) != "" and _m.line_problem(_at(0, 2)) == "", "and it doesn't go through a chest")
	_check(_m.push(_world.cell_to_world(_at(1, 0))).x > 0.0 and _m.push(_world.cell_to_world(_at(0, 3))) == Vector2.ZERO, "it carries you along")
	_power.lay(_at(2, 0))
	_hold("hammer")
	_world.player.facing = Vector2i.RIGHT
	_world.controls.attack()
	_check(not _state.belts.has(_at(1, 0)) and _count("conveyor") == 1, "the hammer takes one up")
	_clear()
	for spot: Array in [[1, 1, 1], [2, 1, 2], [2, 2, 3], [1, 2, 0]]:
		_state.belts[_at(spot[0], spot[1])] = {"way": spot[2], "id": "stone" if spot[2] == 1 else "", "quality": 0, "at": 0.0, "from": spot[2]}
	_pass(10.0)
	_check(_state.belts.values().filter(func(b: Dictionary) -> bool: return b["id"] == "stone").size() == 1, "in a ring it goes round and round")
	_clear()

	print("Hoppers")
	_put("storage", 1, 1)
	_put("hopper", 2, 1)
	_put("storage", 3, 1)
	_check(_state.machines[_at(2, 1)]["way"] == 1, "it turns its back to the chest")
	_check(_world._chunks.objects[_at(2, 1)].region_rect.position.x == 48.0, "and looks like it")
	_fill(1, 1, {"stone": 5, "ore": 5})
	_pass(8.0)
	_check(_in_chest(3, 1).size() > 0, "it hands on")
	_hold("ore")
	_m.use(_at(2, 1))
	_check(_state.machines[_at(2, 1)]["only"] == "ore" and "Only" in _m.status(_at(2, 1)), "only ore")
	_pass(20.0)
	_check(_in_chest(3, 1).get("ore", 0) == 5 and _in_chest(1, 1).size() <= 1 and not _in_chest(1, 1).has("ore"), "nothing else goes through now")
	_clear()

	print("Auto-miner and sawmill")
	for x in [2, 3, 4, 5]:
		_world.set_tile(_at(x, -4), TileDefs.id_of("ORE") if x < 5 else TileDefs.id_of("COAL"))
		_world.set_tile(_at(x, 4), _world.T.FOREST)
	_put("auto_miner", 3, -3)
	_put("sawmill", 3, 3)
	_check(_state.machines[_at(3, -3)]["finds"] == {"ore": 3, "coal": 1}, "it finds what lies in reach")
	_check(_state.machines[_at(3, 3)]["finds"].values().reduce(func(a: int, b: int) -> int: return a + b, 0) == 4, "and the saw four trees")
	_pass(10.0)
	_check(_state.machines[_at(3, -3)]["out"].is_empty() and "No power" in _m.status(_at(3, -3)), "without power nothing happens")
	_put("burner", 1, -3)
	_state.power[_at(1, -3)]["fuel"] = 1200.0
	_power.lay(_at(2, -3))
	_pass(17.0)
	_check(_state.machines[_at(3, -3)]["out"].size() == 2 and _m.is_working(_at(3, -3)), "one piece every eight seconds")
	_check(absf(1200.0 - _state.power[_at(1, -3)]["fuel"] - 3.0 * 17.0) < 3.1, "for 3 power")
	_pass(60.0)
	var fuel: float = _state.power[_at(1, -3)]["fuel"]
	_check(_state.machines[_at(3, -3)]["out"].size() == 6 and "Full" in _m.status(_at(3, -3)), "full, it stops")
	_pass(20.0)
	_check(_state.power[_at(1, -3)]["fuel"] == fuel, "and burns nothing more")
	_put("storage", 4, -3)
	_pass(4.0)
	_check(_in_chest(4, -3).values().reduce(func(a: int, b: int) -> int: return a + b, 0) == 6, "a chest beside it takes all")
	_check(_world.get_tile(_at(2, -4)) == TileDefs.id_of("ORE"), "the ore is still there")
	_world.set_tile(_at(5, -4), _world.T.GRASS)
	_check(not _state.machines[_at(3, -3)]["finds"].has("coal"), "what you mine yourself it has no more")
	# half the power, half the speed
	_state.power[_at(1, -3)]["makes"] = 1.5
	_pass(1.0)
	_state.machines[_at(3, -3)]["work"] = 0.0
	_pass(4.0)
	_check(absf(_state.machines[_at(3, -3)]["work"] - 1.5) < 0.3, "half the power and three places to dig: slower (%.2f)" % _state.machines[_at(3, -3)]["work"])
	_clear()

	print("Auto-furnace")
	_put("burner", 1, 2)
	_state.power[_at(1, 2)]["fuel"] = 1200.0
	_put("auto_furnace", 2, 2)
	_put("storage", 3, 2)
	_hold("ore", 4)
	_m.use(_at(2, 2))
	_hold("wood", 4)
	_m.use(_at(2, 2))
	_check(_state.machines[_at(2, 2)]["in"] == {"ore": 4, "wood": 4} and _count("wood") == 0, "filled by hand")
	_pass(16.0)
	_check(_in_chest(3, 2) == {"iron_ingot": 2}, "two iron ingots")
	for id: String in ["copper_ore", "copper_ore", "tin_ore", "tin_ore", "birch_log", "pine_log"]:
		_m.hand_to(_at(2, 2), id, 0, 1)
	_pass(20.0)
	_check(_in_chest(3, 2).get("copper_ingot", 0) == 1 and _in_chest(3, 2).get("tin_ingot", 0) == 1, "any wood will do: %s" % _in_chest(3, 2))
	_m.hand_to(_at(2, 2), "feather", 0, 1)
	for i in 10:
		_m.hand_to(_at(2, 2), "coal", 0, 1)
	_pass(5.0)
	_check(_in_chest(3, 2).get("feather", 0) == 1 and _in_chest(3, 2).get("coal", 0) == 2, "what it can't use goes on, so nothing jams")
	_state.belts[_at(1, 1)] = {"way": 2, "id": "coal", "quality": 0, "at": 0.0, "from": 2}
	_state.power[_at(1, 2)]["fuel"] = 100.0
	_pass(2.0)
	_check(_state.power[_at(1, 2)]["fuel"] > 300.0, "a conveyor feeds a burner")
	_clear()

	print("Fields")
	_put("burner", 0, 3)
	_state.power[_at(0, 3)]["fuel"] = 1200.0
	_put("harvester", 1, 3)
	_put("electric_sprinkler", 1, 4)
	_put("storage", 1, 2)
	for x in range(2, 5):
		_world.field_things._plant(_at(x, 3), "wheat")
		_state.farm[_at(x, 3)]["grown"] = 9999.0
		_state.farm[_at(x, 3)]["wet"] = 0.0
	_pass(1.0)
	_check(_state.sprinklers[_at(1, 4)] == 1, "the sprinkler has power")
	_pass(20.0)
	_check(_in_chest(1, 2).get("wheat", 0) >= 3 and _world.farm.crop_at(_at(2, 3)) == "wheat" and not _world.farm.is_ripe(_at(2, 3)), "reaped, stored and sown again: %s" % _in_chest(1, 2))
	_world.field_things.advance(1.0)
	_check(_world.farm.is_wet(_at(3, 3)) and _state.sprinklers[_at(1, 4)] == 1, "it waters without a can")
	_state.power[_at(0, 3)]["fuel"] = 0.0
	_pass(1.5)
	_check(_state.sprinklers[_at(1, 4)] == 0 and not _world.field_things.use(_at(1, 4)) and _m.use(_at(1, 4)), "no power, no water")
	_clear()

	print("Creative mode")
	_check(_m.make_line(_here), "a machine line round you")
	_pass(90.0)
	_check(_in_chest(4, -1).get("iron_ingot", 0) >= 1, "it makes iron by itself: %s" % _in_chest(4, -1))
	_check(_power.net_at(_at(5, 4)).share > 0.95, "with power enough")

	# last: loading swaps the map under the running world
	print("Saving")
	var before := [_state.belts.duplicate(true), _state.machines.duplicate(true)]
	_world._saver.save()
	_state.belts = {}
	_state.machines = {}
	_check(_state.load_game() == "" and _state.belts.size() == before[0].size() and _state.machines.size() == before[1].size(), "it loads")
	_check(_state.belts == before[0], "conveyors with what lies on them")
	_check(_state.machines == before[1], "and machines with what is in them")
	_check(not SaveSystem._are_machines([[1, 2]], []) and _m.from_rows([[1, 1, 0, {}]], {}).is_empty(), "nonsense is thrown out")
	await _frames(3)
	print("RESULT: PASS" if _failures == 0 else "RESULT: FAIL (%d)" % _failures)
	_world.queue_free()
	await _frames(2)
	SaveSystem.delete()
	quit(_failures)
