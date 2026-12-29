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
				var slope := map.heights.slope_on(cell)
				var middle := slope.origin + (Vector2(0, slope.width / 2.0) if down.x != 0 else Vector2(slope.width / 2.0, 0))
				var low := Vector2i(((middle + Vector2(down) * (slope.run + 8.0) + Vector2(0, slope.sink)) / 16.0).floor())
				var high := Vector2i(((middle - Vector2(down) * 8.0) / 16.0).floor())
				ends = ends and again.heights.ramp_way(cell) == down and map.heights.at(low) == slope.level and map.heights.at(high) == slope.level + 1 \
					and not map.heights.is_slope(low) and not map.heights.is_slope(high) \
					and (map.heights.way(cell) == Vector2i.ZERO or map.heights.joined(cell, low)) and map.heights.joined(cell, high) == (map.heights.joined(cell, low))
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
	_check(not GroundBlend.new().material_for(1) == null and GroundBlend.new().material_for(11) == null, "wild ground blends, laid soils keep their edge")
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
						way_down = way_down or h2.slope_on(next).level == h2.at(start) - 1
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
		var to: Vector2 = w.bodies.carry(w.player.position, Vector2(way) * 2.0, w.player.behind)
		if not w.can_move_to(to):
			break
		w.player.step_to(to)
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
	var up := _walk(ramp + Vector2i.DOWN * 3, Vector2i.UP, 5.0)
	_check(h.at(up) == 1 and not h.is_face(up), "you walk up the ramp")
	var down := _walk(ramp + Vector2i.UP * 2, Vector2i.DOWN, 5.0)
	_check(h.at(down) == 0, "and down again")
	_check(_walk(ramp, Vector2i.LEFT, 2.0) == ramp, "but not off its side")
	_ridges()
	# a wide place with nothing in the way: a cliff to the south and one to the side
	for cell: Vector2i in w.creative.tools.square(ramp, 61):
		if w.creative.tools.square(cell, 7).any(func(near: Vector2i) -> bool: return h.slope_on(near) != null):
			continue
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
	_check(w.world_to_cell(w.player.position) == side + Vector2i(1, 2), "and lands beside the hill, as far down as the cliff is high")
	w.player.position = _at(side)
	var rocks: Array[Vector2i] = []
	for x in range(1, 4):
		for y in range(-1, 5):
			rocks.append(Vector2i(x, y))
	for down_there in rocks:
		w.set_tile(side + down_there, w.T.WALL)
	_check(not w.ledges.hop(Vector2i.RIGHT), "not into a wall")
	for down_there in rocks:
		w.set_tile(side + down_there, w.T.GRASS)


## Slopes to every side really climb: you, and creatures, end up higher on the screen too.
func _ridges() -> void:
	for down: Vector2i in Heights.DOWNS:
		var slope: Slope
		for cell: Vector2i in w.creative.tools.square(ramp, 121):
			var one := h.slope_on(cell)
			if one != null and one.way == down:
				slope = one
				break
		for cell: Vector2i in w.creative.tools.square(slope.cells.get_center(), 13):
			if TileDefs.get_def(w.get_tile(cell)).has("harvest"):
				w.set_place(cell, [w.T.GRASS, -1, -1])
		var across := Vector2(0, slope.width / 2.0) if down.x != 0 else Vector2(slope.width / 2.0, 0)
		var foot := slope.origin + across + Vector2(down) * (slope.run + 10.0) + Vector2(0, slope.sink)
		var crest := slope.origin + across - Vector2(down) * 10.0
		_check(_go(foot, -down, slope.run + 20.0).distance_to(crest) < 3.0, "%s: you walk up and stand %d px higher" % [down, foot.y - crest.y])
		_check(_go(crest, down, slope.run + 20.0).distance_to(foot) < 3.0, "and down again to the same place")
		var half := slope.origin + across + Vector2(down) * slope.run / 2.0 + Vector2(0, slope.sink / 2.0)
		_check(is_equal_approx(h.height_at(w.world_to_cell(half), half), slope.level + 0.5), "half way you are half way up")
		var off := Vector2i(absi(down.y), absi(down.x))
		var high := slope.origin + across + Vector2(down) * slope.run * 0.25 + Vector2(0, slope.sink * 0.25)
		var low := slope.origin + across + Vector2(down) * slope.run * 0.75 + Vector2(0, slope.sink * 0.75)
		for side: Vector2i in [off, -off]:
			_check(slope.holds(_go(high, side, 60.0)), "nobody walks off its high half %s" % side)
			var to: Vector2 = w.ledges.landing(side)
			_check(to != Vector2.INF and h.slope_at(w.world_to_cell(to), to) == null and h.at(w.world_to_cell(to)) == slope.level, "but you can hop off there")
			_go(low, side, 60.0)
			if slope.holds(w.player.position + Bodies.MIDDLE):
				to = w.ledges.landing(side)
				_check(to != Vector2.INF and h.at(w.world_to_cell(to)) == slope.level, "off its low half too")
			else:
				_check(h.at(w.world_to_cell(w.player.position)) == slope.level, "you step off its low half")
			var beside := low + Vector2(side) * (slope.width / 2.0 + (24.0 if side.y > 0 else 12.0))
			w.player.position = beside
			w.player.behind = null
			_go(beside, -side, 24.0)
			_check(slope.holds(w.player.position + Bodies.MIDDLE) or w.ledges.landing(-side) != Vector2.INF, "and onto it from the side %s" % side)
		_go(low, -down, slope.run * 0.75 + 14.0)
		_check(h.at(w.world_to_cell(w.player.position)) == slope.level + 1, "from the low half you walk on up")
		for x in range(-1, 2):   # close to the edge beside its crest
			var top := slope.origin + across - Vector2(down) * 9.0 + Vector2(off) * (slope.width / 2.0 + 14.0) + Vector2(off) * x * 5.0
			w.player.position = top
			w.player.behind = null
			_check(not w.can_move_to(top) or w.ledges.landing(down) != Vector2.INF, "you can hop off right beside its crest %s" % x)
		_check(w.bodies.pace(half, Vector2(-down)) < 1.0 and w.bodies.pace(half, Vector2(-down)) < w.bodies.pace(half, Vector2(down)), "up is slower than down")
		_check(not w.building.can_place("wall", w.world_to_cell(half)), "nothing is built on it")
		if down.x != 0:
			var behind := slope.origin + Vector2(down) * slope.run * 0.8 + Vector2(0, -12)
			behind = slope.origin + Vector2(down) * slope.run * 0.25 + Vector2(0, -12)
			_go(behind, Vector2i.DOWN, 60.0)
			_check(w.player.behind == slope and w.player.position.y > slope.origin.y + slope.sink - 8.0 and w.bodies.player_height() == slope.level, "you walk behind its high half, down to its foot")
			_go(w.player.position, down, slope.run)
			_check(w.player.behind == null, "and come out at the low end")
			var under := slope.origin + Vector2(down) * 14.0 + Vector2(0, slope.width + slope.sink + 12.0)
			_check(not slope.holds(_go(under, Vector2i.UP, 60.0)), "nor walk up the rock below it")


func _go(from: Vector2, way: Vector2i, px: float) -> Vector2:
	w.player.position = from
	for i in int(px):
		var to: Vector2 = w.bodies.carry(w.player.position, Vector2(way), w.player.behind)
		if not w.can_move_to(to):
			break
		w.player.step_to(to)
	return w.player.position


## Every kind of edge gets a ladder, then stairs.
func _climbs() -> void:
	var found := {Vector2i.DOWN: cliff}
	for cell: Vector2i in w.creative.tools.square(ramp, 81):
		var down := h.edge_way(cell)
		if down != Vector2i.ZERO and not found.has(down) and h.can_climb(cell) and h.at(cell - down) == h.at(cell) \
				and not w.creative.tools.square(cell, 9).any(func(near: Vector2i) -> bool: return h.slope_on(near) != null or w.landmarks.blocks(near)) \
				and (down == Vector2i.DOWN or not h.is_slope(cell - down)) and not h.is_slope(cell + down) and h.at(cell + down) == 0 \
				and not w.landmarks.blocks(cell) and not w.landmarks.blocks(cell + down) and not w.landmarks.blocks(cell - down):
			found[down] = cell
	_check(found.size() == 4, "an edge on every side")
	for down: Vector2i in found:
		var edge: Vector2i = found[down]
		for cell: Vector2i in w.creative.tools.square(edge, 5):
			if not h.is_slope(cell):
				w.set_place(cell, [w.T.GRASS, -1, -1])
		var low := edge + down + (Vector2i(down.x, 2) if down.x != 0 else Vector2i.ZERO)  # to a side you come out lower
		var high := edge - down * (h.face if down == Vector2i.DOWN else 1)
		_check(h.at(_walk(low, -down, 3.0)) == 0, "%s: closed at first" % down)
		_check(w.building.can_place("ladder", edge) and not w.building.can_place("ladder", low + down * 2), "a ladder goes on the edge, not on open ground")
		w.player.position = _at(low if down.x == 0 else edge + down)
		w.inventory.slots.fill(null)
		w.inventory.add("ladder", 1)
		w.inventory.select(0)
		w.controls.mouse_aim = false
		w.player.aim = Vector2i.ZERO
		for facing: Vector2i in [down, -down]:  # away from the hill, then towards it
			w.player.facing = facing
			w.controls.secondary()
			_check((w.get_tile(edge) == w.T.LADDER) == (facing == -down), "right click %s the hill" % ("towards" if facing == -down else "away from"))
		w.player.position = _at(low)
		_check(w.building.spot_for("stairs", low) != edge, "one ladder is enough for an edge")
		_check(h.at(_walk(low, -down, 2.0 if down == Vector2i.UP else 3.0)) == 1 and w.world_to_cell(w.player.position) == high, "you climb it %s %s" % [low, w.world_to_cell(w.player.position)])
		_check(_walk(high, down, 2.0 if down == Vector2i.UP else 3.0) == low, "and climb down")
		_check(not w.bodies._on_one_level(Rect2(_half_way(edge, low, down) - Vector2(5, 3), Vector2(10, 6)), true) and not w.can_spawn_at(edge), "creatures can't")
		w.player.position = _at(low if down.x == 0 else edge - down)
		w.player.facing = -down if down.x == 0 else down
		for i in 3:
			w.controls.attack()
		_check(w.get_tile(edge) != w.T.LADDER and w.inventory.count("ladder") + w.drops.get_child_count() > 0, "hitting it gives it back")
		w.set_tile(edge, w.T.LADDER)
		_check(not w.building.can_place("wall", edge) and not w.building.can_place("ladder", edge), "nothing else fits there")
		w.set_tile(edge, w.T.STAIRS)
		low += Vector2i(down.x, 0)  # stairs to a side are two tiles long
		_check(_walk(low, -down, 2.0 if down == Vector2i.UP else 3.0 + absi(down.x)) == high and w.bodies._on_one_level(Rect2(_half_way(edge, low, down) - Vector2(5, 3), Vector2(10, 6)), true), "stairs work for all")
		var sprite: Sprite2D = w._chunks.objects.get(edge)
		_check(sprite == null or int(sprite.region_rect.position.x) == (80 * Heights.SIDES.find(down) if down.x != 0 else 48 * (4 if down == Vector2i.DOWN else 3)), "with the picture for this side")
		w.player.position = _at(low + down)
		w.building.strike(edge)
		w.building.strike(edge)
		w.building.strike(edge)
		low -= Vector2i(down.x, 0)
		_check(w.get_tile(edge) != w.T.STAIRS and h.at(_walk(low, -down, 3.0)) == 0, "taken down, the edge is closed again")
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


func _half_way(edge: Vector2i, low: Vector2i, down: Vector2i) -> Vector2:
	return Vector2(_at(edge + down)) + Vector2(absi(low.x - edge.x) - 2, 2) * 8.0 * Vector2(down.x, 1) if down.x != 0 else _at(low) - Vector2(down) * 6.0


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
