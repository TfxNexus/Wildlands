extends SceneTree
## godot --headless --path . -s tests/hills_test.gd
## Hills (2.5): heights from the seed, ramps up, hops down, and everything that respects a cliff.

const OLD_LAND := 623494103  # what world_gen 7 made of this seed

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
	_climbs()
	w.set_tile(cliff, w.data.below_top(cliff))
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
	var map := EndlessGenerator.new(12345, SaveSystem.WORLD_GEN)
	var again := EndlessGenerator.new(12345, SaveSystem.WORLD_GEN)
	var second := EndlessGenerator.new(12345, 7)
	var first := EndlessGenerator.new(12345, 6)
	var same := true
	var flat := true
	var steps := true
	var faces := true
	var dry := true
	var bare := true
	var levels := {}
	var ramps := 0
	var ways := {}
	var ends := true
	var kept := true
	var before := []
	var smooth := true
	for x in range(160, -160, -1):  # the other way round first
		for y in [-90, 7, 63]:
			again.heights.at(Vector2i(x, y))
	for x in range(-96, 96):
		for y in range(-96, 96):
			var cell := Vector2i(x, y)
			var level := map.heights.at(cell)
			levels[level] = true
			var down := map.heights.ramp_way(cell)
			if down != Vector2i.ZERO:
				ways[down] = ways.get(down, 0) + 1
				var part: Array = map.heights.ramp_part(cell)
				var low := cell + down * (int(part[1]) + 1)
				var high := low - down * (map.heights.length_of(down) + 1)
				ends = ends and again.heights.ramp_way(cell) == down and map.heights.at(low) == level - 1 and map.heights.at(high) == level \
					and map.heights.joined(cell + down, cell) and map.heights.joined(cell, cell - down)
				for step: Vector2i in [down, -down, Vector2i.ZERO]:
					var land := TileDefs.get_def(map.tile_at(cell + step))
					bare = bare and land["walkable"] and not land.has("hazard")
			kept = kept and first.heights.at(cell) == second.heights.at(cell) and (first.heights.ramp_way(cell) in [Vector2i.ZERO, Vector2i.DOWN])
			before.append([second.heights.at(cell), second.heights.ramp_way(cell), second.heights.is_face(cell)])
			smooth = smooth and level == map.heights.at(Vector2i(cell.x & ~1, cell.y & ~1))
			flat = flat and old.heights.at(cell) == 0
			same = same and again.heights.at(cell) == level
			steps = steps and absi(map.heights.at(cell + Vector2i.RIGHT) - level) <= 1 and absi(map.heights.at(cell + Vector2i.DOWN) - level) <= 1
			if map.heights.is_face(cell):
				faces = faces and int(map.heights.is_face(cell + Vector2i.DOWN)) + int(map.heights.is_face(cell + Vector2i.UP)) == 1 \
					and map.heights.foot(cell) == cell + (Vector2i.DOWN if map.heights.is_face(cell + Vector2i.DOWN) else Vector2i.ZERO)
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
	_check(faces, "a cliff is exactly two tiles high")
	_check(dry, "no water on a hill")
	_check(ways.size() == 4 and ends, "ramps on all four sides, each joining two levels %s" % ways)
	_check(kept and hash(before) == OLD_LAND, "worlds from the first hills keep their land and ramps")
	_check(smooth, "no dents of a single tile")
	_check(_tops_reached(map), "every top can be reached on foot")
	_check(ramps > 9 and bare, "%d ramps, with nothing growing on or before them" % ramps)


## Walks from every ramp's foot upwards; no top may be left out.
func _tops_reached(map: EndlessGenerator) -> bool:
	var h2 := map.heights
	var seen := {}
	for x in range(-80, 80):
		for y in range(-80, 80):
			var start := Vector2i(x, y)
			if h2.at(start) == 0 or h2.is_slope(start) or seen.has(start):
				continue
			var todo: Array[Vector2i] = [start]
			var way_down := false
			seen[start] = true
			while not todo.is_empty():
				var cell: Vector2i = todo.pop_back()
				for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var next := cell + step
					if maxi(absi(next.x), absi(next.y)) > 90:
						way_down = true  # it goes on outside
					elif h2.is_ramp(next):
						way_down = way_down or h2.at(next) == h2.at(start)
					elif not seen.has(next) and h2.at(next) == h2.at(start) and not h2.is_slope(next):
						seen[next] = true
						todo.append(next)
			if not way_down:
				return false
	return true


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
	var up := _walk(ramp + Vector2i.DOWN, Vector2i.UP, 3.0)
	_check(h.at(up) == 1 and not h.is_face(up), "you walk up the ramp")
	var down := _walk(ramp + Vector2i.UP * 2, Vector2i.DOWN, 3.0)
	_check(h.at(down) == 0, "and down again")
	_check(_walk(ramp, Vector2i.LEFT, 2.0) == ramp, "but not off its side")
	# a wide place with nothing in the way: a cliff to the south and one to the side
	for cell: Vector2i in w.creative.tools.square(ramp, 61):
		for x in range(-1, 2):
			for y in range(-1, 3):
				w.get_tile(cell + Vector2i(x, y))
		if cliff == Vector2i.ZERO and h.at(cell) == 1 and h.foot(cell) == cell and h.is_cliff(cell) and h.is_cliff(cell + Vector2i.LEFT) and h.is_cliff(cell + Vector2i.RIGHT):
			cliff = cell
		if side == Vector2i.ZERO and h.surface(cell) == 1 and h.surface(cell + Vector2i.RIGHT) == 0 and not h.is_face(cell) and not h.is_face(cell + Vector2i.RIGHT):
			side = cell
	for near: Vector2i in [cliff, side]:
		for cell: Vector2i in w.creative.tools.square(near, 5):
			if not h.is_slope(cell):
				w.set_place(cell, [w.T.GRASS, -1, -1])
	_check(_walk(cliff + Vector2i.DOWN, Vector2i.UP, 2.0) == cliff + Vector2i.DOWN, "nobody walks up a cliff")
	_check(_walk(cliff + Vector2i.UP * 2, Vector2i.DOWN, 2.0) == cliff + Vector2i.UP * 2, "nor falls off by walking")
	_check(_walk(side, Vector2i.RIGHT, 2.0) == side and _walk(side + Vector2i.RIGHT, Vector2i.LEFT, 2.0) == side + Vector2i.RIGHT, "the sides are closed both ways")
	_check(not w.is_walkable(_at(cliff)) and not w.can_spawn_at(cliff), "nothing stands or spawns on a cliff")
	# hopping down
	w.player.position = _at(cliff + Vector2i.UP * 2) + Vector2(0, 4)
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


## Every kind of edge gets a ladder, then stairs.
func _climbs() -> void:
	var found := {Vector2i.DOWN: cliff}
	for cell: Vector2i in w.creative.tools.square(ramp, 81):
		var down := h.edge_way(cell)
		if down != Vector2i.ZERO and not found.has(down) and h.can_climb(cell) and h.at(cell - down) == h.at(cell) \
				and (down == Vector2i.DOWN or not h.is_slope(cell - down)) and not h.is_slope(cell + down) and h.at(cell + down) == 0 \
				and not w.landmarks.blocks(cell) and not w.landmarks.blocks(cell + down) and not w.landmarks.blocks(cell - down):
			found[down] = cell
	_check(found.size() == 4, "an edge on every side")
	for down: Vector2i in found:
		var edge: Vector2i = found[down]
		for cell: Vector2i in w.creative.tools.square(edge, 5):
			if not h.is_slope(cell):
				w.set_place(cell, [w.T.GRASS, -1, -1])
		var low := edge + down
		var high := edge - down * (h.face if down == Vector2i.DOWN else 1)
		_check(_walk(low, -down, 3.0) == low, "%s: closed at first" % down)
		_check(w.building.can_place("ladder", edge) and not w.building.can_place("ladder", low + down), "a ladder goes on the edge, not on open ground")
		w.player.position = _at(low)
		w.inventory.slots.fill(null)
		w.inventory.add("ladder", 1)
		w.inventory.select(0)
		w.controls.mouse_aim = false
		w.player.aim = Vector2i.ZERO
		for facing: Vector2i in [down, -down]:  # away from the hill, then towards it
			w.player.facing = facing
			w.controls.secondary()
			_check((w.get_tile(edge) == w.T.LADDER) == (facing == -down), "right click %s the hill" % ("towards" if facing == -down else "away from"))
		_check(w.building.spot_for("stairs", low) != edge, "one ladder is enough for an edge")
		_check(h.at(_walk(low, -down, 3.0 if down == Vector2i.DOWN else 2.0)) == 1 and w.world_to_cell(w.player.position) == high, "you climb it %s %s" % [low, w.world_to_cell(w.player.position)])
		_check(_walk(high, down, 3.0 if down == Vector2i.DOWN else 2.0) == low, "and climb down")
		_check(not w.bodies._on_one_level(Rect2(_at(low) - Vector2(5, 3) - Vector2(down) * 6.0, Vector2(10, 6)), true) and not w.can_spawn_at(edge), "creatures can't")
		w.player.position = _at(low)
		w.player.facing = -down
		for i in 3:
			w.controls.attack()
		_check(w.get_tile(edge) != w.T.LADDER and w.inventory.count("ladder") + w.drops.get_child_count() > 0, "hitting it gives it back")
		w.set_tile(edge, w.T.LADDER)
		_check(not w.building.can_place("wall", edge) and not w.building.can_place("ladder", edge), "nothing else fits there")
		w.set_tile(edge, w.T.STAIRS)
		_check(_walk(low, -down, 3.0 if down == Vector2i.DOWN else 2.0) == high and w.bodies._on_one_level(Rect2(_at(low) - Vector2(5, 3) - Vector2(down) * 6.0, Vector2(10, 6)), true), "stairs work for all")
		var sprite: Sprite2D = w._chunks.objects.get(edge)
		_check(sprite == null or int(sprite.region_rect.position.x) == 48 * (4 if down == Vector2i.DOWN else 1 + Heights.SIDES.find(down)), "with the picture for this side")
		w.player.position = _at(low + down)
		w.building.strike(edge)
		w.building.strike(edge)
		w.building.strike(edge)
		_check(w.get_tile(edge) != w.T.STAIRS and _walk(low, -down, 3.0) == low, "taken down, the edge is closed again")
		w.creative.tools.put(edge, [-1, -1, w.T.LADDER])
		_check(w.get_tile(edge) == w.T.LADDER, "the building tools place one")
		w.creative.tools.erase(edge)
		_check(w.get_tile(edge) != w.T.LADDER and not h.climbs.has(edge), "and take it away")
	_check(w.building.spot_for("ladder", cliff + Vector2i.UP) == cliff, "pointing at the top of a cliff finds its foot")
	w.set_tile(cliff, w.T.LADDER)
	_check(w.building.piece_at(cliff + Vector2i.UP) == "ladder", "a ladder covers the whole cliff")
	w.player.position = _at(cliff + Vector2i.UP)
	w._process(0.0)
	_check(w.player.climb_scale < 1.0, "it is slow up there too")
	w.player.position = _at(cliff)
	w._process(0.0)
	_check(w.player.climb_scale < 1.0, "a ladder is slow")
	w.player.position = _at(cliff + Vector2i.DOWN)
	w._process(0.0)
	_check(w.player.climb_scale == 1.0, "the ground is not")


func _rules() -> void:
	var top := cliff + Vector2i.UP * 2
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
	_check(w._chunks.cliffs.is_drawn(ChunkRenderer.chunk_of(cliff)), "the cliff is drawn")
	_check(w.creative.find_site("peak") and h.at(w.world_to_cell(w.player.position)) == 3, "creative mode finds a peak")


func _saved() -> void:
	var state: Node = root.get_node("GameState")
	var at: Vector2 = w.player.position
	w.set_tile(cliff, w.T.LADDER)
	w._saver.save()
	_check(state.world_gen == SaveSystem.WORLD_GEN, "a new world has hills")
	w.free()
	_check(state.load_game() == "" if state.has_method("load_game") else true, "the save opens")
	state.pending_load = true
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await process_frame
	_check(w.player.position.distance_to(at) < 1.0 and w.heights.at(w.world_to_cell(at)) == 3, "you are back on the peak")
	_check(w.heights.climbs.has(cliff) and w.heights.way(cliff) == Vector2i.DOWN, "and your ladder still leads up")
	w.free()
