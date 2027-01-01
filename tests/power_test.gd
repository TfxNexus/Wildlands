extends SceneTree
## Wheels, mills, panels, burners, batteries, wires, switches and lamps (3.2, D-152).
## Run: godot --headless --path . -s tests/power_test.gd

var _failures := 0
var _world
var _state: Node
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


func _put(id: String, cell: Vector2i) -> void:
	_world.building.put(id, cell)


func _wire(from: Vector2i, to: Vector2i) -> void:
	for x in range(mini(from.x, to.x), maxi(from.x, to.x) + 1):
		for y in range(mini(from.y, to.y), maxi(from.y, to.y) + 1):
			_power.lay(Vector2i(x, y))


## Takes away all that stands on the meadow, and the wires.
func _clear() -> void:
	for cell: Vector2i in _state.wires.keys():
		_state.wires.erase(cell)
	for x in range(-13, 14):
		for y in range(-11, 12):
			if _world.data.at(_at(x, y)) != [_world.T.GRASS, -1, -1]:
				_world.set_place(_at(x, y), [_world.T.GRASS, -1, -1])
				if _world.data.at(_at(x, y))[2] != -1:
					_world.set_tile(_at(x, y), _world.T.GRASS)
	_power._dirty = true
	_power.settle(0.0)


func _run() -> void:
	_state = root.get_node("GameState")
	SaveSystem.base = "user://power_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://power_test.cfg"
	Totals.path = "user://power_test_totals.json"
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
	_power = _world.power
	_here = _world.world_to_cell(_world.player.position)
	_clear()
	await _frames(3)

	print("Things")
	for id: String in ["wire", "water_wheel", "windmill", "burner", "solar_panel", "battery", "power_switch", "electric_lamp", "street_lamp"]:
		_check(ItemDefs.has_item(id) and Crafting.recipes().any(func(r: Dictionary) -> bool: return r["output"].has(id)), "%s can be made" % id)

	print("Wires")
	_hold("wire", 20)
	_check(_world.building.can_place("wire", _at(1, 0)) and _world.building.drag.can_drag("wire"), "a wire goes on open ground, and can be dragged")
	_check(_world.building.drag.start("wire", _at(1, 0)), "a drag begins")
	_world.building.drag.move(_at(6, 3))
	_check(_world.building.drag.finish() == 9 and _count("wire") == 11, "round one corner: nine wires")
	_check(_state.wires.has(_at(6, 3)) and _power.net_at(_at(1, 0)) == _power.net_at(_at(6, 3)), "all one line")
	_check(_power._mask(_at(6, 0)) == 12 and _power._mask(_at(1, 0)) == 2, "they join up")
	_check(not _world.building.can_place("wire", _at(1, 0)), "not twice in one place")
	_check(_world.building.drag.undo() and _state.wires.is_empty() and _count("wire") == 20, "Ctrl+Z takes them all back")
	_put("wall", _at(2, 0))
	_check(_power.place(_at(2, 0)) and _world.get_tile(_at(2, 0)) == _world.T.WALL, "under a wall, which stays")
	_world.set_tile(_at(3, 0), _world.T.WATER)
	_check(_power.wire_problem(_at(3, 0)).begins_with("Not on water"), "not on water")
	_put("dock", _at(3, 0))
	_check(_power.wire_problem(_at(3, 0)) == "", "but on a dock")
	_power.place(_at(0, 1))
	_world.player.facing = Vector2i.DOWN
	_world.controls.attack()
	_check(not _state.wires.has(_at(0, 1)) and _count("wire") == 19, "a hit with wire in hand takes one up")
	_power.place(_at(0, 1))
	_hold("axe")
	_world.controls.attack()
	_check(_state.wires.has(_at(0, 1)), "other tools leave it")
	_hold("hammer")
	_world.controls.attack()
	_check(not _state.wires.has(_at(0, 1)) and _count("wire") == 1, "the hammer takes it up too")
	_clear()

	print("Supply and demand")
	_put("windmill", _at(0, -3))
	var mill: float = _state.power[_at(0, -3)]["makes"]
	_check(mill == 4.0 + 2.0 * _world.heights.at(_at(0, -3)), "a windmill makes more up a hill (%s)" % mill)
	_check(not _world.building.can_place("windmill", _at(2, -3)) and _world.building.can_place("windmill", _at(4, -3)), "mills need room")
	_wire(_at(1, -3), _at(7, -3))
	_put("electric_lamp", _at(3, -2))
	_power.settle(1.0)
	_check(not _power.is_lit(_at(3, -2)) and _power.net_at(_at(3, -2)).asked == 0.0, "by day a lamp rests")
	_world.clock.set_clock(2, 0.95)
	_power.settle(1.0)
	_check(_power.is_lit(_at(3, -2)) and _world.lights.torches.has(_at(3, -2)) and _power.column(_at(3, -2)) == 1, "at night it shines")
	_check(_world.lights.torch_lit(_world.cell_to_world(_at(7, -2))) and not _world.lights.torch_lit(_world.cell_to_world(_at(9, -2))), "further than a torch")
	var lamps := [_at(4, -2), _at(5, -2), _at(6, -2), _at(7, -2)]
	for cell: Vector2i in lamps:
		_put("street_lamp", cell)
	_power.settle(1.0)
	_check(is_equal_approx(_power.share(_at(3, -2)), mill / 9.0), "nine wanted, so all get a part (%.2f)" % _power.share(_at(3, -2)))
	_check(_world.lights.torches[_at(3, -2)].get_meta("bright") < 0.99 * CampfireLights.LAMP_ENERGY, "and shine less")
	_check("Too little" in _power.status(_at(3, -2)), "it says so: %s" % _power.status(_at(3, -2)))

	print("Switch")
	_power.take_up(_at(2, -3))
	_put("power_switch", _at(2, -3))
	_power.settle(1.0)
	_check(_power.is_lit(_at(5, -2)), "a closed switch carries on")
	_check(_world.controls.aim.is_usable(_at(2, -3)) and _power.use(_at(2, -3)) and not _power.is_lit(_at(5, -2)) and not _power.is_lit(_at(3, -2)), "right click: dark at once")
	_check(not _world.lights.torches.has(_at(5, -2)), "their light is gone")
	_power.use(_at(2, -3))
	_check(_power.is_lit(_at(5, -2)), "and on again")

	print("Burner")
	_put("burner", _at(1, -2))
	_hold("coal", 9)
	_power.use(_at(1, -2))
	_check(_state.power[_at(1, -2)]["fuel"] == 1200.0 and _count("coal") == 4, "five coal fill it")
	_power.use(_at(1, -2))
	_check(_count("coal") == 4, "no more than fits")
	_power.settle(10.0)
	_check(_power.share(_at(5, -2)) == 1.0 and is_equal_approx(_state.power[_at(1, -2)]["fuel"], 1200.0 - (9.0 - mill) * 10.0), "it burns only what the mill lacks")
	_check(_power.is_moving(_at(1, -2)) and _power.column(_at(1, -2)) == 1, "its fire can be seen")
	_world.clock.set_clock(2, 0.5)
	var fuel: float = _state.power[_at(1, -2)]["fuel"]
	_power.settle(50.0)
	_check(_state.power[_at(1, -2)]["fuel"] == fuel and not _power.is_moving(_at(1, -2)), "by day it goes out and saves its fuel")

	print("Battery and sun")
	_clear()
	_put("solar_panel", _at(0, -3))
	_put("battery", _at(1, -3))
	_put("electric_lamp", _at(2, -3))
	_power.settle(50.0)
	_check(is_equal_approx(_state.power[_at(1, -3)]["charge"], 200.0) and _power.column(_at(1, -3)) == 2, "side by side they join; fifty seconds of sun fill a third")
	_power.settle(1000.0)
	_check(_state.power[_at(1, -3)]["charge"] == 600.0 and _power.column(_at(1, -3)) == 4, "no more than it holds")
	_world.clock.set_clock(2, 0.95)
	_check(_power.sunshine() == 0.0, "no sun at night")
	_power.settle(60.0)
	_check(_power.is_lit(_at(2, -3)) and is_equal_approx(_state.power[_at(1, -3)]["charge"], 540.0), "the battery feeds the lamp")
	_power.settle(600.0)
	_power.settle(1.0)
	_check(_state.power[_at(1, -3)]["charge"] <= 0.01 and not _power.is_lit(_at(2, -3)), "until it is empty")
	_world.clock.set_clock(2, 0.5)
	_state.roofs[_at(0, -3)] = ["thatch_roof", 0, false]
	_power.settle(10.0)
	_check(_power.net_at(_at(0, -3)).made == 0.0, "under a roof there is no sun")
	_state.roofs.erase(_at(0, -3))
	# the same in many small steps or in one: far away and asleep nothing is lost
	_state.power[_at(1, -3)]["charge"] = 0.0
	for i in 100:
		_power.settle(1.0)
	var small: float = _state.power[_at(1, -3)]["charge"]
	_state.power[_at(1, -3)]["charge"] = 0.0
	_power.settle(100.0)
	_check(absf(small - _state.power[_at(1, -3)]["charge"]) < 0.01, "one long step gives the same as many short ones")

	print("Water wheel")
	_world.set_tile(_at(3, 3), _world.T.WATER)
	_check("stands in a river" in _world.building.why_not("water_wheel", _at(3, 3)) and not _world.building.can_place("water_wheel", _at(3, 4)), "not in a puddle you dug, nor on land")
	var river := Vector2i.MAX
	for cell: Vector2i in _world.landmarks.rivers.running:
		if _world.get_tile(cell) == _world.T.WATER and _world.building.can_place("water_wheel", cell):
			river = cell
			break
	_check(river != Vector2i.MAX, "a river near you has room for one (%s)" % str(river - _here))
	if river != Vector2i.MAX:
		_put("water_wheel", river)
		_check(_state.power[river]["makes"] == 8.0 and _power.is_moving(river), "it turns and makes 8")
		_check(_world.is_wet(river) and _world.ground_type(river) == _world.T.WATER, "the water goes on under it")
		_world.building._take_back(river, "water_wheel")
		_check(_world.get_tile(river) == _world.T.WATER and not _state.power.has(river), "taken away, the river is as before")
	var still := Vector2i.MAX
	for x in range(-60, 61):
		for y in range(-60, 61):
			if still == Vector2i.MAX and _world.get_tile(_at(x, y)) == _world.T.WATER and _world.original_tile(_at(x, y)) == _world.T.WATER and not _world.landmarks.rivers.running.has(_at(x, y)):
				still = _at(x, y)
	_check(still == Vector2i.MAX or "stands still" in _world.building.why_not("water_wheel", still), "a lake gives nothing")

	print("Floors and caves")
	_clear()
	for x in range(0, 3):
		_world.set_tile(Levels.on(_at(x, 5), -1), _world.T.CAVE_FLOOR)
	_put("burner", _at(0, 5))
	_state.power[_at(0, 5)]["fuel"] = 500.0
	_power.lay(_at(1, 5))
	_power.lay(Levels.on(_at(1, 5), -1))
	_put("electric_lamp", Levels.on(_at(2, 5), -1))
	_power.settle(10.0)
	_check(_power.is_lit(Levels.on(_at(2, 5), -1)), "wires above each other join: a lamp in the cave, lit by day")
	_check(not _world.lights.torches[Levels.on(_at(2, 5), -1)].visible, "its light stays down there")

	print("Creative mode")
	_world.clock.set_clock(2, 0.95)
	_clear()
	_check(_power.make_line(_here), "a line round you")
	_check(_power.net_at(_at(5, 2)).devices.size() == 8 and _power.is_lit(_at(5, 2)) and _power.is_lit(_at(3, 2)), "all eight joined, and the lamps shine")
	# last: loading swaps the map under the running world
	print("Saving")
	_state.power[_at(3, -3)]["on"] = false
	var wires: Array = _power.wire_rows(_state.wires)
	var rows: Array = _power.to_rows(_state.power)
	_check(_power.wires_from(wires) == _state.wires and _power.from_rows(rows, _state.places) == _state.power, "wires and machines come back as they were")
	_check(_power.from_rows([[1, 1, 0, 1, 5, 5, 5]], {}).is_empty(), "power without a machine is dropped")
	_world._saver.save()
	var before := [_state.wires.duplicate(), _state.power.duplicate(true)]
	_state.wires = {}
	_state.power = {}
	_check(_state.load_game() == "" and _state.wires == before[0] and _state.power.keys() == before[1].keys(), "and from a file")

	await _frames(3)
	print("RESULT: PASS" if _failures == 0 else "RESULT: FAIL (%d)" % _failures)
	_world.queue_free()
	await _frames(2)
	SaveSystem.delete()
	quit(_failures)
