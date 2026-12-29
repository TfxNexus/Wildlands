extends SceneTree
## The endless map inside the running game.
## godot --headless --path . -s tests/endless_world_test.gd

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
	Drops.instant = true  # loot goes straight to the bag; drops_test.gd covers the ground
	SaveSystem.base = "user://endless_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://endless_test_settings.cfg"
	Totals.path = "user://endless_test_totals.json"
	var w = await _open(12345)
	var state = root.get_node("GameState")
	_check(w.map != null and state.world_gen == SaveSystem.WORLD_GEN, "a new game uses the endless map")
	_check(w.is_walkable(w.player.position), "the start is walkable")
	_check(not state.has_bed(), "no bed at the start")

	# travel far west and north, which was off the map before
	var goal: Vector2i = w.map.spawn + Vector2i(-1500, -900)
	for step in 60:
		w.player.position = w.ground.map_to_local(w.map.spawn + (goal - w.map.spawn) * (step + 1) / 60)
		await process_frame
		await process_frame
	_check(w._chunks.is_drawn(goal) and w.map.is_loaded(w.map.chunk_of(goal)), "far land is drawn")
	_check(w._grid.size() < 100000, "old chunks are forgotten (%d tiles held)" % w._grid.size())
	_check(not w.map.is_loaded(w.map.chunk_of(w.map.spawn)), "the start chunk was unloaded")
	_check(w.minimap.is_explored(goal), "the minimap follows")
	_check(not w.landmarks.sites.is_empty(), "%d landmarks planned on the way" % w.landmarks.sites.size())

	# stand on dry ground out there, change a tile, save and reload
	var spot := _dry_near(w, goal)
	w.player.position = w.ground.map_to_local(spot)
	var changed := spot + Vector2i(1, 0)
	w.set_tile(changed, w.T.CAMPFIRE)
	state.bed = Vector2i(-1, -1)  # a real place now, not "no bed"
	await process_frame
	var around := {}
	for x in range(-20, 21):
		for y in range(-20, 21):
			around[spot + Vector2i(x, y)] = w.get_tile(spot + Vector2i(x, y))
	_check(w._saver.save(), "saves far from the start")
	w.free()
	_check(state.load_game() == "", "loads again")
	var w2 = await _open(0)
	_check(w2.world_to_cell(w2.player.position) == spot, "same place after loading")
	_check(w2.get_tile(changed) == w2.T.CAMPFIRE, "the change is still there")
	var same := true
	for cell: Vector2i in around:
		same = same and w2.get_tile(cell) == around[cell]
	_check(same, "the land around is identical")
	_check(state.bed == Vector2i(-1, -1), "a bed at (-1, -1) is kept")
	_check(w2.minimap.is_explored(spot) and w2.minimap.is_explored(w2.map.spawn), "explored map is kept")

	# walk away and come back: unloading must not lose the change
	w2.map.update(spot + Vector2i(1000, 0))
	_check(w2.get_tile(changed) == w2.T.CAMPFIRE, "the change survives unloading")

	# the raft: board, steer, save aboard, go ashore
	var shore := _shore_near(w2, w2.map.spawn)
	w2.player.position = w2.ground.map_to_local(shore[0])
	w2.player.facing = shore[1] - shore[0]
	w2.inventory.add("raft", 1)
	var island: int = state.island
	w2._actions.place()
	_check(w2.player.boating and w2.world_to_cell(w2.player.position) == shore[1], "Q boards the raft")
	_check(state.island == island and not w2.sailing and w2.inventory.count("raft") == 1,
		"same world, raft kept")
	_check(w2.can_move_to(w2.player.position), "the raft moves on water")
	var boat: Boat = w2.player._boat
	_check(boat.visible and boat.paddle.visible, "the raft and paddle are shown")
	for way: Array in [[Vector2.UP, 1, false], [Vector2.DOWN, 0, false],
			[Vector2.RIGHT, 2, false], [Vector2.LEFT, 2, true]]:
		boat.advance(way[0], true, 0.05)
		_check(boat.heading == Vector2i(way[0]) and boat.paddle.region_rect.position.y == way[1] * Boat.CELL
				and boat.paddle.flip_h == way[2], "the raft turns to %s" % way[0])
	var first := boat.paddle.region_rect.position.x
	boat.advance(Vector2.LEFT, true, 1.0 / Boat.STROKE_FPS)
	_check(boat.paddle.region_rect.position.x != first, "the paddle strokes")
	boat.advance(Vector2.ZERO, false, 0.05)
	_check(boat.heading == Vector2i.LEFT
			and boat.paddle.region_rect.position.x == Boat.STOWED_COLUMN * Boat.CELL,
			"stopping keeps the heading and stows the paddle")
	_check(not w2.can_move_to(w2.ground.map_to_local(shore[0])), "but not onto land")
	_check(w2._saver.save(), "saves aboard")
	w2.free()
	_check(state.load_game() == "", "loads aboard")
	var w3 = await _open(0)
	_check(w3.player.boating and w3.world_to_cell(w3.player.position) == shore[1], "still aboard")
	await _fish_aboard(w3)
	w3.player.position = w3.ground.map_to_local(shore[1])
	w3.controls.mouse_aim = false
	w3.player.facing = shore[0] - shore[1]
	w3.controls.secondary()  # the rod is still in hand
	_check(not w3.player.boating and w3.world_to_cell(w3.player.position) == shore[0], "right click on land goes ashore, rod in hand")
	_check(not w3.player._boat.visible and not w3.player._boat.paddle.visible, "no raft ashore")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(1 if _failed else 0)


## Right click with a rod on the raft: at sea, then on a small lake.
func _fish_aboard(w: Node) -> void:
	Drops.instant = false  # the catch has to fly to the raft
	w.water_life.set_process(false)
	for c in w.water_life.all():
		c.free()
	w.inventory.add("rod", 1)
	for i in 9:
		w.inventory.select(i)
		if w.inventory.held() == "rod":
			break
	_check(w.inventory.held() == "rod", "rod in hand")
	w.player.position = w.ground.map_to_local(_deep_sea_near(w, w.map.spawn))
	await process_frame
	var before := _fish_count(w)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	w.controls._unhandled_input(click)
	_check(w.fishing.active and w.player.boating, "right click casts from the raft")
	for i in 10:
		await process_frame
	_check(w.fishing.active, "the cast is not cut short")
	w.fishing.catch_chance = 1.0
	w.fishing.advance(Fishing.MAX_WAIT)
	for i in 240:
		if _fish_count(w) > before:
			break
		await physics_frame
	_check(_fish_count(w) == before + 1, "the catch reaches the raft")
	var seen := _catches(w)
	_check(seen.has("tuna") and seen.has("sardine"), "tuna bite in deep sea (%s)" % seen)

	# a small lake with a sandy edge in the swamp
	var middle := _dry_near(w, w.map.spawn)
	for x in range(-9, 10):
		for y in range(-9, 10):
			var ring := maxi(absi(x), absi(y))
			w.set_tile(middle + Vector2i(x, y), w.T.WATER if ring <= 6 else (w.T.SAND if ring == 7 else TileDefs.id_of("SWAMP")))
	w.player.position = w.ground.map_to_local(middle)
	seen = _catches(w)
	_check(seen.has("catfish") and not seen.has("tuna"), "a small lake has the fish of its shore (%s)" % seen)
	Drops.instant = true


func _fish_count(w: Node) -> int:
	var total := 0
	for entry: Dictionary in Catches.table():
		total += w.inventory.count(entry["item"])
	return total


## What 60 casts next to the player bring up.
func _catches(w: Node) -> Dictionary:
	var seen := {}
	var cell: Vector2i = w.world_to_cell(w.player.position) + Vector2i.RIGHT
	seed(1)
	for i in 60:
		var id := Catches.at(w, cell)
		seen[id] = int(seen.get(id, 0)) + 1
	return seen


func _deep_sea_near(w: Node, from: Vector2i) -> Vector2i:
	for reach in range(0, 1200, 12):
		for x in range(-reach, reach + 1, 12):
			for y in range(-reach, reach + 1, 12):
				var cell := from + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == reach and w.get_tile(cell) == w.T.WATER \
						and Catches._is_deep(w, cell) and Catches._is_deep(w, cell + Vector2i.RIGHT) \
						and w._actions.reaches_open_sea(cell):
					return cell
	return from


func _open(world_seed: int) -> Node:
	var w = load("res://main.tscn").instantiate()
	w.world_seed = world_seed
	root.add_child(w)
	await process_frame
	await process_frame
	return w


## [land cell, water cell next to it]
func _shore_near(w: Node, from: Vector2i) -> Array:
	for reach in range(0, 300):
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				var cell := from + Vector2i(x, y)
				if w.is_walkable(w.ground.map_to_local(cell)) and w.get_tile(cell + Vector2i.RIGHT) == w.T.WATER:
					return [cell, cell + Vector2i.RIGHT]
	return [from, from]


func _dry_near(w: Node, from: Vector2i) -> Vector2i:
	for reach in range(0, 200):
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				var cell := from + Vector2i(x, y)
				var open := func(c: Vector2i) -> bool: return w.is_walkable(w.ground.map_to_local(c))
				if open.call(cell) and open.call(cell + Vector2i(1, 0)):
					return cell
	return from
