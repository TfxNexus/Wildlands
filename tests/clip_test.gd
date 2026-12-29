extends SceneTree
## Bodies have a width, solid areas follow the pictures, and you can walk between the
## stones of a ruin (2.1: A-07, A-08, A-09).
##   godot --headless --path . -s tests/clip_test.gd

var _failed := 0
var w
var here: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://clip_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://clip_test_settings.cfg"
	Totals.path = "user://clip_test_totals.json"
	root.size = Vector2i(1440, 810)
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	w.set_process(false)
	w.spawner.set_process(false)
	w.animals.set_process(false)
	w.player.set_physics_process(false)
	for a: Node in w.animals.animals():
		a.free()
	here = w.world_to_cell(w.player.position)

	print("Width")
	for tile: String in ["WALL", "WATER", "FOREST", "ROCK", "BUSH", "CACTUS", "STORAGE"]:
		_clear()
		w.set_tile(here, TileDefs.id_of(tile))
		var solid: Rect2 = w.bodies.solid_box(here)
		var clean := true
		for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			w.player.position = solid.get_center() - way * 32.0
			for i in 60:  # without sliding round it
				if w.can_move_to(w.player.position + way):
					w.player.position += way
			var body := Rect2(w.player.position + Vector2(-5, -2), Vector2(10, 6))
			var gap := _gap(body, solid)
			clean = clean and not body.intersects(solid) and gap < 2.0
		_check(clean, "%s stops you at its edge from all four sides" % tile)

	print("Solid areas follow the pictures")
	var follows := true
	var roomy := true
	var nudged := {}
	for tile: String in ["FOREST", "SNOW_FOREST", "PALM", "SWAMP_TREE", "ROCK", "ORE", "PEAK", "BUSH", "HERB", "CACTUS", "MUSHROOM"]:
		_clear()
		for x in range(-6, 7):
			for y in range(-6, 7):
				if (x + y) % 2 == 0:
					w.set_tile(here + Vector2i(x, y), TileDefs.id_of(tile))
		for x in range(-6, 7):
			for y in range(-6, 7):
				var cell := here + Vector2i(x, y)
				if (x + y) % 2 == 0:
					var picture: Sprite2D = w._chunks.objects[cell]
					var solid: Rect2 = w.bodies.solid_box(cell)
					nudged[picture.position.x - _at(cell).x] = true
					follows = follows and is_equal_approx(solid.get_center().x, picture.position.x) \
						and solid.end.y <= picture.position.y + 2.0
				elif absi(x) < 6 and absi(y) < 6:
					w.player.position = _at(cell)
					roomy = roomy and w.bodies._fits(_at(cell), w.bodies.PLAYER, w.bodies.PLAYER_FOOT, false)
	_check(follows and nudged.size() > 4, "each box is under its picture, nudge included")
	_check(roomy, "an open tile always has room for you, whatever stands around it")

	print("Gaps")
	_clear()
	for x in range(-4, 5):
		w.set_tile(here + Vector2i(x, 0), w.T.WALL)
	w.set_tile(here, w.T.DOOR)
	var through := true
	for off in range(-7, 8):
		w.player.position = _at(here + Vector2i(0, 2)) + Vector2(off, 0)
		_walk(Vector2.UP, 90)
		through = through and w.player.position.y < _at(here).y - 8.0
	_check(through, "you slide through a door even when up to 7 px off its middle")
	w.player.position = _at(here + Vector2i(2, 2))
	_walk(Vector2.UP, 90)
	_check(w.player.position.y > _at(here).y, "but not through the wall beside it")
	var slime = w.spawner._add(_at(here + Vector2i(0, 2)), false)
	slime.set_physics_process(false)
	for i in 60:
		slime._move(Vector2(0, -1))
	_check(slime.position.y > _at(here).y, "a slime still can't use the door")
	slime.position = _at(here + Vector2i(2, 2))
	for i in 60:
		slime._move(Vector2(0, -1))
	_check(slime.position.y - 4.0 >= _at(here).y + 8.0, "and its body stops at the wall")
	slime.free()

	w.player.position = _at(here + Vector2i(0, 2)) + Vector2(6, 0)
	w.controls.mouse_aim = false
	w.player.set_physics_process(true)
	Input.action_press("move_up")
	for i in 70:
		await physics_frame
	Input.action_release("move_up")
	w.player.set_physics_process(false)
	_check(w.player.position.y < _at(here).y - 8.0, "holding the real key takes you through the door too")

	print("Never stuck")
	_clear()
	w.player.position = _at(here) + Vector2(6, 0)
	w.set_tile(here + Vector2i.RIGHT, w.T.WALL)  # built while leaning over its tile
	_walk(Vector2.LEFT, 30)
	_check(w.player.position.x < _at(here).x - 8.0, "you can step away from a wall built against you")
	w.player.position = _at(here) + Vector2(6, 0)
	_walk(Vector2.RIGHT, 60)
	_check(w.player.position.x < _at(here).x + 8.0, "but not through it")

	print("Places")
	for place: String in ["grassland", "forest", "desert", "snow", "swamp", "mountains", "cave", "hollow_tree", "well", "wreck"]:
		var size := 96 if place == "wreck" else 112
		var fine := true
		for part: Dictionary in w.landmarks.parts_of(place):
			for box: Array in part["rects"] + part["solid"]:
				fine = fine and box[0] >= 0 and box[1] >= 0 and box[2] <= size and box[3] <= size and box[0] < box[2] and box[1] < box[3]
			for box: Array in part["solid"]:
				# standing against the front you are in front, against the back behind
				fine = fine and box[3] + 2.0 > part["foot"] and box[1] - 4.0 < part["foot"]
		_check(fine, "%s: parts are in the picture and sort the right way round" % place)

	for place: String in ["grassland", "forest", "desert", "snow", "swamp", "mountains", "cave", "wreck"]:
		var big: bool = not place in ["cave", "wreck"]
		_place(place if big else "grassland", "ruin" if big else place)
		var sealed := _sealed()
		_check(sealed.is_empty(), "%s: no closed pockets %s" % [place, sealed.slice(0, 3)])
	var tower := _place("forest", "ruin")
	w.player.position = tower + Vector2(60, 125)
	_walk(Vector2.UP, 45)
	_check(w.player.position.y < tower.y + 85.0, "you can walk into the tower through its door")

	var corner := _place("grassland", "ruin")
	w.player.position = corner + Vector2(65, 125)
	_walk(Vector2.UP, 38)
	_check(w.player.position.y < corner.y + 95.0, "you walk under the arch of the ruin")
	var front := 0
	var behind := 0
	for s: Sprite2D in w.landmarks._big.back()[1]:
		if s.position.y > w.player.position.y:
			front += 1
		else:
			behind += 1
	_check(front > 0 and behind > 0, "with the arch in front of you and the back wall behind")
	_walk(Vector2.UP, 60)
	_check(w.player.position.y > corner.y + 76.0, "the back wall stops you")
	w.player.position = corner + Vector2(51, 125)
	_walk(Vector2.UP, 60)
	_check(w.player.position.y > corner.y + 105.0 or absf(w.player.position.x - corner.x - 51.0) > 3.0, "a pillar stops you, or you slip round it")
	w.player.position = corner + Vector2(51, 95)
	w.landmarks.fade_around(w.player.position)
	var faded: int = w.landmarks._big.back()[1].filter(func(s: Sprite2D) -> bool: return s.modulate.a < 1.0).size()
	_check(faded >= 1 and faded < w.landmarks._big.back()[1].size(), "only the parts that cover you turn see-through (%d)" % faded)
	w.player.position = corner + Vector2(56, 60)  # where an older save may have left you
	w.landmarks.fade_around(corner + Vector2(0, 200))
	w.player.position = corner + Vector2(52, 72)  # inside the back column
	_check(w.can_stand(w.player.position), "an old save inside a column still loads there")
	_walk(Vector2.DOWN, 30)
	_check(w.player.position.y > corner.y + 82.0, "and you can walk out of it")
	_check(not w.is_walkable(corner + Vector2(52, 72)), "nothing spawns inside a column")

	print("Shadows")
	_check(w.player._shadow.visible, "you have one")
	w.player.set_boating(true)
	_check(not w.player._shadow.visible, "not on the raft")
	w.player.set_boating(false)
	_clear()
	w.set_tile(here, w.T.STORAGE)
	_check(w._chunks.objects[here].get_child_count() == 1, "a chest has one")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


## Puts a big place in the clearing and returns the corner of its picture.
func _place(biome: String, type: String) -> Vector2:
	_clear()
	w.landmarks.solids.clear()
	w.landmarks._add_endless(here + Vector2i(0, 3), type, biome)
	return _at(here + Vector2i(0, 3)) + Vector2(-56, 6 + 2 - 112)


## Spots around the place (every 2 px) where you would fit but can't walk to.
func _sealed() -> Array:
	var origin: Vector2 = _at(here) - Vector2(80, 80)
	var free := {}
	for x in 80:
		for y in 80:
			if w.bodies._fits(origin + Vector2(x, y) * 2.0, w.bodies.PLAYER, w.bodies.PLAYER_FOOT, false):
				free[Vector2i(x, y)] = true
	var todo: Array[Vector2i] = [Vector2i.ZERO]
	free.erase(Vector2i.ZERO)
	while not todo.is_empty():
		var spot: Vector2i = todo.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if free.erase(spot + step):
				todo.append(spot + step)
	return free.keys().map(func(c: Vector2i) -> Vector2: return Vector2(c) * 2.0 - Vector2(24, 0) + Vector2(0, -26))


func _at(cell: Vector2i) -> Vector2:
	return w.ground.map_to_local(cell)


## Moves the way player.gd does, one pixel a step.
func _walk(way: Vector2, steps: int) -> void:
	for i in steps:
		if w.can_move_to(w.player.position + way):
			w.player.position += way
		else:
			w.player._slip_round(way, w)


## How far apart two boxes are.
func _gap(a: Rect2, b: Rect2) -> float:
	return maxf(maxf(b.position.x - a.end.x, a.position.x - b.end.x), maxf(b.position.y - a.end.y, a.position.y - b.end.y))


func _clear() -> void:
	for x in range(-9, 10):
		for y in range(-9, 10):
			w.set_tile(here + Vector2i(x, y), w.T.GRASS)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
