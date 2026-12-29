extends SceneTree
## godot --headless --path . -s tests/ways_test.gd
## The ways down into the caves (2.5, D-099).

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
	SaveSystem.base = "user://ways_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://ways_test.cfg"
	Totals.path = "user://ways_test_totals.json"
	state = root.get_node("GameState")
	state.setup_creative = true
	await _open()
	for kind: String in w.landmarks.WAYS:
		await _down_and_up(kind)
	await _hillside()
	await _saved()
	_same_every_time()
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


## Caves that can be walked to from here, up to `most` cells.
func _reach(from: Vector2i, most: int) -> int:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	var i := 0
	while i < queue.size() and queue.size() < most:
		for way: Vector2i in w.DIRS4:
			var next := queue[i] + way
			if not seen.has(next) and w.is_open(next):
				seen[next] = true
				queue.append(next)
		i += 1
	return queue.size()


func _down_and_up(kind: String) -> void:
	print(kind)
	_check(w.creative.find_site(kind), "found")
	var site := _near(kind)
	var top: Vector2i = site["cell"]
	_check(w.landmarks.type_at(top) == kind and w.controls.aim.is_usable(top), "you can use it")
	_check(not w.is_open(top), "and not walk over it")
	_check(w.minimap._color_of(top) == w.minimap.MARKS[kind], "it is on the map")
	var ladder := Levels.on(top, -1)
	_check(w.get_tile(ladder) == w.T.CAVE_EXIT and not state.places.has(ladder), "the ladder is there before you ever came")
	_check(_reach(ladder + Vector2i.DOWN, 150) >= 150, "and the caves can be walked to from it")
	_check(w.landmarks.interact(top), "right click")
	await process_frame
	_check(w.level == -1 and w.world_to_cell(w.player.position) == ladder + Vector2i.DOWN, "down")
	w.refresh_view()
	w.caves.update()
	_check(w.caves._shafts.has(ladder) == w.landmarks.OPEN_TO_SKY.has(kind), "daylight falls in" if w.landmarks.OPEN_TO_SKY.has(kind) else "dark below")
	if w.caves._shafts.has(ladder):
		w.clock.set_clock(1, 0.5)
		w.caves.update()
		var noon: float = w.caves._shafts[ladder][1].energy
		w.clock.set_clock(1, 0.0)
		w.caves.update()
		_check(w.caves._shafts[ladder][1].energy < noon * 0.5, "less at night")
		w.clock.set_clock(1, 0.5)
	_check(w.caves.interact(ladder), "the ladder")
	await process_frame
	_check(w.level == 0 and Vector2(w.world_to_cell(w.player.position) - top).length() < 4.0, "up beside it")
	_check(w.caves._shafts.is_empty(), "no ray up here")


func _hillside() -> void:
	print("Hillside cave")
	_check(w.creative.find_site("hillside"), "found")
	var low: Vector2i = _near("hillside")["cell"]
	var level: int = w.heights.at(low) + 1
	w.level = 0
	w.player.position = w.cell_to_world(low + Vector2i.DOWN)
	w.player.behind = null
	w.refresh_view()
	for i in 30:
		await process_frame
	var mouth := Levels.on(low + Vector2i.UP, level)
	_check(w.inside.is_dug(mouth) and w.inside._mouths.has(mouth), "you see its mouth from outside")
	for i in 16 * 6 * 2:
		var to: Vector2 = w.bodies.carry(w.player.position, Vector2(0, -0.5), w.player.behind)
		if w.can_move_to(to):
			w.player.step_to(to)
	_check(w.level == level and w.in_hill(), "you walk in")
	var steps := Levels.on(low + Vector2i(0, -5), level)
	if w.get_tile(steps) != w.T.CAVE_STAIRS:
		steps += Vector2i.UP * 2   # a deeper one
	_check(w.get_tile(steps) == w.T.CAVE_STAIRS and w.controls.aim.is_usable(steps), "steps at its end")
	_check(w.caves.interact(steps), "down them")
	await process_frame
	var ladder := Levels.on(Levels.flat(steps), -1)
	_check(w.level == -1 and w.get_tile(ladder) == w.T.CAVE_EXIT, "into the caves")
	_check(_reach(ladder + Vector2i.DOWN, 150) >= 150, "that go on")
	w.caves.update()
	_check(not w.caves._shafts.has(ladder), "no daylight: there is a hill on top")
	_check(w.caves.interact(ladder), "up again")
	await process_frame
	_check(w.level == level and w.world_to_cell(w.player.position) == steps + Vector2i.DOWN, "back in the hill, not on top of it")
	# what you do in it is remembered like anywhere else
	var spot := steps + Vector2i(1, 1)
	w.set_tile(spot, w.T.CAVE_WALL)
	_check(not w.inside.is_dug(spot), "rock can be put back")
	w.set_tile(spot, w.T.CAVE_FLOOR)
	_check(w.inside.is_dug(spot) and not state.places.has(spot), "and dug out again")
	w.set_tile(spot, w.T.CAVE_WALL)


func _saved() -> void:
	print("Saving")
	var at: Vector2 = w.player.position
	var level: int = w.level
	_check(w._saver.save(), "saved in the hill")
	w.queue_free()
	await process_frame
	await process_frame
	state.new_run()
	state.load_game()
	state.pending_load = true
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await process_frame
	_calm()
	_check(w.level == level and w.player.position.distance_to(at) < 1.0, "you are still in it")
	var spot := Levels.on(w.world_to_cell(w.player.position) + Vector2i.RIGHT, 0)
	_check(w.get_tile(Levels.on(spot, level)) == w.T.CAVE_WALL, "and so is the rock you put there")


## The land may not depend on where you came from, and planning may not make the game stutter.
func _same_every_time() -> void:
	print("Planning")
	var slowest := 0
	var many := {}
	var one := _plans(false)
	for region: Vector2i in one:
		slowest = maxi(slowest, one[region][1])
	var other := _plans(true)
	_check(one.keys().all(func(r: Vector2i) -> bool: return str(one[r][0]) == str(other[r][0])), "the same from any side")
	for region: Vector2i in one:
		for site: Dictionary in one[region][0]:
			many[site["type"]] = int(many.get(site["type"], 0)) + 1
	print("      slowest %d ms, %s" % [slowest, many])
	_check(slowest < 150, "no long wait")
	_check(many.get("hillside", 0) > 3, "hillside caves are common")


func _plans(backwards: bool) -> Dictionary:
	var marks: RefCounted = load("res://landmarks.gd").new(w)
	var out := {}
	var regions: Array[Vector2i] = []
	for x in range(3, 8):
		for y in range(-2, 2):
			regions.append(Vector2i(x, y))
	if backwards:
		regions.reverse()
	for region in regions:
		var before: int = marks.sites.size()
		while not marks.prepare(region * marks.REGION):   # the game does this over some frames
			pass
		var start := Time.get_ticks_msec()
		marks.plan_region(region * marks.REGION)
		out[region] = [marks.sites.slice(before), Time.get_ticks_msec() - start]
	return out


## A world from before keeps its land: no new ways, the mine head stands where the boulder was.
func _older_world() -> void:
	print("An older world")
	w.queue_free()
	await process_frame
	await process_frame
	state.new_run()
	state.world_gen = 9
	state.world_seed = 12345
	state.pending_load = true
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await process_frame
	_calm()
	_check(w.creative.find_site("cave"), "a mine head")
	var kinds := {}
	for site: Dictionary in w.landmarks.sites:
		kinds[site["type"]] = true
	_check(not kinds.has("sinkhole") and not kinds.has("hillside") and not kinds.has("well") and w.landmarks.hollow.is_empty(), "and no others")
	var top: Vector2i = _near("cave")["cell"]
	w.landmarks.interact(top)
	_check(w.level == -1 and w.get_tile(Levels.on(top, -1)) == w.T.CAVE_EXIT, "still leads down")
