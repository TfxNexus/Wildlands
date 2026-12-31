extends SceneTree
## Scarecrows and crows, sprinklers, and the greenhouse (2.9, D-137).
## Run: godot --headless --path . -s tests/greenhouse_test.gd

var _failures := 0
var _world
var _state: Node
var _things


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


func _field(cell: Vector2i, crop: String = "carrot", grown: float = 0.6) -> void:
	_world.set_place(cell, [_world.T.GRASS, -1, -1])
	_world.set_tile(cell, TileDefs.id_of("TILLED"))
	_state.farm[cell]["crop"] = crop
	_state.farm[cell]["grown"] = grown * float(_world.farm.rule(crop)["seconds"])


func _run() -> void:
	_state = root.get_node("GameState")
	SaveSystem.base = "user://greenhouse_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://greenhouse_test.cfg"
	Totals.path = "user://greenhouse_test_totals.json"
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
	_world.clock.set_clock(2, 0.4)
	_world.controls.mouse_aim = false
	_world.set_process(false)
	_world.survival.set_process(false)
	_things = _world.field_things
	var farm = _world.farm
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	for x in range(-13, 14):
		for y in range(-11, 12):
			_world.set_place(here + Vector2i(x, y), [_world.T.GRASS, -1, -1])
	await _frames(3)

	print("Things")
	for id: String in ["glass", "glass_wall", "glass_roof", "scarecrow", "sprinkler", "large_sprinkler"]:
		_check(ItemDefs.has_item(id) and Crafting.recipes().any(func(r: Dictionary) -> bool: return r["output"].has(id)), "%s can be made" % id)
	_check(_things.reach_of("scarecrow") == 8 and _things.reach_of("sprinkler") == 1 and _things.reach_of("large_sprinkler") == 2 and _things.reach_of("wall") == 0, "each has its reach")

	print("Sprinklers")
	var at: Vector2i = here + Vector2i(4, 0)
	_hold("sprinkler")
	_check(_world.building.can_place("sprinkler", at), "it stands on open ground")
	_world.building.put("sprinkler", at)
	_check(_state.sprinklers.get(at, -1) == 0 and _things.column(at) == 4, "a new one is empty, and looks it")
	_check(_world.controls.aim.is_usable(at), "it can be used")
	for x in range(-2, 3):
		for y in range(-2, 3):
			if x != 0 or y != 0:
				_field(at + Vector2i(x, y))
	_things.advance(2.0)
	_check(not farm.is_wet(at + Vector2i(1, 1)), "empty, it waters nothing")
	_hold("watering_can")
	_state.can = 5
	_things.use(at)
	_check(_state.sprinklers[at] == 5 and _state.can == 0, "a can pours in what it has")
	_hold("water", 9)
	_things.use(at)
	_check(_state.sprinklers[at] == 12 and _count("water") == 5, "water bottles count double, and no more goes in than fits")
	_check(_things.column(at) == 0, "you see the water in it")
	_hold("")
	_check(_things.use(at) and _state.sprinklers[at] == 12, "with empty hands you only look")
	_things.advance(2.0)
	_check(farm.is_wet(at + Vector2i(1, 1)) and farm.is_wet(at + Vector2i(-1, 0)) and not farm.is_wet(at + Vector2i(2, 0)), "it waters the 8 tiles around it, not further")
	_check(_state.sprinklers[at] == 11, "a round takes one water")
	_things.advance(2.0)
	_check(_state.sprinklers[at] == 11, "wet soil costs nothing")
	_things._process(0.1)
	_check(_things._sprays.has(at), "you see it spray")
	for i in 40:
		_things._process(0.1)
	_check(_things._sprays.is_empty() and _world._chunks.objects[at].region_rect.position.x == 0.0, "and stop")
	farm.advance(301.0)
	_field(at + Vector2i(1, 1), "carrot", 0.1)   # the others may be ripe by now
	_things.advance(2.0)
	_check(_state.sprinklers[at] == 10 and farm.is_wet(at + Vector2i(1, 1)), "dry again, wet again")
	var big: Vector2i = here + Vector2i(-6, 0)
	_world.building.put("large_sprinkler", big)
	for step: Vector2i in [Vector2i(2, 2), Vector2i(-2, 0), Vector2i(3, 0)]:
		_field(big + step)
	_check(_things.fill_all() == 2 and _state.sprinklers[big] == 24, "creative mode fills them all")
	_things.advance(2.0)
	_check(farm.is_wet(big + Vector2i(2, 2)) and farm.is_wet(big + Vector2i(-2, 0)) and not farm.is_wet(big + Vector2i(3, 0)), "the large one reaches two tiles")
	_field(at + Vector2i(1, 0), "carrot", 0.05)
	farm.advance(1.0)
	_things.advance(2.0)
	var young: float = _state.farm[at + Vector2i(1, 0)]["grown"]
	_world.clock.set_clock(2, 0.85)
	_world.sleeping.pass_night()
	_check(_state.farm[at + Vector2i(1, 0)]["grown"] > young + 60.0, "it goes on while you sleep")
	_world.clock.set_clock(3, 0.4)

	print("Crows")
	for cell: Vector2i in _state.farm.keys():
		if maxi(absi(cell.x - at.x), absi(cell.y - at.y)) <= 2:
			_field(cell)
	_check(_things.open_crops().size() >= 6, "there is something to eat (%d)" % _things.open_crops().size())
	for x in 4:
		_field(here + Vector2i(8 + x, 3))
	var sent: int = _things.send_crows()
	_check(sent > 0 and _things._crows.size() == sent, "crows come (%d)" % sent)
	var visit: Array = _things._crows[0]
	var before: float = _state.farm[visit[1]]["grown"]
	for i in 600:
		for one: Variant in _world.small_life.all():
			one.live(0.05)
		_things._live_crows(0.05)
	_check(_state.farm[visit[1]]["grown"] < before and farm.crop_at(visit[1]) != "", "one that is left alone sets a crop back, and no crop dies")
	_check(_things._crows.is_empty(), "then they leave")
	_world.small_life.clear()
	await _frames(2)
	_things.send_crows()
	visit = _things._crows[0]
	before = _state.farm[visit[1]]["grown"]
	for one: Variant in _world.small_life.all():
		_world.small_life.startle(one, _world.player.position)
	_things._live_crows(20.0)
	_check(_things._crows.is_empty() and _state.farm[visit[1]]["grown"] == before, "chased off in time, they eat nothing")
	_world.building.put("scarecrow", here + Vector2i(7, 1))
	_check(_things.is_guarded(here + Vector2i(11, 3)) and not _things.is_guarded(here + Vector2i(-2, 1)), "a scarecrow watches 8 tiles each way")
	for cell: Vector2i in _state.farm.keys():
		if not _things.is_guarded(cell):
			farm.clear(cell)
	_check(_things.open_crops().size() >= 6 and _things.send_crows() == 0, "and no crow comes there")
	_world.small_life.clear()

	print("Greenhouse")
	for x in range(-13, 14):
		for y in range(-11, 12):
			_world.set_place(here + Vector2i(x, y), [_world.T.GRASS, -1, -1])
	Crafting.costless = true
	_check(_things.make_greenhouse(here), "there is room for one")
	Crafting.costless = false
	var inside: Vector2i = here + Vector2i(-2, -6)
	_check(farm.under_glass(inside) and not farm.under_glass(here + Vector2i(-2, 3)), "glass over the crops inside")
	_check(_world.rooms.is_in("greenhouse", inside), "the room knows what it is")
	_field(inside, "rice")
	_field(here + Vector2i(-2, 3), "rice")
	_check(farm.liked(inside) == 2 and farm.speed(inside) > farm.speed(here + Vector2i(-2, 3)), "rice loves it there, and grows faster than outside")
	farm.wet(inside)
	farm.wet(here + Vector2i(-2, 3))
	var start: float = _state.farm[inside]["grown"]
	var fast: float = farm.speed(inside)
	farm.advance(10.0)
	_check(is_equal_approx(_state.farm[inside]["wet"], 295.0) and is_equal_approx(_state.farm[here + Vector2i(-2, 3)]["wet"], 290.0), "the soil dries half as fast")
	_check(is_equal_approx(_state.farm[inside]["grown"], start + 10.0 * fast), "and it grows all the while")
	_check(not inside in _things.open_crops(), "crows can't get at it")
	_check(farm.why_not(inside) != "" and not _world.building.can_place("glass_wall", inside), "nothing is built on a crop")
	for i in 3:
		await _frames(1)
	_check(_world.roofs.group_of(inside) != null and _world.roofs.stands(_world.roofs.group_of(inside)), "the roof stands on glass walls")

	print("Saving")
	var wet_spot: Vector2i = here + Vector2i(0, -5)
	_check(_state.sprinklers.has(wet_spot), "one in the middle of the greenhouse")
	_state.sprinklers[wet_spot] = 7
	_check(_world._saver.save(), "the game saves")
	_state.sprinklers = {}
	_check(_state.load_game() == "", "it loads")
	_check(_state.sprinklers.get(wet_spot, 0) == 7, "and knows how full it was")
	_check(_state.sprinklers.size() == 2, "both of them (%d)" % _state.sprinklers.size())
	_check(_things.from_rows([[1, 1, 0, 5]], {}).is_empty(), "water without a sprinkler is dropped")
	_world.building.restore(wet_spot, [_world.T.GRASS, -1, -1])
	_check(not _state.sprinklers.has(wet_spot), "one that is taken away is forgotten")

	SaveSystem.delete()
	print("RESULT: " + ("PASS" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)
