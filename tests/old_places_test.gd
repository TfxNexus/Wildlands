extends SceneTree
## Old places (2.8, D-129): rune stones around ruins, their two puzzles, old plans, salvage from
## wrecks, chests that fill up again, saving, and older worlds without stones.
## Run: godot --headless --path . -s tests/old_places_test.gd

var w: Node2D
var state: Node
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  ok   " + what if ok else "  FAIL " + what)
	failures += 0 if ok else 1


func _fresh(gen: int = SaveSystem.WORLD_GEN) -> void:
	if w != null:
		w.queue_free()
		await process_frame
	state.new_run()
	SaveSystem.new_gen = gen
	state.world_gen = gen
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	w.animals.enabled = false
	w.spawner.enabled = false
	w.clock.running = false
	w.survival.set_process(false)
	w.stats.invincible = true


func _look_around(rings: int) -> void:
	for x in range(-rings, rings + 1):
		for y in range(-rings, rings + 1):
			w.landmarks.plan_home(Vector2i(x, y))


func _of(type: String) -> Array:
	return w.landmarks.sites.filter(func(s: Dictionary) -> bool: return s["type"] == type)


func _go(cell: Vector2i) -> void:
	w.player.position = w.cell_to_world(cell)
	w.map.update(cell)
	await process_frame


func _run() -> void:
	SaveSystem.base = "user://test_old_places"
	SaveSystem.use_slot(1)
	Totals.path = "user://test_old_places_totals.json"
	GameSettings.path = "user://test_old_places.cfg"
	state = root.get_node("GameState")
	await _fresh()
	_look_around(6)
	_stones()
	await _lights()
	await _echo()
	await _refill()
	await _saved()
	_sail()
	await _older()
	SaveSystem.delete()
	w.queue_free()
	await process_frame
	print("RESULT: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(failures)


func _stones() -> void:
	print("Stones")
	var ruins := _of("ruin")
	var with := ruins.filter(func(s: Dictionary) -> bool: return s.has("stones"))
	_check(with.size() >= ruins.size() * 0.7, "%d of %d ruins have stones" % [with.size(), ruins.size()])
	var stands := true
	var kinds := {}
	for ruin: Dictionary in with:
		kinds[w.landmarks.old.kind_of(ruin["cell"])] = true
		for cell: Vector2i in ruin["stones"]:
			var open := false
			for step: Vector2i in w.DIRS4:
				open = open or not w.landmarks.blocks(cell + step)
			stands = stands and open and w.landmarks.type_at(cell) == "rune stone" and w.heights.at(cell) == w.heights.at(ruin["cell"])
	_check(stands, "each can be reached, and stands as high as its ruin")
	_check(kinds.size() == 2, "both kinds of puzzle")


func _find(kind: String) -> Dictionary:
	for ruin: Dictionary in _of("ruin"):
		if ruin.has("stones") and w.landmarks.old.kind_of(ruin["cell"]) == kind and not w.landmarks.old.is_solved(ruin["cell"]):
			return ruin
	return {}


func _lights() -> void:
	print("Turning stones")
	var old = w.landmarks.old
	var ruin := _find("lights")
	await _go(ruin["cell"] + Vector2i(0, 4))
	_check(old.lit(ruin["cell"]).has(false), "not solved to begin with")
	_check(w.landmarks.interact(ruin["cell"]) and not old.is_solved(ruin["cell"]), "the ruin only gives a hint")
	_check(w.landmarks.is_usable(ruin["stones"][0]) and w.landmarks.is_usable(ruin["cell"]), "both can be pointed at")
	var before: Array = old.lit(ruin["cell"]).duplicate()
	w.landmarks.interact(ruin["stones"][1])
	var after: Array = old.lit(ruin["cell"])
	if not old.is_solved(ruin["cell"]):
		_check(after[0] != before[0] and after[1] != before[1] and after[2] != before[2] and after[3] == before[3], "one stone turns itself and both neighbours")
		w.landmarks.interact(ruin["stones"][1])
	var best := []   # every one of them can be solved
	for way in range(1, 16):
		var now: Array = old.lit(ruin["cell"]).duplicate()
		for n in 4:
			if way & (1 << n):
				old._turn(now, n)
		if not now.has(false):
			best.append(way)
	_check(best.size() == 1, "one way to solve it")
	var known: int = state.plans.size()
	for n in 4:
		if best[0] & (1 << n):
			w.landmarks.interact(ruin["stones"][n])
	_check(old.is_solved(ruin["cell"]) and state.plans.size() == known + 1, "solved: an old plan (%s)" % ", ".join(state.plans.keys()))
	_check(w.building.hammer.plans.names().has(state.plans.keys()[0]), "it is on the hammer's page")
	_check(w.inventory.count("silver_ingot") > 0 or not w.drops.to_rows().is_empty(), "and treasure")
	var held: int = w.drops.to_rows().size()
	w.landmarks.interact(ruin["stones"][0])
	w.landmarks.interact(ruin["cell"])
	_check(w.drops.to_rows().size() <= held and state.plans.size() == known + 1 and not w.landmarks.is_usable(ruin["cell"]), "only once")


func _echo() -> void:
	print("Repeating stones")
	var old = w.landmarks.old
	var ruin := _find("echo")
	var cell: Vector2i = ruin["cell"]
	await _go(cell + Vector2i(0, 4))
	var order: Array = old.order(cell)
	var twice := false
	for i in range(1, order.size()):
		twice = twice or order[i] == order[i - 1]
	_check(order.size() == 5 and not twice, "five in a row, never the same twice")
	old._heard[cell] = 0   # as if you had watched
	w.landmarks.interact(ruin["stones"][order[0]])
	w.landmarks.interact(ruin["stones"][(order[1] + 1) % 4])
	_check(not old._heard.has(cell) and not old.is_solved(cell), "a wrong one starts it over")
	w.landmarks.interact(ruin["stones"][0])
	_check(old._busy.has(cell), "the next touch shows them again")
	w.landmarks.interact(ruin["stones"][0])
	Engine.time_scale = 8.0
	var tries := 0
	while old._busy.has(cell) and tries < 600:
		tries += 1
		await process_frame
	Engine.time_scale = 1.0
	_check(old._heard.get(cell, -1) == 0, "touching while they shine does nothing")
	for n: int in order:
		w.landmarks.interact(ruin["stones"][n])
	_check(old.is_solved(cell) and state.plans.size() == 2, "the right order opens it")
	for i in 8:   # after the last one every ruin still gives something
		old._reward({"type": "ruin", "cell": Vector2i(900 + i, 900), "biome": "desert"})
	_check(state.plans.size() == 6, "six old plans in all")


func _refill() -> void:
	print("Full again")
	var old = w.landmarks.old
	for type: String in ["wreck", "chest"]:
		var site: Dictionary = _of(type)[0]
		await _go(site["cell"] + Vector2i(0, 3))
		_check(w.landmarks.is_usable(site["cell"]) and w.landmarks.interact(site["cell"]) and old.days_left(site) == 20, type + ": empty for twenty days")
		var held: int = w.drops.to_rows().size()
		w.landmarks.interact(site["cell"])
		_check(w.drops.to_rows().size() <= held, "nothing more today")
		w.clock.day += 19
		_check(old.days_left(site) == 1, "one more day")
		w.clock.day += 1
		w.landmarks.refill()
		_check(old.days_left(site) == 0 and old.is_waiting(site), "then there is something again")
		if type == "chest":
			_check(w.landmarks._chests[site["cell"]].region_rect.position.x == 96, "and the lid is shut")
	var found := false
	for entry: Dictionary in DropTables.roll("wreck"):
		found = found or entry["item"] == "ship_fittings"
	_check(found, "a wreck always gives ship fittings")


func _saved() -> void:
	print("Saving")
	var chest: Dictionary = _of("chest")[1]
	w.landmarks.interact(chest["cell"])
	var day: int = w.clock.day
	state.day = day
	state.world_seed = w.world_seed
	var plans: Array = state.plans.keys()
	_check(state.save_game() and state.load_game() == "", "saves and loads")
	_check(state.opened_chests[chest["cell"]] == day and state.plans.keys() == plans, "with the days and the plans")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.path))
	for row: Array in data["chests"]:
		row.resize(3)
	data.erase("plans")
	SaveSystem.write(data)
	_check(state.load_game() == "" and state.opened_chests[chest["cell"]] == day and state.plans.is_empty(), "older saves: emptied today, no plans")
	data["plans"] = [4]
	SaveSystem.write(data)
	_check(state.load_game() != "", "a damaged list is noticed")
	state.next_island(3)
	state.pending_load = false


func _sail() -> void:
	print("Sail")
	w.inventory.add("sail", 1)
	w.player.set_boating(true)
	w.player._ride(Vector2.RIGHT, true, 0.1)
	_check(w.player._boat.has_sail and w.player._boat._sail.visible, "the raft shows the sail you carry")
	w.inventory.remove("sail", 1)
	w.player._ride(Vector2.RIGHT, true, 0.1)
	_check(not w.player._boat._sail.visible, "and none without")
	w.player.set_boating(false)


func _older() -> void:
	print("Older worlds")
	await _fresh(15)
	_look_around(4)
	var ruins := _of("ruin")
	_check(_of("rune stone").is_empty() and not ruins.is_empty(), "no stones in worlds from before")
	await _go(ruins[0]["cell"] + Vector2i(0, 3))
	w.landmarks.interact(ruins[0]["cell"])
	_check(state.plans.size() == 1, "their ruins open at once")
	SaveSystem.new_gen = SaveSystem.WORLD_GEN
