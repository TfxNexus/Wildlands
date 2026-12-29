extends SceneTree
## godot --headless --path . -s tests/river_test.gd
## Rivers and waterfalls (2.5, D-100).

var _failed := 0
var w: Node2D
var state: Node


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://river_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://river_test.cfg"
	Totals.path = "user://river_test_totals.json"
	state = root.get_node("GameState")
	state.setup_creative = true
	await _open()
	_planning()
	await _fall()
	await _raft()
	await _cave()
	_one_level()
	await _saved()
	await _older_world()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "%d FAILED" % _failed))
	quit(0 if _failed == 0 else 1)


func _open() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	_calm()


func _calm() -> void:
	for one: Node in [w.animals, w.spawner, w.water_life]:
		one.set_process(false)
	w.creative.clear_enemies()


func _near(kind: String) -> Dictionary:
	var here := Levels.flat(w.world_to_cell(w.player.position))
	var best := {}
	for site: Dictionary in w.landmarks.sites:
		if site["type"] == kind and (best.is_empty() or Vector2(site["cell"] - here).length() < Vector2(best["cell"] - here).length()):
			best = site
	return best


## The water that hangs together with this cell, on its own level, up to `most` cells.
func _water(from: Vector2i, most: int) -> Dictionary:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	var i := 0
	while i < queue.size() and queue.size() < most:
		for way: Vector2i in w.DIRS4:
			var next := queue[i] + way
			if not seen.has(next) and w.get_tile(next) == w.T.WATER:
				seen[next] = true
				queue.append(next)
		i += 1
	return seen


func _planning() -> void:
	print("Planning")
	var one := _plans(false)
	var other := _plans(true)
	_check(one["wet"] == other["wet"] and not one["wet"].is_empty(), "the same from any side")
	print("      slowest step %d ms, %d falls, %d river caves" % [mini(one["slowest"], other["slowest"]), one["falls"].size(), one["caves"]])
	_check(mini(one["slowest"], other["slowest"]) < 100, "no long wait")
	_check(one["falls"].size() >= 5, "waterfalls are common")
	_check(one["caves"] >= 1, "some rivers run into a cave")
	var heights: Heights = w.map.generator.heights
	var good := true
	var out := true
	for foot: Vector2i in one["falls"]:
		var low := heights.at(foot)
		for x in 2:
			good = good and heights.at(foot + Vector2i(x, -1)) == low + 1 and heights.at(foot + Vector2i(x, -3)) == low + 1
			for y in range(-4, 3):
				good = good and one["wet"].has(foot + Vector2i(x, y))
	for cell: Vector2i in one["wet"]:
		out = out and (heights.at(cell) == 0 or not heights.is_face(cell) or one["falls"].any(func(f: Vector2i) -> bool: return Rect2i(f - Vector2i(0, 2), Vector2i(2, 2)).has_point(cell)))
		out = out and heights.slope_on(cell) == null
	_check(good, "each falls one level, with water above and below")
	_check(out, "a river crosses a cliff only where it falls, and no slope")


func _plans(backwards: bool) -> Dictionary:
	var marks: RefCounted = load("res://landmarks.gd").new(w)
	var regions: Array[Vector2i] = []
	for x in range(-4, 4):
		for y in range(-2, 1):
			regions.append(Vector2i(x, y))
	if backwards:
		regions.reverse()
	var slowest := 0
	for region in regions:
		while true:
			var start := Time.get_ticks_msec()
			var done: bool = marks.prepare(region * marks.REGION)
			slowest = maxi(slowest, Time.get_ticks_msec() - start)
			if done:
				break
	var wet: Array = marks._cleared.keys().filter(func(c: Vector2i) -> bool: return marks._cleared[c] == w.T.WATER and Levels.of(c) == 0)
	wet.sort()
	var falls: Array = marks.rivers.falls.duplicate()
	falls.sort()
	var set_ := {}
	for cell: Vector2i in wet:
		set_[cell] = true
	marks.rivers._holder.free()
	return {"wet": set_, "falls": falls, "slowest": slowest,
		"caves": marks.sites.filter(func(s: Dictionary) -> bool: return s["type"] == "river cave").size()}


func _foot() -> Vector2i:
	return _near("waterfall")["cell"] - Vector2i(1, 2)


func _fall() -> void:
	print("A waterfall")
	_check(w.creative.find_site("waterfall"), "found one")
	await process_frame
	_calm()
	var foot := _foot()
	_check(w.get_tile(foot) == w.T.WATER and w.get_tile(foot + Vector2i(0, -4)) == w.T.WATER, "water above and below")
	_check(w.landmarks.rivers.is_falling(foot) and w.landmarks.rivers._pictures[foot].visible, "it falls")
	w.stats.thirst = 20.0
	_check(w.survival.use_water(foot + Vector2i(0, 1)) and w.stats.thirst > 20.0, "you can drink from it")
	for x in 2:
		w.set_tile(foot + Vector2i(x, -3), w.T.GRASS)
	_check(not w.landmarks.rivers._pictures[foot].visible, "fill in the river above and it stops")
	for x in 2:
		w.set_tile(foot + Vector2i(x, -3), w.T.WATER)
	_check(w.landmarks.rivers._pictures[foot].visible, "dig it out and it falls again")
	w.level = 0
	w.landmarks.show_level(-1)
	_check(not w.landmarks.rivers._holder.visible, "not to be seen from the caves")
	w.landmarks.show_level(0)


func _raft() -> void:
	print("On the raft")
	var foot := _foot()
	var player: Node2D = w.player
	w.flow.board(foot + Vector2i(0, 1))
	_check(w.can_stand(w.cell_to_world(foot + Vector2i(1, 1))), "the pool carries it")
	_check(not w.can_stand(w.cell_to_world(foot + Vector2i(0, -1))) and not w.can_stand(w.cell_to_world(foot + Vector2i(0, -2))), "but not up the fall")
	_check(w.can_stand(w.cell_to_world(foot + Vector2i(0, -4))), "the river above would")
	player.set_boating(false)
	state.boating = false


func _cave() -> void:
	print("A river cave")
	_check(w.creative.find_site("river cave"), "found one")
	for i in 5:
		await process_frame
	_calm()
	var mouth: Vector2i = _near("river cave")["cell"] - Vector2i(2, 0)
	var level: int = w.map.generator.heights.at(mouth) + 1
	var inside := func(x: int, y: int) -> int: return w.get_tile(Levels.on(mouth + Vector2i(x, y), level))
	_check(w.get_tile(mouth) == w.T.WATER and inside.call(0, -1) == w.T.WATER and inside.call(1, -4) == w.T.WATER, "the water runs in")
	var deep := 1
	while inside.call(0, -deep) == w.T.WATER:
		deep += 1
	var side_room: int = 1 if deep == 7 else 0   # the wide cave or the narrow one
	_check([-1, 2].all(func(x: int) -> bool: return range(1, deep + side_room).all(func(y: int) -> bool: return TileDefs.is_walkable(inside.call(x, -y)) or inside.call(x, -y) == TileDefs.id_of("CAVE_STAIRS"))), "between two banks")
	_check([0, 1].all(func(x: int) -> bool: return TileDefs.is_walkable(inside.call(x, -deep))), "that meet behind the water")
	_check([-1, 2].all(func(x: int) -> bool: return w.is_open(mouth + Vector2i(x, 0)) and not w.heights.is_face(mouth + Vector2i(x, 0))), "you can walk up to the mouth on both sides")
	_check(inside.call(2 + side_room, 1 - deep) == TileDefs.id_of("CAVE_STAIRS"), "to stairs further down")
	_check(w.inside.runs_in(mouth + Vector2i.UP) and not w.inside.runs_in(mouth + Vector2i(2, -1)) and not w.inside.runs_in(mouth + Vector2i(0, -2)), "its banks go on up to the rock, and only there")
	_check(_water(mouth, 60).size() >= 20, "it comes from somewhere")
	var player: Node2D = w.player
	player.position = w.cell_to_world(mouth + Vector2i(2, 0))
	for side: int in [2, -1]:
		w.level = 0
		player.position = w.cell_to_world(mouth + Vector2i(side, 0))
		for i in 90:
			var to: Vector2 = player.position + Vector2(0, -1.0)
			if w.can_move_to(to):
				w.level = w.bodies.level_after(w.level, player.position, to)
				player.position = to
		_check(w.level == level, "you walk in on the %s" % ("right" if side > 0 else "left"))


## No tree, rock or bush whose picture lies on two levels, and none in front of a fall.
func _one_level() -> void:
	print("What grows")
	var heights: Heights = w.map.generator.heights
	var seen := 0
	var wrong := 0
	for x in range(-64, 64):
		for y in range(-64, 64):
			var cell := Vector2i(x, y)
			var def := TileDefs.get_def(w.get_tile(cell))
			if def["walkable"] or not def.has("object"):
				continue
			seen += 1
			for step in Heights.CROWN if def["object"].get("sheet", "") == "trees" else Heights.BESIDE:
				if heights.at(cell + step) != heights.at(cell):
					wrong += 1
					break
	_check(seen > 300 and wrong == 0, "%d plants and rocks, %d of them on two levels" % [seen, wrong])


func _saved() -> void:
	print("Saving")
	w.creative.find_site("waterfall")
	await process_frame
	var foot := _foot()
	for x in 2:
		w.set_tile(foot + Vector2i(x, -3), w.T.GRASS)
	_check(w._saver.save(), "saved")
	w.queue_free()
	await process_frame
	await process_frame
	state.new_run()
	state.load_game()
	state.pending_load = true
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	for i in 10:
		await process_frame
	_calm()
	_check(w.get_tile(foot + Vector2i(0, -3)) == w.T.GRASS and w.get_tile(foot) == w.T.WATER, "the river is as you left it")
	_check(not w.landmarks.rivers.is_falling(foot) and not w.landmarks.rivers._pictures[foot].visible, "and so is the fall")


func _older_world() -> void:
	print("An older world")
	w.queue_free()
	await process_frame
	await process_frame
	state.new_run()
	state.world_gen = 10
	state.world_seed = 12345
	state.pending_load = true
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await process_frame
	_calm()
	w.creative.find_site("hillside")
	_check(w.landmarks.rivers.falls.is_empty() and not w.landmarks._cleared.values().has(w.T.WATER), "keeps its land: no rivers")
