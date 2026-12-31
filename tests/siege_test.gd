extends SceneTree
## Slimes gnaw through wood (2.6, D-111): from which day, what holds, how long it takes, what is
## left, mending at dawn, campfires, the switch and floors above.
## Run: godot --headless --path . -s tests/siege_test.gd

const STEP := 1.0 / 60.0

var _failed := 0
var w: Node2D
var state: Node
var here: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _run() -> void:
	SaveSystem.base = "user://test_siege_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://siege_test_settings.cfg"
	Totals.path = "user://siege_test_totals.json"
	Drops.instant = true
	state = root.get_node("GameState")
	await _start()
	here = w.world_to_cell(w.player.position)
	w.creative.danger = 10
	_what()
	_breaking()
	_holding()
	_group()
	_dawn()
	_upstairs()
	_switch()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _start() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.animals.set_process(false)
	w.spawner.set_process(false)
	w.creative.clear_enemies()
	w.set_process(false)
	w.survival.set_process(false)
	w.controls.mouse_aim = false
	w.set_physics_process(false)


func _at(x: int, y: int) -> Vector2i:
	return here + Vector2i(x, y)


## A closed room of 5 x 5 round you, all of one wall, on open grass. No slimes.
func _room(wall: String = "WALL") -> void:
	for e in w.spawner.enemies():
		e.free()
	w.spawner._enemies.clear()
	w.siege.at_dawn()
	w.change_together(func() -> void:
		for x in range(-9, 10):
			for y in range(-9, 10):
				var edge := maxi(absi(x), absi(y)) == 3
				w.set_place(_at(x, y), [w.T.GRASS, WorldData.NOTHING, TileDefs.id_of(wall) if edge else WorldData.NOTHING]))
	for id: String in w.inventory.all().keys():
		w.inventory.remove(id, w.inventory.count(id))
	w.player.position = w.cell_to_world(here)


func _slime(x: int, y: int, elite: bool = false) -> Enemy:
	var e: Enemy = w.spawner.spawn_at(_at(x, y), elite)
	e.set_physics_process(false)
	return e


## Lets slimes live until `done` or the seconds are over. Returns how long it took.
func _live(slimes: Array, most: float, done: Callable) -> float:
	var time := 0.0
	while time < most and not done.call():
		time += STEP
		for e: Enemy in slimes:
			if is_instance_valid(e):
				e._physics_process(STEP)
	return time


func _hole(x: int, y: int) -> bool:
	return w._chunks.objects[_at(x, y)].has_node("Gnawed")


func _is_open(cell: Vector2i) -> bool:
	return w.building.piece_at(cell) == ""


func _what() -> void:
	print("What is weak")
	_room()
	var weak := {}
	for id: String in w.building.PIECES:
		w.set_tile(_at(0, -5), TileDefs.id_of(w.building.PIECES[id]))
		if w.siege.is_weak(_at(0, -5)):
			weak[id] = true
	var wrong: Array = weak.keys().filter(func(id: String) -> bool:
		return ["granite", "limestone", "sandstone", "slate", "basalt", "marble", "brick", "clay"].any(func(s: String) -> bool: return id.contains(s)))
	_check(weak.size() == 49 and weak.has("glass_wall") and wrong.is_empty(), "walls, half walls, windows, doors, fences and gates of six woods, thatch and timber, and glass (%d), nothing of stone %s" % [weak.size(), wrong])
	_check(not weak.has("storage") and not weak.has("bed") and not weak.has("floor"), "and no furniture or floors")


func _breaking() -> void:
	print("Through a wall")
	_room()
	var slime := _slime(0, 6)
	var hurt := [0]
	slime.touched_player.connect(func(_a: float, _f: Vector2) -> void: hurt[0] += 1)
	_live([slime], 12.0, func() -> bool: return w.siege.worn.has(_at(0, 3)))
	_check(w.siege.worn.keys() == [_at(0, 3)], "it gnaws at the wall in its way")
	_check(w.hud._toast.text.begins_with("Slimes are gnawing"), "you are told")
	var time := _live([slime], 90.0, func() -> bool: return _is_open(_at(0, 3)))
	_check(time > 20.0 and time < 45.0, "one slime needs %d seconds" % time)
	_check(w.siege.worn.is_empty() and w.get_tile(_at(0, 3)) == w.T.GRASS, "there is a gap")
	_check(w.inventory.count("wood") == w.building.hammer.worth("wall").values()[0] / 2, "half the wood is left")
	_live([slime], 10.0, func() -> bool: return hurt[0] > 0)
	_check(hurt[0] > 0, "and it comes in")
	_room()
	slime = _slime(0, 5, true)
	var fast := _live([slime], 90.0, func() -> bool: return _is_open(_at(0, 3)))
	_check(fast < time, "a golden one is quicker: %d seconds" % fast)
	for piece: String in ["DOOR", "WINDOW", "BIRCH_WALL"]:
		_room()
		w.set_tile(_at(-3, 0), TileDefs.id_of(piece))
		slime = _slime(-5, 0)
		_live([slime], 60.0, func() -> bool: return _is_open(_at(-3, 0)))
		_check(_is_open(_at(-3, 0)), "from the side, " + piece)


func _holding() -> void:
	print("What holds")
	for wall: String in ["GRANITE_WALL", "BRICK_WALL"]:
		_room(wall)
		var slime := _slime(0, 5)
		_live([slime], 40.0, func() -> bool: return not is_instance_valid(slime) or slime.is_dying())
		_check(w.siege.worn.is_empty() and not _is_open(_at(0, 3)), wall)
		_check(slime.is_dying() or slime.position.y > w.cell_to_world(_at(0, 3)).y, "and it stays outside")
	_room("GRANITE_WALL")
	w.set_tile(_at(0, 3), w.T.DOOR)
	_live([_slime(0, 5)], 60.0, func() -> bool: return _is_open(_at(0, 3)))
	_check(_is_open(_at(0, 3)), "a wooden door in stone is the weak spot")
	_room()
	w.set_tile(_at(0, 1), w.T.CAMPFIRE)
	_check(w.in_safe_zone(w.cell_to_world(_at(0, 3))), "a campfire shines on the wall")
	var near: Enemy = w.spawner._add(w.cell_to_world(_at(0, 4)), false)
	near.set_physics_process(false)
	_check(w.siege.ahead(near, Vector2.UP) == Vector2i.MAX, "nothing gnaws there")
	_live([near], 5.0, func() -> bool: return near.is_dying())
	_check(w.siege.worn.is_empty(), "really not")
	_room()
	var lost := _slime(0, 5)
	_live([lost], 12.0, func() -> bool: return not w.siege.worn.is_empty())
	var hits: int = w.siege.worn[_at(0, 3)]["hits"]
	w.player.position += Vector2(0, -3000)
	_live([lost], 5.0, func() -> bool: return false)
	_check(w.siege.worn[_at(0, 3)]["hits"] <= hits + 1, "it stops when you are far away")
	w.player.position = w.cell_to_world(here)


func _group() -> void:
	print("Many at once")
	_room()
	var all := []
	for x in [-2, -1, 0, 1, 2]:
		all.append(_slime(x, 5))
	var time := _live(all, 60.0, func() -> bool: return range(-2, 3).any(func(x: int) -> bool: return _is_open(_at(x, 3))))
	_check(time > 6.0 and time < 40.0, "five take %d seconds" % time)


func _dawn() -> void:
	print("Morning")
	_room()
	w.siege.bite(_at(0, 3), 5)
	_check(w.siege.worn[_at(0, 3)]["hits"] == 5 and w.siege.worn[_at(0, 3)]["need"] == 32 and _hole(0, 3), "worn, with a hole you see")
	w.set_tile(_at(0, 3), TileDefs.id_of("GRANITE_WALL"))
	_check(w.siege.worn.is_empty() and not _hole(0, 3), "stone in its place is whole")
	w.siege.bite(_at(1, 3), 5)
	w._on_dawn_started()
	_check(w.siege.worn.is_empty() and not _hole(1, 3), "mended at dawn")
	w.creative.danger = w.siege.from_level()
	w._on_dawn_started()
	_check(w.hud._toast.text.contains("gnaw through wood"), "the first such morning tells you")
	w.creative.danger = 10
	w._on_dawn_started()
	_check(not w.hud._toast.text.contains("gnaw through wood"), "only that one")


func _upstairs() -> void:
	print("A floor above")
	_room()
	if not w.heights.has_levels():
		print("  (a flat world)")
		return
	w.inventory.add("hammer", 1)
	w.inventory.add("wood", 500)
	var up: Vector2i = w.storeys.above(here)
	for x in range(-2, 3):
		w.set_tile(up + Vector2i(x, 0), w.T.FLOOR)
	var carries: Array = [_at(-3, 0), _at(3, 0)].filter(func(c: Vector2i) -> bool: return w.storeys.holds_up(c))
	_check(carries.all(func(c: Vector2i) -> bool: return not w.siege.is_weak(c)), "what carries it alone is left standing")


func _switch() -> void:
	print("When")
	_room()
	w.creative.danger = w.siege.from_level() - 1
	var slime := _slime(0, 5)
	_live([slime], 8.0, func() -> bool: return false)
	_check(w.siege.worn.is_empty(), "not in the first days")
	w.creative.danger = 40
	GameSettings.break_walls = false
	slime = _slime(1, 5)
	_live([slime], 8.0, func() -> bool: return false)
	_check(w.siege.worn.is_empty(), "never when switched off")
	GameSettings.break_walls = true
	_live([_slime(-1, 5)], 8.0, func() -> bool: return false)
	_check(not w.siege.worn.is_empty(), "and when switched on")
