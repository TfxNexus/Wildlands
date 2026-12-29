extends SceneTree
## godot --headless --path . -s tests/bridge_test.gd
## Rope bridges and ropes (2.5, D-098): put one up, walk over and under it, take it down.

var _failed := 0
var w: Node2D
var h: Heights
var state: Node


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://bridge_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://bridge_test.cfg"
	Totals.path = "user://bridge_test_totals.json"
	state = root.get_node("GameState")
	state.setup_creative = true
	await _open()
	for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		await _over_a_valley(way)
	await _over_water()
	await _refused()
	_brush()
	await _saved()
	_ropes()
	await _old_world()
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
	h = w.heights


func _stand(cell: Vector2i) -> void:
	w.player.set_boating(false)
	w.level = Levels.of(h.real(cell))
	w.player.position = w.cell_to_world(cell)
	w.player.behind = null


func _walk(way: Vector2i, px: int) -> float:
	var from: Vector2 = w.player.position
	for i in px * 2:
		var to: Vector2 = w.bodies.carry(w.player.position, Vector2(way) * 0.5, w.player.behind)
		if w.can_move_to(to):
			w.player.step_to(to)
	return from.distance_to(w.player.position)


## High ground with a bridge possible this way: the cell on the edge.
func _edge(way: Vector2i, height: int, longest: int = 16) -> Vector2i:
	var home: Vector2i = w.map.spawn
	for reach in 160:
		for x in range(-reach, reach + 1):
			for y: int in (range(-reach, reach + 1) if absi(x) == reach else [-reach, reach]):
				var cell := home + Vector2i(x, y)
				if h.at(cell) != height or not w.bridges._is_gap(cell + way, height) or not w.bridges._can_stand(cell, height):
					continue
				var plan: RefCounted = w.bridges._span(cell + way, way, height)
				if plan.why == "" and plan.cells.size() > 2 and plan.cells.size() <= longest:
					return cell
	return Vector2i.MAX


func _give(id: String, amount: int) -> void:
	state.inventory.add(id, amount)
	for i in 9:
		state.inventory.select(i)
		if state.inventory.held() == id:
			return


func _over_a_valley(way: Vector2i) -> void:
	print("Over a valley, ", way)
	var edge := _edge(way, 1)
	_check(edge != Vector2i.MAX, "two hills to join")
	if edge == Vector2i.MAX:
		return
	_stand(edge)
	w.refresh_view()
	var plan: RefCounted = w.bridges.plan(edge + way)
	var many: int = plan.cells.size()
	_check(plan.why == "" and many > 2, "from edge to edge, %d tiles" % many)
	Crafting.costless = false
	state.inventory.remove("bridge", state.inventory.count("bridge"))
	_give("bridge", many - 1)
	w.bridges.build(edge + way)
	_check(h.decks.is_empty() and state.inventory.count("bridge") == many - 1, "not with too few pieces")
	_give("bridge", 3)
	w.controls.mouse_aim = false
	w.player.facing = way
	w.controls.aim.pointer = null
	var below: Array = plan.cells.map(func(c: Vector2i) -> int: return w.get_tile(Levels.flat(c)))
	w.building.place()
	_check(h.decks.size() == many and state.inventory.count("bridge") == 2, "it takes one piece for each tile")
	_check(below == plan.cells.map(func(c: Vector2i) -> int: return w.get_tile(Levels.flat(c))), "the ground below is as it was")
	await process_frame
	_check(w.bridges._parts.size() == 1, "it is drawn")
	_walk(way, 16 * 3)
	_check(w.level == 2 and w.player.position.distance_to(w.cell_to_world(edge + way * 3)) < 3.0, "you walk onto it")
	_check(is_equal_approx(w.bodies.player_height(), 1.0) and not w.in_hill(), "as high as the hills, and not in one")
	_check(w.biome_at(w.world_to_cell(w.player.position)) != "cave", "in the open air")
	await process_frame
	_check(w.player.z_index > w.bridges._decks.z_index and w.clock.deep == 0.0 and w.inside._cover.is_empty(), "above the planks, in daylight")
	var side := Vector2i(way.y, way.x)
	_check(_walk(side, 40) < 14.0 and _walk(-side, 40) < 24.0 and w.level == 2, "its ropes keep you on it")
	w.player.position = w.cell_to_world(edge + way * 3)
	_walk(way, 16 * (many - 1))
	_check(w.level == 0 and h.at(w.world_to_cell(w.player.position)) == 1, "and off again on the other side")
	_walk(-way, 16 * (many + 2))
	_check(w.level == 0 and w.world_to_cell(w.player.position) == edge - way or w.level == 0 and h.at(w.world_to_cell(w.player.position)) == 1, "and back")
	# under it
	var middle := Vector2i.MAX
	for cell: Vector2i in plan.cells:
		var low := Levels.flat(cell)
		if h.at(low) == 0 and w.is_open(low) and w.is_open(low + side) and w.is_open(low - side) and w.is_open(low + side * 2) \
				and h.at(low + side) == 0 and h.at(low - side) == 0 and h.at(low + side * 2) == 0:
			middle = low
	if middle != Vector2i.MAX:
		_stand(middle + side * 2)
		w.bridges.update()
		_check(w.player.z_index == 0, "below you are below")
		_walk(-side, 32)
		_check(w.level == 0 and w.world_to_cell(w.player.position) == middle, "you walk under it")
		w.bridges.update()
		_check(w.bridges._faded != w.bridges.NONE, "and see yourself through it")
		_walk(-side, 16)
		_check(w.level == 0 and h.at(w.world_to_cell(w.player.position)) == 0, "and out")
		# someone above can't reach someone below
		_stand(Levels.on(middle, 2))
		_check(w.level == 2, "on it again")
		var slime: Node2D = w.spawner._add(w.cell_to_world(middle), false)
		slime.set_physics_process(false)
		_check(w.apart(slime.level, slime.position), "a slime below can't bite you")
		slime.queue_free()
		await process_frame
		_check(w.minimap._color_of(middle) == Color("c8966c"), "it is on the map")
	# creatures cross as well
	var one: Node2D = w.spawner._add(w.cell_to_world(edge), false)
	one.set_physics_process(false)
	for i in many * 20:
		one._move((w.cell_to_world(edge + way * (many + 1)) - one.position).limit_length(1.0))
	_check(one.level == 0 and one.position.distance_to(w.cell_to_world(edge + way * (many + 1))) < 20.0, "a slime crosses too")
	one.queue_free()
	await process_frame
	# down again
	_stand(edge)
	var deck: Vector2i = plan.cells[0]
	_check(w.controls.aim.touch(edge + way) == deck and w.building.piece_at(deck) == "bridge", "you point at it from the edge")
	_stand(plan.cells[1])
	for i in 8:
		w.building.strike(deck)
	_check(h.decks.size() == many, "it stays while you are on it")
	_stand(edge)
	for i in 8:
		if h.decks.has(deck):
			w.building.strike(deck)
	_check(h.decks.is_empty(), "a few hits take all of it down")
	_check(not plan.cells.any(func(c: Vector2i) -> bool: return state.places.has(c)), "without a trace")
	var back: int = state.inventory.count("bridge")
	for drop: Node2D in w.drops.all():
		if drop.id == "bridge":
			back += drop.amount
			drop.queue_free()
	_check(back == many + 2, "and you get the pieces back")
	Crafting.costless = true
	await process_frame


func _over_water() -> void:
	print("Over water")
	var edge := _edge(Vector2i.RIGHT, 0, 12)
	_check(edge != Vector2i.MAX, "a narrow piece of water")
	if edge == Vector2i.MAX:
		return
	_stand(edge)
	w.bridges.build(edge + Vector2i.RIGHT)
	var many := h.decks.size()
	_walk(Vector2i.RIGHT, 32)
	_check(many > 2 and w.level == 1 and h.at(w.world_to_cell(w.player.position)) == 0, "a bridge over it")
	_check(w.biome_at(w.world_to_cell(w.player.position)) != "cave", "no cave")
	var mid := edge + Vector2i.RIGHT * 2
	_check(w.get_tile(mid) == w.T.WATER, "the water is still there")
	_check(w.controls.aim.touch(Levels.on(mid + Vector2i.DOWN, 1)) == mid + Vector2i.DOWN, "you can fish and drink from it")
	# the raft goes under it
	w.level = 0
	w.player.position = w.cell_to_world(mid)
	w.player.set_boating(true)
	_check(w.can_move_to(w.cell_to_world(mid)), "the raft fits under it")
	w.player.step_to(w.cell_to_world(mid))
	_check(w.level == 0, "and stays on the water")
	w.player.set_boating(false)
	_stand(edge)
	w.creative.tools.erase(mid)
	w.creative.tools.finish()
	_check(h.decks.is_empty(), "creative takes it away in one click")
	w.creative.tools.undo()
	_check(h.decks.size() == many, "undo brings it back")
	w.creative.tools.redo()
	_check(h.decks.is_empty(), "redo")
	await process_frame


func _refused() -> void:
	print("Where it can't go")
	var home: Vector2i = w.map.spawn
	_stand(home)
	_check(w.bridges.plan(home + Vector2i.RIGHT).why != "", "not on open ground")
	w.level = -1
	_check(w.bridges.plan(home).why != "", "not in a cave")
	w.level = 0
	var edge := _edge(Vector2i.RIGHT, 1)
	_stand(edge)
	w.bridges.build(edge + Vector2i.RIGHT)
	var many := h.decks.size()
	w.bridges.build(edge + Vector2i.RIGHT)
	_check(h.decks.size() == many, "not twice")
	var deck: Vector2i = h.decks.keys()[1]
	_check(not w.building.can_place("torch", deck) and w.blocks.why_not("dirt_block", deck) != "", "nothing is built on it")
	w.creative.tools.erase(Levels.flat(deck))
	w.creative.tools.finish()
	_check(h.decks.is_empty(), "gone")
	await process_frame


func _brush() -> void:
	print("Creative brush")
	var edge := _edge(Vector2i.DOWN, 1)
	w.creative.brush = "BRIDGE_NS"
	w.creative.tools.paint(edge + Vector2i.DOWN * 3)
	w.creative.tools.finish()
	_check(h.decks.size() > 2, "one click, a whole bridge")
	w.creative.tools.undo()
	_check(h.decks.is_empty(), "one undo")
	w.creative.tools.paint(w.map.spawn)
	w.creative.tools.finish()
	_check(h.decks.is_empty(), "nothing on open ground")


func _saved() -> void:
	print("Saving")
	var edge := _edge(Vector2i.RIGHT, 1)
	_stand(edge)
	w.bridges.build(edge + Vector2i.RIGHT)
	var deck: Vector2i = Levels.on(edge + Vector2i.RIGHT * 2, 2)
	_stand(deck)
	var decks := h.decks.duplicate()
	var at: Vector2 = w.player.position
	w.drops.spawn("stone", 2, 0, at + Vector2(32, 0))
	_check(w._saver.save(), "saved")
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
	_check(h.decks == decks, "the bridge is back")
	_check(w.level == 2 and w.player.position.distance_to(at) < 1.0, "and you on it")
	_check(w.drops.all().any(func(d: Node2D) -> bool: return d.level == 2), "with your things")
	_check(w.sees(deck) and w.sees(Levels.flat(deck)), "you see it, and what is below")


func _ropes() -> void:
	print("Ropes")
	for x in range(-60, 60):
		for y in range(-60, 60):
			var cell: Vector2i = w.map.spawn + Vector2i(x, y)
			if h.edge_way(cell) == Vector2i.DOWN and h.can_climb(cell) and w.building.can_place("rope", cell) and w.is_open(cell + Vector2i.DOWN):
				w.set_tile(cell, w.T.HANGING_ROPE)
				_check(h.way(cell) == Vector2i.DOWN and not h.creatures_fit(cell), "a rope is a way up that creatures can't take")
				_check(w._chunks.objects.has(cell) or not w._chunks.is_drawn(cell), "drawn")
				_stand(cell + Vector2i.DOWN)
				_walk(Vector2i.UP, 60)
				_check(h.at(w.world_to_cell(w.player.position)) == 1, "you climb it")
				_stand(cell)
				w._process(0.01)
				_check(is_equal_approx(w.player.climb_scale, Balance.num("climb", "rope_speed")), "slowly")
				return
	_check(false, "an edge for a rope")


## A world from before the hills has no levels, but it has water.
func _old_world() -> void:
	print("A flat world")
	w.queue_free()
	await process_frame
	await process_frame
	state.new_run()
	state.world_gen = 5
	state.world_seed = 12345
	state.pending_load = true
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await process_frame
	_calm()
	_check(not h.hilly, "flat")
	Crafting.costless = true
	var edge := _edge(Vector2i.RIGHT, 0, 14)
	_stand(edge)
	w.bridges.build(edge + Vector2i.RIGHT)
	_walk(Vector2i.RIGHT, 32)
	_check(w.level == 1 and h.decks.size() > 2, "a bridge over water there too")
	_check(_walk(Vector2i.DOWN, 30) < 14.0 or w.is_open(edge + Vector2i(2, 1)), "that you can't fall off")
	_walk(Vector2i.RIGHT, 16 * (h.decks.size() + 1))
	_check(w.level == 0, "to the other side")
