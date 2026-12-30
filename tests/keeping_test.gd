extends SceneTree
## Animals you keep: houses, feed, water, produce, young, taming, bees and rich soil (2.9, D-135).
## Run: godot --headless --path . -s tests/keeping_test.gd

const DAY := 240.0

var _failures := 0
var _world
var _state: Node
var _keep
# loaded in _run(): classes that know GameState can't be named here
var _keepings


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


func _run() -> void:
	_keepings = load("res://keeping.gd")
	_state = root.get_node("GameState")
	SaveSystem.base = "user://keeping_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://keeping_test.cfg"
	Totals.path = "user://keeping_test_totals.json"
	GameSettings.load_once()
	load("res://drops.gd").instant = true
	root.size = Vector2i(1440, 810)

	print("Data")
	var bad := []
	for id: String in _keepings.data()["feed"].keys() + _keepings.TILES.keys() + _keepings.ITEMS.keys():
		if not ItemDefs.has_item(id):
			bad.append(id)
	for kind: Dictionary in _keepings.kinds().values():
		if not ItemDefs.has_item(kind["gives"]) or TileDefs.id_of(kind["house"]) < 0:
			bad.append(kind["name"])
		for sheet: String in kind["looks"] + [kind["small"]]:
			if not ResourceLoader.exists("res://assets/art/creatures/%s.png" % sheet):
				bad.append(sheet)
	_check(bad.is_empty(), "everything in keeping.json exists %s" % [bad])

	_world = load("res://main.tscn").instantiate()
	_world.world_seed = 12345
	root.add_child(_world)
	await _frames(5)
	_world.spawner.enabled = false
	_world.animals.enabled = false
	_world.clock.running = false
	_world.clock.set_clock(2, 0.4)
	_world.stats.invincible = true
	_world.controls.mouse_aim = false
	_world.set_process(false)   # time only goes by when this test says so
	_keep = _world.keeping
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	for x in range(-12, 13):
		for y in range(-9, 10):
			_world.set_place(here + Vector2i(x, y), [_world.T.GRASS, -1, -1])
	await _frames(3)

	print("Houses")
	_check(_world.building.why_not("hen_house", here + Vector2i(1, -2)) == "", "a hen house can stand on grass: %s" % _world.building.why_not("hen_house", here + Vector2i(1, -2)))
	_check(_world.building.why_not("hen_house", Levels.on(here, -1)) != "", "but not underground")
	for spot: Array in [["hen_house", Vector2i(-3, -3)], ["goat_shed", Vector2i(3, -3)], ["trough", Vector2i(0, -1)], ["hive", Vector2i(5, 2)]]:
		_hold(spot[0])
		_world.building.put(spot[0], here + spot[1])
		_check(_keep.stall(here + spot[1]) != "" and _state.stalls.has(here + spot[1]), "%s stands" % spot[0])
	var coop: Vector2i = here + Vector2i(-3, -3)
	var shed: Vector2i = here + Vector2i(3, -3)
	var trough: Vector2i = here + Vector2i(0, -1)
	var hive: Vector2i = here + Vector2i(5, 2)

	print("Hens")
	for i in 2:
		_hold("hen")
		_check(_keep.use(here + Vector2i(-2, 1 + i)) and _world.inventory.count("hen") == 0, "you set a hen down")
	_check(_state.kept.size() == 2 and _state.kept.all(func(one: Dictionary) -> bool: return one["home"] == coop), "both move into the house")
	_keep._look = 0.0
	await _frames(3)
	_check(_keep.pets().size() == 2, "you see them")
	_check(not _world.creatures().has(_keep.pets()[0]), "a swing can't hit them")
	_keep.advance(DAY * 0.5)
	_check(_state.stalls[coop]["egg"] == 0.0, "no egg after half a day")
	_keep.advance(DAY * 0.6)
	_check(_state.stalls[coop]["egg"] == 2.0, "an egg each after a day (%s)" % _state.stalls[coop]["egg"])
	_keep.advance(DAY * 5)
	var eggs: float = _state.stalls[coop]["egg"]
	_check(eggs == 2.0 and _state.kept.size() == 2 and _keep.need(_state.kept[0]) == "water", "without a full trough they stop, and nobody dies (%s)" % eggs)

	print("Trough")
	_hold("wheat", 20)
	_check(_keep.use(trough) and _state.stalls[trough]["feed"] == 24.0 and _world.inventory.count("wheat") == 14, "wheat fills it: %s" % _state.stalls[trough]["feed"])
	_state.can = 12
	_hold("watering_can")
	_check(_keep.use(trough) and _state.stalls[trough]["water"] == 12.0 and _state.can == 0, "a can pours in 12 (%s, %s, %s)" % [_state.stalls[trough], _state.can, _world.inventory.held()])
	_hold("water", 9)
	_check(_keep.use(trough) and _state.stalls[trough]["water"] == 24.0 and _world.inventory.count("water") == 3, "bottles as well")
	_check(_keep.column(trough) == 8, "it looks full")
	_keep.advance(DAY + 1.0)
	_check(_state.stalls[coop]["egg"] >= 4.0 and _state.stalls[trough]["feed"] < 24.0, "they eat and lay again")
	_hold("")
	_keep.use(coop)
	_check(_world.inventory.count("egg") >= 4 and _world.inventory.count("manure") >= 1 and _state.stalls[coop]["egg"] < 1.0, "eggs and manure come out of the house")
	_state.stalls[trough]["feed"] = 24.0
	_state.stalls[trough]["water"] = 24.0
	_keep.advance(DAY * 4.2)
	_check(_state.kept.size() == 3 and not _keepings.is_grown(_state.kept[2]), "a chick hatches after four good days")
	_state.stalls[trough]["feed"] = 24.0
	_state.stalls[trough]["water"] = 24.0
	_keep.advance(DAY * 3.2)
	_check(_keepings.is_grown(_state.kept[2]), "and grows up")
	for i in 6:
		_state.stalls[trough]["feed"] = 24.0
		_state.stalls[trough]["water"] = 24.0
		_keep.advance(DAY * 4)
	_check(_state.kept.size() == 4, "never more than there is room for (%d)" % _state.kept.size())

	print("Goats")
	_hold("berries", 40)
	var wild = _world.animals.spawn_at(here + Vector2i(1, 0), "goat")
	_check(wild != null, "a wild goat")
	wild.set_physics_process(false)
	wild.position = _world.cell_to_world(here + Vector2i(1, 0))
	var tries := 0
	while _state.kept.size() == 4 and tries < 80:
		_hold("berries", 40)
		_keep.use(here + Vector2i(1, 0))
		tries += 1
	var goat: Dictionary = _state.kept.back()
	_check(goat["kind"] == "goat" and goat["home"] == shed and tries < 80, "feeding tames it (%d berries)" % tries)
	await _frames(2)
	_check(_world.animals.animals().is_empty(), "the wild one is gone")
	_state.stalls[trough]["feed"] = 24.0
	_state.stalls[trough]["water"] = 24.0
	_keep.advance(DAY * 1.5)
	_check(_keep.can_milk(goat) and _keep.need(goat) == "milk", "it gives milk")
	_keep._look = 0.0
	await _frames(3)
	var pet = _keep.pets().filter(func(one) -> bool: return is_same(one.one, goat))[0]
	pet.set_physics_process(false)
	pet.position = _world.cell_to_world(here + Vector2i(0, 1))
	for one in _keep.pets():
		if one != pet:
			one.set_physics_process(false)
			one.position = _world.cell_to_world(here + Vector2i(-8, 6))
	_hold("")
	_keep.use(here + Vector2i(0, 1))
	_check(_world.inventory.count("milk") == 1 and not _keep.can_milk(goat), "milked by hand")
	_hold("rope")
	_keep.use(here + Vector2i(0, 1))
	_check(_world.inventory.count("goat") == 1 and _world.inventory.count("rope") == 1 and _state.kept.size() == 4, "a rope takes it along")
	_hold("goat")
	_keep.use(here + Vector2i(1, 1))
	_check(_state.kept.size() == 5 and _state.kept.back()["home"] == shed, "and it moves back in")

	print("Night")
	_world.clock.set_clock(2, 0.95)
	_keep._look = 0.0
	await _frames(3)
	for one in _keep.pets():
		one.position = _keep.door(one.one["home"])
		one._physics_process(0.1)
	_check(_keep.pets().size() == 5 and _keep.pets().all(func(one) -> bool: return one.in_bed and not one.visible), "they sleep in their house")
	_check(_keep.column(coop) == 1, "and look out of it")
	_world.clock.set_clock(3, 0.4)
	for one in _keep.pets():
		one._physics_process(0.1)
	_check(_keep.pets().all(func(one) -> bool: return one.visible), "and come out in the morning")

	print("Bees")
	_state.stalls[hive]["honey"] = 0.0
	_keep.advance(480.0)
	var slow: float = _state.stalls[hive]["honey"]
	var bed: Vector2i = here + Vector2i(5, 4)
	for i in 3:
		_world.farm.till(bed + Vector2i(i, 0))
		_state.farm[bed + Vector2i(i, 0)]["crop"] = "tulip"
		_state.farm[bed + Vector2i(i, 0)]["grown"] = 9999.0
	_state.stalls[hive]["honey"] = 0.0
	_keep.advance(480.0)
	_check(_state.stalls[hive]["honey"] > slow * 2.0, "flowers make honey faster (%.2f, %.2f)" % [slow, _state.stalls[hive]["honey"]])
	_state.stalls[hive]["honey"] = 2.5
	_hold("")
	_keep.use(hive)
	_check(_world.inventory.count("honey") == 2, "you take the honey")

	print("Soil")
	var field: Vector2i = here + Vector2i(-6, 4)
	_world.farm.till(field)
	_state.farm[field]["crop"] = "wheat"
	var plain: float = _world.farm.speed(field)
	_hold("manure")
	_world.farm.use(field)
	var better: float = _world.farm.speed(field)
	_hold("compost")
	_world.farm.use(field)
	_check(better > plain and _world.farm.speed(field) > better and _world.inventory.count("compost") == 0, "manure helps, compost more")
	_state.farm[field]["grown"] = 9999.0
	_world.farm.harvest(field)
	_check(_state.farm[field]["rich"] == 0, "the harvest uses it up")
	_check(_world.farm.speed(bed) >= 1.1, "bees help what grows near them")

	print("Saving")
	_state.farm[field]["rich"] = 2
	_state.stalls[trough]["feed"] = 7.0
	var kept: Array = _state.kept.duplicate(true)
	_world._saver.save() if _world._saver.has_method("save") else _world.flow.autosave()
	_check(_state.load_game() == "", "the save loads")
	_check(_state.kept.size() == kept.size() and _state.kept[0]["name"] == kept[0]["name"] and _state.kept[0]["home"] == coop, "the animals are in it")
	_check(_state.stalls[trough]["feed"] == 7.0 and _state.farm[field]["rich"] == 2, "and the feed and the soil")
	_world.data.places = _state.places
	_world.inventory = _state.inventory

	print("Taking it down")
	_world.set_place(coop, [_world.T.GRASS, -1, -1])
	_check(not _state.stalls.has(coop) and not _keepings.has_home(_state.kept[0]) and _keep.need(_state.kept[0]) == "hen_house", "without a house they ask for one")
	_keep.advance(DAY * 3)
	_check(_state.kept.size() == 5, "and stay")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)
