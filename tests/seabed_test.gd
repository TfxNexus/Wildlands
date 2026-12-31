extends SceneTree
## The bottom of clear water, and taking things from it (3.1, D-146).
## Run: godot --headless --path . -s tests/seabed_test.gd

var _failures := 0
var _world
var _state: Node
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
	_bed = _world.seabed


func _sail(cell: Vector2i) -> void:
	_world.player.position = _world.cell_to_world(cell)
	_world.map.update(cell)
	_state.boating = true
	_world.player.set_boating(true)
	_world.refresh_view()
	_bed.finish()


func _run() -> void:
	_state = root.get_node("GameState")
	SaveSystem.base = "user://seabed_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://seabed_test.cfg"
	Totals.path = "user://seabed_test_totals.json"
	GameSettings.load_once()
	GameSettings.raids = 0
	root.size = Vector2i(1440, 810)
	await _start()
	var items: Object = _world.inventory
	Drops.instant = true

	# --- What is where ---------------------------------------------------------------------------
	_check("reef" in _world.creative.sites() and _world.creative.find_site("reef") and _world.player.boating, "the creative panel sails you to a reef")
	var reef: Vector2i = _world.world_to_cell(_world.player.position)
	_world.refresh_view()
	_bed.finish()
	var found := {}
	var hidden := 0
	for step in _filled(Rect2i(-40, -40, 81, 81)):
		var cell: Vector2i = reef + step
		var kind: String = _bed.thing_at(cell)
		if kind != "":
			found[kind] = found.get(kind, cell)
			hidden += int(_world.get_tile(cell) != _world.T.WATER or (_world.water_depth(cell) > 3 and not _bed.is_bank(cell)))
	_check(["coral", "seaweed", "shell", "starfish", "pebbles", "ripples"].all(func(k: String) -> bool: return found.has(k)), "coral, weed, shells and more: " + ", ".join(found.keys()))
	_check(hidden == 0, "only in water, and never where it is too deep to see")
	_check(found.values().all(func(cell: Vector2i) -> bool: return _bed.thing_at(cell) == _bed.thing_at(cell)), "always the same things")
	var bank: Vector2i = reef
	_check(_bed.is_bank(bank) and _world._chunks._open.deep.get_cell_source_id(bank) == -1, "the water over a sandbank is light")
	var sheet: Texture2D = load("res://assets/art/seabed.png")
	var rows: Array = []
	for def: Dictionary in _bed.defs().values():
		rows.append_array(def["rows"])
	rows = rows.map(func(row: float) -> int: return int(row))
	rows.sort()
	_check(rows == Array(range(sheet.get_height() / 32)), "every picture belongs to one thing")
	for id: String in ["seaweed", "dried_seaweed", "shell", "coral", "pearl", "pearl_ring"]:
		_check(ItemDefs.display_name(id) != id and Icons.texture(id) != null, id + " has a name and an icon")

	# --- Taking them ------------------------------------------------------------------------------------
	var coral: Vector2i = found["coral"]
	_sail(coral + Vector2i.LEFT)
	_check(_bed._things.get_cell_source_id(coral) == 0, "the coral is drawn")
	_world.controls.mouse_aim = false
	_world.player.facing = Vector2i.RIGHT
	for id: String in items.all().keys():
		items.remove(id, items.count(id))
	items.add("rod", 1)
	items.select(0)
	_check(items.held() == "rod" and not _bed.use(coral), "with a rod in your hand you fish")
	items.remove("rod", 1)
	_check(_world.controls.secondary() and items.count("coral") > 0, "right click takes it from the raft")
	_check(_bed.here(coral) == "" and not _bed.has(coral) and _bed._things.get_cell_source_id(coral) == -1, "it is gone from the bottom")
	_check(_world.player.boating, "and you are still aboard")
	var day: float = DayNight.DAY_SECONDS
	_bed.advance(day * 4.0)
	_check(_bed.here(coral) == "", "after four days still")
	_bed.advance(day * 1.5)
	_check(_bed.here(coral) == "coral" and _bed._things.get_cell_source_id(coral) == 0, "after five it has grown back")
	_check(not _bed.has(found["starfish"]) and not _bed.has(found["ripples"]), "some things are only there to look at")
	_state.boating = false
	_world.player.set_boating(false)
	var before: int = items.count("coral")
	_check(_bed.use(coral) and items.count("coral") > before, "from the shore you can take what is in reach too")

	var loads: int = _world.map.loads
	_bed._salt.clear()
	_check(_bed.is_sea(reef) and _world.map.loads == loads, "telling the sea from a pond loads no land")

	# --- In a pond ---------------------------------------------------------------------------------------
	var pond: Vector2i = reef + Vector2i(300, 0)
	_world.map.ensure(pond)
	for step in _filled(Rect2i(-14, -9, 29, 19)):
		_world.set_place(pond + step, [TileDefs.id_of("GRASS"), -1, -1])
	_world.change_together(func() -> void:
		for step in _filled(Rect2i(-10, -5, 21, 11)):
			_world.set_tile(pond + step, _world.T.WATER))
	var weed: Vector2i = _bed.NOWHERE
	var salty := false
	for step in _filled(Rect2i(-10, -5, 21, 11)):
		var kind: String = _bed.thing_at(pond + step)
		salty = salty or kind in ["coral", "shell", "clam", "starfish", "kelp"]
		if kind == "pond_weed":
			weed = pond + step
	_check(not _bed.is_sea(pond) and _bed.is_sea(reef) and not salty, "a pond is not the sea")
	_check(weed != _bed.NOWHERE, "with weed of its own")
	_world.stats.thirst = 20.0
	var fiber: int = items.count("fiber")
	_check(_bed.use(weed) and _world.stats.thirst > 20.0 and items.count("fiber") == fiber, "on the shore of a pond drinking comes first")
	_world.stats.thirst = 100.0
	_check(_bed.use(weed) and items.count("fiber") > fiber, "then its weed")
	_world.set_tile(pond, TileDefs.id_of("GRASS"))
	_check(_bed.thing_at(pond) == "" and _world.water_depth(pond + Vector2i.LEFT) == 1, "nothing lies where water is filled in")

	# --- A sunken ship ---------------------------------------------------------------------------------------
	_check(_world.creative.find_site("sunken ship"), "sail to a sunken ship")
	var ship: Vector2i = _bed.wreck_at(_world.world_to_cell(_world.player.position) + Vector2i.UP * 2)
	_check(ship != _bed.NOWHERE and _bed.hauls_left(ship) == 3, "with three hauls in it")
	_sail(ship + Vector2i(0, 2))
	_check(_bed._ships.values().any(func(list: Array) -> bool: return list.size() == 1), "it is drawn")
	_check(_filled(Rect2i(-5, -4, 11, 8)).all(func(step: Vector2i) -> bool: return _world.get_tile(ship + step) == _world.T.WATER), "with water all around")
	var things: int = items.all().size()
	for i in 3:
		_check(_bed.has(ship) and _bed.use(ship + Vector2i(i - 1, 0)), "haul %d" % (i + 1))
	_check(not _bed.has(ship) and _bed.hauls_left(ship) == 0 and items.all().size() > things, "then it is empty")
	_bed.advance(day * 100.0)
	_check(not _bed.has(ship), "for good")

	# --- Uses ------------------------------------------------------------------------------------------------
	_check(ItemDefs.dries_to("seaweed") == "dried_seaweed", "seaweed dries on a rack")
	_state.equipment["ring"] = "pearl_ring"
	_check(_world.survival.worn_value("fish_luck") > 0.0, "a pearl ring brings luck with fish")
	_state.equipment.erase("ring")

	# --- Saving ------------------------------------------------------------------------------------------------
	_state.seabed[coral] = 100.0
	_check(_state.save_game() and _state.load_game() == "", "saved and loaded")
	_check(is_equal_approx(_state.seabed.get(coral, 0.0), 100.0) and _bed.hauls_left(ship) == 0, "with what you took")
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.slot_path(1)))
	_check(SaveSystem._check(file) == "", "the file is fine")
	file["seabed"] = [[1, 2]]
	_check(SaveSystem._check(file) != "", "a broken row is noticed")
	Drops.instant = false
	SaveSystem.delete()
	print("RESULT: PASS" if _failures == 0 else "RESULT: FAIL (%d)" % _failures)
	quit(_failures)
