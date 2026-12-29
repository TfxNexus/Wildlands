extends SceneTree
## godot --headless --path . -s tests/hills_test.gd
## Hills (2.5): heights from the seed, ramps up, hops down, and everything that respects a cliff.

var _failed := 0
var w: Node2D
var h: Heights


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_shapes()
	SaveSystem.base = "user://hills_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://hills_test.cfg"
	Totals.path = "user://hills_test_totals.json"
	root.get_node("GameState").setup_creative = true
	await _open()
	await _walking()
	_rules()
	await _saved()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "%d FAILED" % _failed))
	quit(0 if _failed == 0 else 1)


func _open() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	for one: Node in [w.animals, w.spawner, w.water_life]:
		one.set_process(false)
	w.creative.clear_enemies()
	h = w.heights


func _shapes() -> void:
	var old := EndlessGenerator.new(12345, 5)
	var map := EndlessGenerator.new(12345, 6)
	var again := EndlessGenerator.new(12345, 6)
	var same := true
	var flat := true
	var steps := true
	var faces := true
	var dry := true
	var bare := true
	var levels := {}
	var ramps := 0
	for x in range(160, -160, -1):  # the other way round first
		for y in [-90, 7, 63]:
			again.heights.at(Vector2i(x, y))
	for x in range(-96, 96):
		for y in range(-96, 96):
			var cell := Vector2i(x, y)
			var level := map.heights.at(cell)
			levels[level] = true
			flat = flat and old.heights.at(cell) == 0
			same = same and again.heights.at(cell) == level
			steps = steps and absi(map.heights.at(cell + Vector2i.RIGHT) - level) <= 1 and absi(map.heights.at(cell + Vector2i.DOWN) - level) <= 1
			if map.heights.is_face(cell):
				faces = faces and not map.heights.is_face(cell + Vector2i.DOWN) and not map.heights.is_face(cell + Vector2i.UP)
			if level > 0:
				dry = dry and not map.is_water(cell)
			if map.heights.is_ramp_start(cell):
				ramps += 1
				for step: Vector2i in [Vector2i(0, -1), Vector2i(1, -1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0)]:
					var def := TileDefs.get_def(map.tile_at(cell + step))
					bare = bare and def["walkable"] and not def.has("hazard")
	_check(flat, "worlds from before 2.5 stay flat")
	_check(same, "the order of loading does not change the heights")
	_check(levels.size() == 4, "there is land on every level from 0 to 3")
	_check(steps, "one step is never more than one level")
	_check(faces, "a cliff is exactly one tile high")
	_check(dry, "no water on a hill")
	_check(ramps > 15 and bare, "%d ramps, with nothing growing on or before them" % ramps)


func _at(cell: Vector2i) -> Vector2:
	return w.ground.map_to_local(cell)


## Walks in small steps, as the player does. Returns the cell where it ends.
func _walk(from: Vector2i, way: Vector2i, tiles: float) -> Vector2i:
	w.player.position = _at(from)
	for i in int(tiles * 8.0):
		var to: Vector2 = w.player.position + Vector2(way) * 2.0
		if not w.can_move_to(to):
			break
		w.player.position = to
	return w.world_to_cell(w.player.position)


var ramp: Vector2i
var cliff: Vector2i
var side: Vector2i


func _walking() -> void:
	_check(w.creative.find_site("hill"), "creative mode finds a hill")
	var foot: Vector2i = w.world_to_cell(w.player.position)
	for cell: Vector2i in w.creative.tools.square(foot, 9):
		if h.is_ramp_start(cell):
			ramp = cell
	_check(h.is_ramp_start(ramp), "and puts you at the foot of its ramp")
	var up := _walk(ramp + Vector2i.DOWN, Vector2i.UP, 2.0)
	_check(h.at(up) == 1 and not h.is_face(up), "you walk up the ramp")
	var down := _walk(ramp + Vector2i.UP, Vector2i.DOWN, 2.0)
	_check(h.at(down) == 0, "and down again")
	_check(_walk(ramp, Vector2i.LEFT, 2.0) == ramp, "but not off its side")
	# a wide place with nothing in the way: a cliff to the south and one to the side
	for cell: Vector2i in w.creative.tools.square(ramp, 61):
		for x in range(-1, 2):
			for y in range(-1, 3):
				w.get_tile(cell + Vector2i(x, y))
		if cliff == Vector2i.ZERO and h.is_cliff(cell) and h.is_cliff(cell + Vector2i.LEFT) and h.is_cliff(cell + Vector2i.RIGHT):
			cliff = cell
		if side == Vector2i.ZERO and h.surface(cell) == 1 and h.surface(cell + Vector2i.RIGHT) == 0 and not h.is_face(cell) and not h.is_face(cell + Vector2i.RIGHT):
			side = cell
	for near: Vector2i in [cliff, side]:
		for cell: Vector2i in w.creative.tools.square(near, 5):
			if not h.is_slope(cell):
				w.set_place(cell, [w.T.GRASS, -1, -1])
	_check(_walk(cliff + Vector2i.DOWN, Vector2i.UP, 2.0) == cliff + Vector2i.DOWN, "nobody walks up a cliff")
	_check(_walk(cliff + Vector2i.UP, Vector2i.DOWN, 2.0) == cliff + Vector2i.UP, "nor falls off by walking")
	_check(_walk(side, Vector2i.RIGHT, 2.0) == side and _walk(side + Vector2i.RIGHT, Vector2i.LEFT, 2.0) == side + Vector2i.RIGHT, "the sides are closed both ways")
	_check(not w.is_walkable(_at(cliff)) and not w.can_spawn_at(cliff), "nothing stands or spawns on a cliff")
	# hopping down
	w.player.position = _at(cliff + Vector2i.UP) + Vector2(0, 4)
	w.ledges.push(Vector2i.DOWN, true, 0.1)
	w.ledges.push(Vector2i.DOWN, true, 0.1)
	_check(not w.ledges.hopping, "a short push does nothing")
	w.ledges.push(Vector2i.DOWN, true, 0.3)
	_check(w.ledges.hopping, "a longer one jumps")
	for i in 40:
		await physics_frame
	_check(w.world_to_cell(w.player.position) == cliff + Vector2i.DOWN and not w.ledges.hopping, "you land below the cliff")
	_check(not w.ledges.hop(Vector2i.UP), "there is no hop up")
	w.player.position = _at(side) + Vector2(2, 0)
	_check(w.ledges.hop(Vector2i.RIGHT), "a hop to the side works too")
	for i in 40:
		await physics_frame
	_check(w.world_to_cell(w.player.position) == side + Vector2i.RIGHT, "and lands beside the hill")
	w.player.position = _at(side)
	w.set_tile(side + Vector2i.RIGHT, w.T.ROCK)
	_check(not w.ledges.hop(Vector2i.RIGHT), "not onto a rock")
	w.set_tile(side + Vector2i.RIGHT, w.T.GRASS)


func _rules() -> void:
	var top := cliff + Vector2i.UP
	var low := cliff + Vector2i.DOWN
	w.player.position = _at(cliff + Vector2i(3, 6))
	_check(not w.building.can_place("wall", cliff) and w.building.can_place("wall", low), "you build beside a cliff, not on it")
	_check(w.blocks.why_not("dirt", cliff) != "" and w.digging._why_not(cliff) != "", "nor dig or lay ground there")
	w.creative.tools.put(cliff, [-1, -1, w.T.WALL])
	_check(w.get_tile(cliff) != w.T.WALL, "the building tools leave it alone")
	_check(Projectile.blocked(w, _at(top), 0) and Projectile.blocked(w, _at(cliff), 0), "an arrow from below hits the cliff")
	_check(not Projectile.blocked(w, _at(low), 1) and not Projectile.blocked(w, _at(top), 1), "one from above flies on")
	w.player.position = _at(low)
	var health: float = w.stats.health
	w.creative.god = false
	w.creative.apply()
	w._on_enemy_touched(5.0, _at(top))
	_check(w.stats.health == health, "nothing bites through a cliff")
	var warm: float = w.survival.ambient()
	w.player.position = _at(top)
	_check(w.survival.ambient() < warm, "it is colder higher up")
	w.minimap.update()
	w.minimap._process(0.0)
	_check(w.minimap._coords.text.ends_with("level 1") or not GameSettings.coordinates, "the coordinates show the level")
	_check(w.minimap._color_of(cliff) != w.minimap._color_of(top), "the map shows the cliff")
	_check(w._chunks.cliffs._faces.get_cell_source_id(cliff) == 0, "the cliff is drawn")
	_check(w.creative.find_site("peak") and h.at(w.world_to_cell(w.player.position)) == 3, "creative mode finds a peak")


func _saved() -> void:
	var state: Node = root.get_node("GameState")
	var at: Vector2 = w.player.position
	w._saver.save()
	_check(state.world_gen == 6, "a new world has hills")
	w.free()
	_check(state.load_game() == "" if state.has_method("load_game") else true, "the save opens")
	state.pending_load = true
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await process_frame
	_check(w.player.position.distance_to(at) < 1.0 and w.heights.at(w.world_to_cell(at)) == 3, "you are back on the peak")
	w.free()
