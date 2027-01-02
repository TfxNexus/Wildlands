extends SceneTree
## Rails, mine carts and lifts (2.7, D-124).
##   godot --headless --path . -s tests/carts_test.gd

const STEP := 1.0 / 60.0

var state: Node
var w: Node2D
var o := Vector2i.ZERO   # the corner of a flat field
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failed += 1


func _start() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.spawner.enabled = false
	w.animals.enabled = false
	w.water_life.enabled = false


func _run() -> void:
	state = root.get_node("GameState")
	SaveSystem.base = "user://test_carts_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_carts.cfg"
	Totals.path = "user://test_carts_totals.json"
	Drops.instant = true
	await _start()
	_field()
	_laying()
	_riding()
	_bends()
	_junction()
	_pushing()
	_people()
	await _lift()
	await _mine()
	await _tunnel()
	await _saved()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	quit(mini(failed, 1))


func _type(cell: Vector2i) -> String:
	return TileDefs.get_def(w.get_tile(cell))["name"]


func _field() -> void:
	var here: Vector2i = w.world_to_cell(w.player.position)
	for reach in range(0, 40):
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				var box := Rect2i(here + Vector2i(x, y), Vector2i(16, 12))
				if maxi(absi(x), absi(y)) == reach and w.heights.is_level(box) and w.heights.at(box.position) == 0:
					o = box.position
					for cell: Vector2i in load("res://build_tools.gd").filled(box):
						w.set_tile(cell, TileDefs.id_of("GRASS"))
					_stand(o)
					w.player.set_physics_process(false)
					w.set_process(false)
					return


func _stand(cell: Vector2i) -> void:
	w.player.position = w.cell_to_world(cell)
	w.level = Levels.of(cell)


func _clear() -> void:
	w.carts.leave()
	for cell: Vector2i in load("res://build_tools.gd").filled(Rect2i(o, Vector2i(16, 12))):
		state.storage.erase(cell)
		w.set_tile(cell, TileDefs.id_of("GRASS"))


func _lay(cells: Array) -> void:
	for cell: Vector2i in cells:
		w.set_tile(o + cell, TileDefs.id_of("RAILS"))


func _line(from: int, to: int, y: int) -> Array:
	return range(from, to + 1).map(func(x: int) -> Vector2i: return Vector2i(x, y))


func _ride(dir: Vector2, seconds: float) -> void:
	for i in int(seconds / STEP):
		w.carts.carry(dir, STEP)


func _roll(seconds: float) -> void:
	for i in int(seconds / STEP):
		w.carts.update(STEP)


func _at() -> Vector2i:
	return w.world_to_cell(w.player.position) - o


func _laying() -> void:
	print("Laying them")
	var line: Array = load("res://build_drag.gd").shape("rails", Vector2i(0, 0), Vector2i(4, 2))
	_check(line.size() == 7 and line.has(Vector2i(4, 0)) and line.has(Vector2i(4, 2)) and not line.has(Vector2i(0, 2)), "a drag goes round one corner")
	_check(load("res://build_drag.gd").shape("rails", Vector2i(3, 5), Vector2i(3, 5)).size() == 1, "one click, one piece")
	_check(w.building.why_not("rails", o + Vector2i(2, 2)) == "", "on the ground")
	_check(w.building.why_not("mine_cart", o + Vector2i(2, 2)) == "A cart goes on rails", "a cart does not")
	w.inventory.add("rails", 3)
	w.inventory.add("mine_cart", 1)
	for x in 3:
		w.building.put("rails", o + Vector2i(2 + x, 2))
	_check(w.carts.mask(o + Vector2i(2, 2)) == 2 and w.carts.mask(o + Vector2i(3, 2)) == 10 and w.carts.mask(o + Vector2i(4, 2)) == 8, "they join up")
	w.set_tile(o + Vector2i(3, 1), TileDefs.id_of("COBBLES"))
	_check(w.carts.mask(o + Vector2i(3, 2)) == 10, "but not to a path")
	_check(w.building.why_not("mine_cart", o + Vector2i(3, 2)) == "", "now the cart fits")
	w.building.put("mine_cart", o + Vector2i(3, 2))
	_check(_type(o + Vector2i(3, 2)) == "MINE_CART" and w.carts.has_rails(o + Vector2i(3, 2)) and w.inventory.count("mine_cart") == 0, "it stands on them")
	w.building._take_back(o + Vector2i(3, 2), "mine_cart")
	_check(_type(o + Vector2i(3, 2)) == "RAILS" and w.inventory.count("mine_cart") == 1, "and comes off again")
	for id: String in ["rails", "mine_cart", "chest_cart", "lift"]:
		_check(ItemDefs.order().has(id) and Icons.has(id) and Crafting.recipes().any(func(r: Dictionary) -> bool: return r["output"].has(id)), "%s: item, icon and recipe" % id)
	_clear()


func _riding() -> void:
	print("Riding")
	_lay(_line(1, 13, 3))
	w.set_tile(o + Vector2i(1, 3), TileDefs.id_of("MINE_CART"))
	_stand(o + Vector2i(1, 4))
	_check(w.building.interact(o + Vector2i(1, 3)) and w.carts.is_riding() and _type(o + Vector2i(1, 3)) == "RAILS", "you get in")
	_ride(Vector2.UP, 0.5)
	_check(_at() == Vector2i(1, 3), "not off the rails")
	_ride(Vector2.RIGHT, 0.6)
	var fast: float = w.carts.mine.speed
	_check(_at().x > 2 and fast > 100.0, "it picks up speed (%d, x %d)" % [fast, _at().x])
	_ride(Vector2.RIGHT, 3.0)
	_check(_at() == Vector2i(13, 3) and w.player.position.distance_to(w.cell_to_world(o + Vector2i(13, 3))) < 0.1, "it stops at the end of the track")
	_ride(Vector2.LEFT, 0.5)
	_ride(Vector2.ZERO, 6.0)
	_check(w.carts.mine.speed == 0.0 and _at().x < 12, "and rolls out when you let go (x %d)" % _at().x)
	var at := _at()
	w.player.set_physics_process(true)
	w.carts.get_out()
	_check(not w.carts.is_riding() and _type(o + at) == "MINE_CART" and w.player.carried == null, "you get out, the cart stays")
	w.player._fly_on(1.0)
	w.player.set_physics_process(false)
	_check(_at() == at + Vector2i.DOWN and w.bodies.has_room(w.player.position), "beside it")
	_clear()


func _bends() -> void:
	print("Bends")
	# a ring of 8 x 6
	var ring: Array = load("res://build_tools.gd").outline(Rect2i(2, 2, 8, 6))
	_lay(ring)
	w.set_tile(o + Vector2i(5, 2), TileDefs.id_of("MINE_CART"))
	w.carts.board(o + Vector2i(5, 2))
	var seen := {}
	var last: Vector2 = w.player.position
	var jump := 0.0
	var off := false
	for i in 900:
		w.carts.carry(Vector2.RIGHT if i < 40 else Vector2.ZERO, STEP)
		w.carts.mine.speed = maxf(w.carts.mine.speed, 90.0)
		seen[_at()] = true
		off = off or not ring.has(_at())
		jump = maxf(jump, w.player.position.distance_to(last))
		last = w.player.position
	_check(seen.size() == ring.size() and not off, "round and round (%d of %d tiles)" % [seen.size(), ring.size()])
	_check(jump < 4.0, "without a jerk (%.1f px)" % jump)
	_clear()


func _junction() -> void:
	print("Junctions")
	for steer: Vector2 in [Vector2.RIGHT, Vector2(0.7, -0.7), Vector2(0.7, 0.7)]:
		_lay(_line(1, 12, 5) + [Vector2i(6, 4), Vector2i(6, 3), Vector2i(6, 6), Vector2i(6, 7)])
		w.set_tile(o + Vector2i(1, 5), TileDefs.id_of("MINE_CART"))
		w.carts.board(o + Vector2i(1, 5))
		_ride(steer, 4.0)
		var want := Vector2i(12, 5) if steer.y == 0.0 else Vector2i(6, 3 if steer.y < 0.0 else 7)
		_check(_at() == want, "steering %s ends at %s (%s)" % [steer, want, _at()])
		_clear()


func _pushing() -> void:
	print("Pushing")
	_lay(_line(1, 13, 3))
	w.set_tile(o + Vector2i(3, 3), TileDefs.id_of("CHEST_CART"))
	state.storage[o + Vector2i(3, 3)] = [["wood", 7, 0]]
	_stand(o + Vector2i(2, 3))
	_check(not w.carts.push(Vector2i.UP, 1.0), "nothing above you")
	_check(w.carts.push(Vector2i.RIGHT, 1.0) and _type(o + Vector2i(3, 3)) == "RAILS", "walking against it pushes it")
	_roll(8.0)
	var found := -1
	for x in 14:
		if _type(o + Vector2i(x, 3)) == "CHEST_CART":
			found = x
	_check(found > 4 and state.storage.get(o + Vector2i(found, 3), []) == [["wood", 7, 0]], "it rolls on with what is in it (to %d)" % found)
	_check(not state.storage.has(o + Vector2i(3, 3)), "and leaves nothing behind")
	_check(w.building.interact(o + Vector2i(found, 3)), "right click opens it")
	w.storage_menu.set_open(false)
	_check(not w.carts.shove(o + Vector2i(found, 3), Vector2i.UP, 50.0), "not off its rails")
	# two in a row, against a wall
	w.set_tile(o + Vector2i(1, 3), TileDefs.id_of("MINE_CART"))
	w.set_tile(o + Vector2i(12, 3), TileDefs.id_of("WALL"))
	w.carts.board(o + Vector2i(1, 3))
	for i in 600:
		w.carts.carry(Vector2.RIGHT, STEP)
		w.carts.update(STEP)
	_check(_type(o + Vector2i(11, 3)) == "CHEST_CART" and _at() == Vector2i(10, 3), "yours pushes it up to the wall (%s, you %s)" % [_type(o + Vector2i(11, 3)), _at()])
	_clear()


func _people() -> void:
	print("What gets in the way")
	_lay(_line(1, 13, 3))
	w.set_tile(o + Vector2i(1, 3), TileDefs.id_of("MINE_CART"))
	w.carts.board(o + Vector2i(1, 3))
	var slime: Creature = null
	w.spawner.restore(w.cell_to_world(o + Vector2i(8, 3)), 30, false, false, 0)
	for one: Creature in w.creatures():
		if w.cell_of(one) == o + Vector2i(8, 3):
			slime = one
	_ride(Vector2.RIGHT, 2.0)
	_check(slime != null and slime.hp < 30, "a fast cart hurts it")
	w.player.start_hit_recovery(w.player.position + Vector2(0, 5))
	var before: Vector2 = w.player.position
	w.player._update_hit_recovery(0.05)
	_check(w.player.position == before, "a hit does not knock you off")
	w.creative.teleport(o + Vector2i(2, 9))
	_check(not w.carts.is_riding() and _at() == Vector2i(2, 9), "going elsewhere leaves it behind")
	_clear()


func _lift() -> void:
	print("Lifts")
	var top := Vector2i.MAX
	for cell: Vector2i in load("res://build_tools.gd").filled(Rect2i(o + Vector2i(2, 2), Vector2i(12, 8))):
		if top == Vector2i.MAX and w.building.why_not("lift", cell) == "" and w.lifts.problem(Levels.on(cell, -1)) == "":
			top = cell
	var mid := Levels.on(top, -1)
	var low := Levels.on(top, -2)
	_stand(o)
	w.inventory.add("lift", 2)
	w.building.put("lift", top)
	_check(_type(top) == "LIFT" and _type(mid) == "LIFT_END" and w.is_open(mid + Vector2i.DOWN), "it digs its station below")
	_check(w.lifts.interact(top) and w.level == -1 and Levels.flat(w.world_to_cell(w.player.position)) == top + Vector2i.DOWN, "down")
	_check(w.building.piece_at(mid) == "", "it only comes down from the top")
	_check(w.building.why_not("lift", mid) == "", "you can build on")
	w.building.put("lift", mid)
	_check(_type(mid) == "LIFT" and _type(low) == "LIFT_END" and w.inventory.count("lift") == 0, "to the Deeps")
	_check(w.lifts.interact(mid) and w.level == -1 and w.player.carried == w.lifts, "in the middle you choose")
	w.lifts.carry(Vector2.UP, STEP)
	_check(w.level == -1, "with a fresh press")
	w.lifts.carry(Vector2.ZERO, STEP)
	w.lifts.carry(Vector2.DOWN, STEP)
	_check(w.level == -2 and w.player.carried == null, "the Deeps")
	_check(w.building.why_not("lift", Levels.on(low, -3)) == "The rock is too hard here", "no further than the Core")
	w.lifts.interact(low)
	_check(w.level == -1, "up again")
	w.lifts.interact(mid)
	w.lifts.carry(Vector2.ZERO, STEP)
	w.lifts.carry(Vector2.LEFT, STEP)
	_check(w.level == -1 and w.player.carried == null, "or you step away")
	w.building._take_back(mid, "lift")
	_check(_type(mid) == "LIFT_END" and _type(low) == "CAVE_FLOOR" and w.inventory.count("lift") == 1, "the lower part comes off by itself")
	w.lifts.interact(mid)
	_check(w.level == 0, "the upper part still works")
	w.building._take_back(top, "lift")
	_check(_type(top) == "GRASS" and _type(mid) == "CAVE_FLOOR" and w.inventory.count("lift") == 2, "and then the rest")
	await process_frame


func _mine() -> void:
	print("The track of an old mine")
	w.set_process(true)
	_check(w.creative.find_site("mine"), "there is one")
	await process_frame
	var here: Vector2i = w.world_to_cell(w.player.position)
	var cart := Vector2i.MAX
	var rails := 0
	for cell: Vector2i in load("res://build_tools.gd").filled(Rect2i(here - Vector2i(12, 12), Vector2i(25, 25))):
		rails += int(w.carts.has_rails(cell))
		if _type(cell) == "MINE_CART":
			cart = cell
	_check(rails >= 28 and cart != Vector2i.MAX, "with rails and a cart (%d)" % rails)
	w.set_process(false)
	w.carts.board(cart)
	var seen := {}
	for i in 600:
		w.carts.carry(Vector2.RIGHT if i < 30 else Vector2.ZERO, STEP)
		w.carts.mine.speed = 90.0
		seen[w.world_to_cell(w.player.position)] = true
	_check(seen.size() == 28, "you can ride round it (%d tiles)" % seen.size())
	w.carts.leave()
	CaveGenerator.rules = 11
	var old := EndlessGenerator.new(12345, 11)
	_check(not TileDefs.get_def(old.tile_at(cart)).has("cart"), "not in older worlds")
	CaveGenerator.rules = SaveSystem.WORLD_GEN


## Rails that go into a hill.
func _tunnel() -> void:
	print("Into a hill")
	var found := false
	w.creative.find_site("hill")
	await process_frame
	var here: Vector2i = Levels.flat(w.world_to_cell(w.player.position))
	for cell: Vector2i in load("res://build_tools.gd").filled(Rect2i(here - Vector2i(24, 24), Vector2i(49, 49))):
		var up: Vector2i = Vector2i.UP
		if found or w.heights.at(cell) != 0 or not w.heights.is_cliff(cell + up) and w.heights.at(cell + up) != 1:
			continue
		var inner: Array = [1, 2, 3].map(func(i: int) -> Vector2i: return Levels.on(cell + up * i, 1))
		if not w.is_open(cell) or not w.is_open(cell + Vector2i.DOWN) or inner.any(func(c: Vector2i) -> bool: return w.heights.real(c) != c or w.heights.at(Levels.flat(c)) < 1):
			continue
		for c: Vector2i in inner:
			w.set_tile(c, w.T.CAVE_FLOOR)
		if not w.inside.is_dug(inner[0]) or not w.heights.joined(cell, cell + Vector2i.DOWN):
			continue
		found = true
		for c: Vector2i in [cell + Vector2i.DOWN, cell] + inner:
			w.set_tile(c, TileDefs.id_of("RAILS"))
		_check(w.carts.mask(cell) == 5 and w.carts.mask(inner[0]) == 5, "the rails join (%d, %d)" % [w.carts.mask(cell), w.carts.mask(inner[0])])
		w.set_tile(cell + Vector2i.DOWN, TileDefs.id_of("MINE_CART"))
		_stand(cell + Vector2i.DOWN)
		w.carts.board(cell + Vector2i.DOWN)
		_ride(Vector2.UP, 3.0)
		_check(w.level == 1 and w.world_to_cell(w.player.position) == inner[2], "you ride in")
		_ride(Vector2.DOWN, 3.0)
		_check(w.level == 0 and w.world_to_cell(w.player.position) == cell + Vector2i.DOWN, "and out")
		w.carts.leave()
	_check(found, "found a hillside")


func _saved() -> void:
	print("Saved")
	_stand(o)
	w.refresh_view()
	_clear()
	_lay(_line(1, 13, 3))
	w.set_tile(o + Vector2i(1, 3), TileDefs.id_of("MINE_CART"))
	w.set_tile(o + Vector2i(9, 3), TileDefs.id_of("CHEST_CART"))
	state.storage[o + Vector2i(9, 3)] = [["wood", 7, 0]]
	w.carts.shove(o + Vector2i(9, 3), Vector2i.RIGHT, 80.0)
	_roll(0.3)
	w.carts.board(o + Vector2i(1, 3))
	_ride(Vector2.RIGHT, 0.5)
	var here := _at()
	_check(w._saver.save(), "saved")
	w.queue_free()
	await process_frame
	await process_frame
	_check(state.load_game() == "", "loaded")
	state.pending_load = true
	await _start()
	_check(w.carts.is_riding() and _at() == here, "you still sit in it (%s, %s)" % [_at(), here])
	_roll(6.0)   # the other one goes on where it was going
	var chests: Array = state.storage.keys().filter(func(c: Vector2i) -> bool: return _type(c) == "CHEST_CART")
	_check(chests.size() == 1 and state.storage[chests[0]][0][1] == 7, "and the chest kept its things")
	w.player.set_physics_process(false)
	w.flow.on_died()
	_check(not w.carts.is_riding() and _type(o + here) == "MINE_CART", "when you die it stays there")
