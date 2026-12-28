extends SceneTree
## The odd mechanics fixed in 2.1: A-10 to A-13, A-16 and A-18. (A-36 is in drops_test.gd.)
##   godot --headless --path . -s tests/odd_test.gd

var _failed := 0
var w
var here: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Drops.instant = true
	SaveSystem.base = "user://odd_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://odd_test_settings.cfg"
	Totals.path = "user://odd_test_totals.json"
	root.size = Vector2i(1440, 810)
	var state = root.get_node("GameState")
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	w.animals.set_process(false)
	for a: Node in w.animals.animals():
		a.free()
	here = w.world_to_cell(w.player.position)
	w.player.position = _at(here)
	for id: String in ["axe", "shovel", "pickaxe"]:
		w.inventory.add(id, 1)

	print("A tree stays put when hit (A-10)")
	_clear()
	_hold("axe")
	var tree := Vector2i.ZERO
	for x in range(-6, 7):  # one that is nudged well off the middle of its tile
		w.set_tile(here + Vector2i(x, 3), w.T.FOREST)
		if absf(w._chunks.objects[here + Vector2i(x, 3)].position.x - _at(here + Vector2i(x, 3)).x) >= 3.0:
			tree = here + Vector2i(x, 3)
	_check(tree != Vector2i.ZERO, "found a nudged tree")
	var picture: Sprite2D = w._chunks.objects[tree]
	var stood: float = picture.position.x
	w.effects.strike(tree, 5)
	await create_timer(0.05).timeout
	w.effects.strike(tree, 5)  # again while it still shakes
	await create_timer(0.4).timeout
	_check(is_equal_approx(picture.position.x, stood), "it shakes and ends where it stood")

	print("Stumps (A-12)")
	for pair: Array in [["FOREST", "STUMP", "FOREST_FLOOR"], ["SNOW_FOREST", "SNOW_STUMP", "SNOW"], ["PALM", "PALM_STUMP", "SAND"],
			["SWAMP_TREE", "SWAMP_STUMP", "SWAMP"], ["CACTUS", "CACTUS_STUMP", "DESERT"]]:
		_clear()
		var cell := here + Vector2i(0, 3)
		_grow(cell, pair[0])
		var foot: Vector2 = w._chunks.objects[cell].position
		_hold("axe")
		_strike(cell, 5)
		_check(w.get_tile(cell) == TileDefs.id_of(pair[1]) and w._chunks.objects[cell].position == foot,
			"%s leaves a stump where it stood" % pair[0])
		var wait: float = w.regrow_timers.get(cell, 0.0)
		_check(wait >= 480.0 and wait <= 720.0, "it returns after 8 to 12 minutes")
		w._gathering.update_regrow(721.0)
		_check(w.get_tile(cell) == TileDefs.id_of(pair[0]), "if the stump is still there")
		_strike(cell, 5)
		_strike(cell, 5)
		_check(w.get_tile(cell) == TileDefs.id_of(pair[1]), "an axe can't take the stump out")
		_hold("shovel")
		var gives := "fiber" if pair[0] == "CACTUS" else "wood"
		var wood: int = Crafting.have(gives, w.inventory)
		_strike(cell, 3)
		_check(w.get_tile(cell) == TileDefs.id_of(pair[2]) and Crafting.have(gives, w.inventory) == wood + 1, "a shovel can, for one %s" % gives)
		w._gathering.update_regrow(2000.0)
		_check(w.get_tile(cell) == TileDefs.id_of(pair[2]), "and then the tree stays gone")
	var yard := here + Vector2i(0, 3)
	_grow(yard, "FOREST")
	_hold("axe")
	_strike(yard, 5)
	_check(w.building.can_place("wall", yard), "you can build over a stump")
	w._base[yard] = w.T.GRASS

	print("Holes (A-13)")
	_clear()
	_hold("shovel")
	var hole := here + Vector2i(1, 0)
	_grow(hole, "FOREST")  # a tree used to stand here
	w.set_tile(hole, w.T.FOREST_FLOOR)
	w.controls.mouse_aim = false
	w.player.facing = Vector2i.RIGHT
	_strike(hole, 4)
	_check(w.get_tile(hole) == w.T.DUG_HOLE, "four strikes make a hole")
	_strike(hole, 6)
	_check(w.get_tile(hole) == w.T.DUG_HOLE, "holding the button on does not fill it again")
	w.controls.secondary()
	_check(w.caves.under or w.world_to_cell(w.player.position).y > here.y + 1000, "right click still climbs down")
	var ladder := hole + Vector2i(0, CaveGenerator.DEPTH)
	_check(w.get_tile(ladder) == w.T.CAVE_EXIT, "to a ladder")
	w.caves.interact(ladder)
	w.player.position = _at(here)
	await process_frame
	await process_frame
	w._base[hole] = w.T.FOREST  # coming back loaded the real map again
	_check(w.controls.aim.hit().state == "ok", "with a shovel, a hole can be hit")
	_strike(hole, 6)
	_check(w.get_tile(hole) == w.T.DUG_HOLE, "but a shovel alone no longer fills it")
	w.inventory.add("dirt_block", 4)
	for i in 3:
		w.blocks.lay("dirt_block", hole)
	_check(w.get_tile(hole) == w.T.DIG_1, "three blocks bring it back up")
	w.blocks.lay("dirt_block", hole)
	_check(w.get_tile(hole) == w.T.DIRT, "a fourth closes it, with bare ground and no tree")
	_check(w.get_tile(ladder) == w.T.CAVE_FLOOR, "and the ladder below is gone")
	w._base[hole] = w.T.GRASS

	print("Doors (A-11)")
	_clear()
	w.set_tile(here, w.T.DOOR)
	var door: Sprite2D = w._chunks.objects[here]
	for i in 5:
		await process_frame
	_check(door.scale == Vector2.ONE and int(door.region_rect.position.x) / 24 % 2 == 1, "a door shows its open picture and nothing else")

	print("Fire (A-18)")
	_clear()
	w.player._invulnerable = 0.0
	w.set_tile(here + Vector2i(2, 0), w.T.CAMPFIRE)
	w.stats.health = 100.0
	w._on_enemy_touched(10.0, w.player.position + Vector2.RIGHT)
	_check(w.stats.health < 100.0, "what reaches you by a fire hurts")
	w._on_poisoned(5.0)
	_check(w.stats.poison > 0.0, "poison too")
	w.stats.cure()
	var slime = w.spawner._add(_at(here) + Vector2(-60, 0), false)
	slime.set_physics_process(false)
	for i in 200:
		slime._move(Vector2(0.5, 0))
	_check(not w.in_safe_zone(slime.position), "but a slime won't come near one")
	slime.free()

	print("Sleep (A-16)")
	_clear()
	var bed := here + Vector2i(1, 0)
	w.set_tile(bed, w.T.BED)
	w.clock.set_clock(3, 0.5)
	w.building.interact(bed)
	_check(w.clock.day == 3 and not w.sleeping.asleep and state.bed == bed, "by day a bed only sets where you wake")
	w.clock.set_clock(3, 0.80)
	slime = w.spawner._add(_at(here) + Vector2(60, 0), false)
	w.building.interact(bed)
	_check(not w.sleeping.asleep, "no sleep with a slime near")
	for x in range(-2, 4):
		for y in range(-2, 3):
			if x in [-2, 3] or y in [-2, 2]:
				w.set_tile(here + Vector2i(x, y), w.T.WALL)
	slime.position = _at(here + Vector2i(5, 0))
	_check(w.sleeping.why_not() == "", "unless walls keep it out")
	slime.position = _at(here + Vector2i(-1, 0))
	_check(w.sleeping.why_not() != "", "and it is not in the room with you")
	slime.free()
	w.stats.revive(50.0, 100.0, 100.0)
	w.stats.hunger = 100.0
	w.stats.thirst = 100.0
	w.regrow_timers[here + Vector2i(40, 0)] = 500.0
	w.building.interact(bed)
	_check(w.sleeping.asleep and w.player.locked, "you fall asleep")
	await create_timer(2.4).timeout
	_check(w.clock.day == 4 and not w.clock.is_night() and w.clock.time < 0.27, "and wake at dawn, day %d %s" % [w.clock.day, w.clock.clock_text()])
	_check(not w.player.locked and not w.sleeping.asleep, "able to move")
	_check(w.stats.hunger > 60.0 and w.stats.hunger < 72.0 and w.stats.thirst < 75.0 and w.stats.health > 95.0,
		"hungry, thirsty and rested (%d, %d, %d)" % [w.stats.hunger, w.stats.thirst, w.stats.health])
	_check(w.regrow_timers[here + Vector2i(40, 0)] < 400.0, "plants grew in the meantime")
	w.clock.set_clock(4, 0.1)
	w.stats.hunger = 5.0
	w.stats.thirst = 5.0
	w.stats.health = 3.0
	w.stats.poison = 60.0
	w.sleeping.pass_night()
	_check(w.clock.day == 5 and not w.stats.is_dead and w.stats.health >= 1.0, "a bad night never kills you, also after midnight")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _at(cell: Vector2i) -> Vector2:
	return w.ground.map_to_local(cell)


## A tree that belongs to the world, as if it had been generated there.
func _grow(cell: Vector2i, tile: String) -> void:
	w._base[cell] = TileDefs.id_of(tile)
	w.set_tile(cell, TileDefs.id_of(tile))


func _strike(cell: Vector2i, times: int) -> void:
	for i in times:
		w.stats.stamina = 100.0
		w.stats.exhausted = false
		w._gathering.strike(cell)


func _hold(id: String) -> void:
	for i in w.inventory.slots.size():
		if w.inventory.slots[i] != null and w.inventory.slots[i][0] == id:
			w.inventory.select(i)
	_check(w.inventory.held() == id, "holding %s" % id)


func _clear() -> void:
	for x in range(-8, 9):
		for y in range(-8, 9):
			w.set_tile(here + Vector2i(x, y), w.T.GRASS)
			w.effects.clear(here + Vector2i(x, y))


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
