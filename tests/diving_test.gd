extends SceneTree
## Diving to the bottom of the sea, with air to manage (3.1, D-147).
## Run: godot --headless --path . -s tests/diving_test.gd

var _failures := 0
var _world
var _state: Node
var _bed
var _dive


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
	_world.survival.set_process(false)
	_world.controls.mouse_aim = false
	_bed = _world.seabed
	_dive = _world.diving


func _sail(cell: Vector2i) -> void:
	_world.player.position = _world.cell_to_world(cell)
	_world.map.update(cell)
	_state.boating = true
	_world.player.set_boating(true)
	_world.refresh_view()


func _here() -> Vector2i:
	return _world.world_to_cell(_world.player.position)


func _run() -> void:
	_state = root.get_node("GameState")
	SaveSystem.base = "user://diving_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://diving_test.cfg"
	Totals.path = "user://diving_test_totals.json"
	GameSettings.load_once()
	GameSettings.raids = 0
	root.size = Vector2i(1440, 810)
	await _start()
	var items: Object = _world.inventory
	var stats: Object = _world.stats
	var player: Node2D = _world.player
	Drops.instant = true

	# --- Down and up -----------------------------------------------------------------------------------
	_dive.toggle()
	_check(not _state.diving, "you can't dive on dry land")
	var deep: Vector2i = _bed.nearest_deep(_world.map.spawn)
	_check(deep != _bed.NOWHERE, "there is deep sea")
	_sail(deep)
	items.add("raft", 1)
	_check(_bed.clearness(deep) == 0 and _bed.here(deep) == "", "from the raft you don't see its bottom")
	var press := InputEventAction.new()
	press.action = "dive"
	press.pressed = true
	player._unhandled_input(press)
	_check(_state.diving and player.diving and _dive.visible, "the key takes you down from the raft")
	_check(_world.level == 0 and _here() == deep, "at the same spot")
	_check(player.z_index > _bed.z_index and _bed.z_index > _dive._floor.z_index, "you are over the things, and they over the floor")
	_bed.finish()
	var found := {}
	for step in _filled(Rect2i(-22, -16, 45, 33)):
		if _bed.clearness(deep + step) == 0 and _world.get_tile(deep + step) == _world.T.WATER:
			var kind: String = _bed.here(deep + step)
			found[kind] = found.get(kind, deep + step)
	_check(["sponge", "rock"].all(func(k: String) -> bool: return found.has(k)), "things lie there that only divers find: " + ", ".join(found.keys()))
	_check(_bed._things.get_cell_source_id(found["sponge"]) == 0, "and are drawn")
	var before := player.position
	Input.action_press("move_right")
	await _ticks(20)
	Input.action_release("move_right")
	_check(player.position.x > before.x and is_equal_approx(player._sprite.rotation, PI / 2.0), "you swim, lying flat")
	await _ticks(3)
	_check(player._sprite.rotation == 0.0, "and upright when you stop")

	# --- What works there ----------------------------------------------------------------------------------
	var sponge: Vector2i = found["sponge"]
	player.position = _world.cell_to_world(sponge + Vector2i.LEFT)
	player.facing = Vector2i.RIGHT
	_check(_world.controls.secondary() and items.count("sponge") > 0 and _bed.here(sponge) == "", "right click takes a sponge")
	_check(_state.diving, "without coming up")
	stats.hunger = 50.0
	items.add("berries", 2)
	_world._actions.consume("berries")
	_check(items.count("berries") == 2, "no eating under water")
	items.add("rod", 1)
	items.select(1)
	_world.controls.secondary()
	_check(not _world.fishing.active, "and no fishing")
	items.remove("rod", 1)
	_dive.toggle()
	_check(not _state.diving and player.boating and not player.diving and not _dive.visible, "the key again: back on the raft")
	_check(player.z_index == 0 and _bed.z_index == 0 and player._sprite.rotation == 0.0, "and all is as it was")
	_check(_bed.here(found["rock"]) == "" and _bed._things.get_cell_source_id(found["rock"]) == -1, "the deep bottom is out of sight again")

	# --- Air ---------------------------------------------------------------------------------------------------
	stats.air = 40.0
	_dive.dive()
	var vent := Vector2i.MAX
	for step in _filled(Rect2i(-2, -2, 5, 5)):
		if _bed.here(_here() + step) == "vent":
			vent = step
	_check(vent == Vector2i.MAX, "no bubbles close by")
	for i in 100:
		_dive.update(0.1)
	_check(absf(stats.air - 30.0) < 0.5, "air lasts 40 seconds: 30 left after 10")
	_check(_world.hud._air_bar.get_parent().get_parent().visible, "the bar shows it")
	for i in 295:
		_dive.update(0.1)
	_check(stats.air < 1.0 and stats.health > 99.0, "nothing hurts until it is gone")
	for i in 30:
		_dive.update(0.1)
	_check(stats.health < 85.0 and stats.last_cause == "drowned", "then you drown")
	_dive.toggle()
	for i in 40:
		_dive.update(0.1)
	_check(is_equal_approx(stats.air, 40.0), "above water you catch your breath in seconds")
	await _ticks(2)
	_check(not _world.hud._air_bar.get_parent().get_parent().visible, "and the bar goes away")
	stats.health = 100.0
	_state.equipment["head"] = "diving_helmet"
	_state.equipment["feet"] = "flippers"
	_dive.update(20.0)
	_check(is_equal_approx(stats.max_air, 150.0) and is_equal_approx(stats.air, 150.0), "a helmet gives 80 seconds more, and the set of both another 30")
	_dive.dive()
	_check(is_equal_approx(player.swim_scale, 0.75 * 1.55), "flippers make you faster")
	_state.equipment.clear()
	_dive.update(0.0)
	_check(stats.air <= 40.0, "without the helmet the extra air is gone")
	var spring := Vector2i.MAX
	for step in _filled(Rect2i(-60, -60, 121, 121)):
		if _world.map.is_loaded(Vector2i((Vector2(deep + step) / 16.0).floor())) and _bed.here(deep + step) == "vent":
			spring = deep + step
			break
	_check(spring != Vector2i.MAX, "bubbles rise from the ground somewhere")
	if spring != Vector2i.MAX:
		player.position = _world.cell_to_world(spring)
		stats.air = 5.0
		_dive.update(1.0)
		_check(stats.air > 15.0, "and you can breathe them")

	# --- Without a raft, and the shore -----------------------------------------------------------------------------
	player.position = _world.cell_to_world(deep)
	items.remove("raft", 1)
	_check(not _dive.come_up() and _state.diving, "without a raft you can't come up at sea")
	var shore := Vector2i.MAX
	var land := Vector2i.MAX
	for ring in range(1, 60):
		for step in _filled(Rect2i(-ring, -ring, ring * 2 + 1, ring * 2 + 1)):
			if maxi(absi(step.x), absi(step.y)) != ring or shore != Vector2i.MAX:
				continue
			_world.map.ensure(deep + step)
			if _dive.can_land(deep + step) and _dive.can_swim(deep + step + Vector2i.LEFT) and _dive.can_swim(deep + step + Vector2i.LEFT * 2):
				land = deep + step
				shore = land + Vector2i.LEFT
	_check(shore != Vector2i.MAX, "there is a shore")
	player.position = _world.cell_to_world(shore)
	player.camera.reset_smoothing()
	Input.action_press("move_right")
	await _ticks(40)
	Input.action_release("move_right")
	_check(not _state.diving and not player.boating and _world.get_tile(_here()) != _world.T.WATER, "swim against the land and you walk out")
	player.position = _world.cell_to_world(land)
	player.facing = Vector2i.LEFT
	_check(_dive.dive() and _here() == shore, "from the shore you can dive too")
	_check(_dive.come_up() and not player.boating and _dive.can_land(_here()), "and climb out beside it")

	# --- Sunken ships, sharks -----------------------------------------------------------------------------------------
	_check(_world.creative.find_site("sunken ship"), "sail to a sunken ship")
	var ship: Vector2i = _bed.wreck_at(_here() + Vector2i.UP * 2)
	for i in 3:
		_bed.use(ship)
	_check(not _bed.has(ship), "three hauls from the raft")
	items.add("raft", 1)
	_dive.dive()
	_bed.finish()
	_check(_bed._ships.values().all(func(list: Array) -> bool: return list.size() == 1), "and there is still one ship")
	_check(_bed.has(ship) and _bed.hauls_left(ship) == 2, "a diver gets into the hold")
	_check(_bed.use(ship) and _bed.use(ship) and not _bed.has(ship), "for two more")
	stats.health = 100.0
	var shark: Object = _world.water_life.spawn_at(_here(), "shark")
	if shark != null:
		shark.global_position = _world.player.position + Vector2(20, 0)
		for i in 60:
			shark.advance(0.05)
	_check(shark != null and stats.health < 100.0, "a shark comes for a diver too")
	if shark != null:
		shark.queue_free()
	_dive.come_up()
	_check(not _bed.has(ship) and _bed.hauls_left(ship) == -2, "then it is empty for everyone")

	# --- Creative mode, saving -------------------------------------------------------------------------------------------
	_check("sea floor" in _world.creative.sites() and _world.creative.find_site("sea floor") and _state.diving, "the creative panel takes you to the sea floor")
	_world.creative.teleport(_world.map.spawn)
	_check(not _state.diving and not player.diving and not player.boating, "and away from it")
	_world.creative.find_site("sea floor")
	stats.air = 21.0
	_check(_world._saver.save() and _state.load_game() == "", "saved under water, and loaded")
	_check(_state.diving and _state.boating and absf(_state.stats.air - 21.0) < 0.1, "with the air you had")
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.slot_path(1)))
	_check(SaveSystem._check(file) == "", "the file is fine")
	file["air"] = "much"
	_check(SaveSystem._check(file) != "", "broken air is noticed")
	file.erase("air")
	file.erase("diving")
	_check(SaveSystem._check(file) == "", "older saves have none of it")
	_world.queue_free()
	await _ticks(3)
	_state.pending_load = true
	await _start()
	_check(_state.diving and _world.player.diving and _world.diving.visible and _world.can_stand(_world.player.position), "a new start puts you back under water")

	for id: String in ["sponge", "diving_mask", "diving_helmet", "flippers"]:
		_check(ItemDefs.display_name(id) != id and Icons.texture(id) != null, id + " has a name and an icon")
	_check(CharacterArt.shows("diving_mask") and CharacterArt.shows("diving_helmet") and CharacterArt.shows("flippers"), "you see the gear on the character")
	Drops.instant = false
	SaveSystem.delete()
	print("RESULT: PASS" if _failures == 0 else "RESULT: FAIL (%d)" % _failures)
	quit(_failures)
