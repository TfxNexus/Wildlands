extends SceneTree
## What you point at is what you hit (2.1, D-056: A-03 to A-06 and A-32).
##   godot --headless --path . -s tests/aim_test.gd

var _failed := 0
var w
var aim  # untyped: the class needs GameState, which a test script loads before
var here: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Drops.instant = true
	SaveSystem.base = "user://aim_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://aim_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://aim_test_totals.json"
	root.size = Vector2i(1440, 810)
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	w.spawner.set_process(false)
	w.animals.set_process(false)
	for a: Node in w.animals.animals():
		a.free()
	aim = w.controls.aim
	here = w.world_to_cell(w.player.position)
	w.player.position = w.ground.map_to_local(here)
	for id: String in ["pickaxe", "axe", "sword", "wall", "berries", "shovel"]:
		w.inventory.add(id, 1)

	print("Pictures")
	_clear()
	var tree := here + Vector2i(1, 1)
	w.set_tile(tree, w.T.FOREST)
	_hold("axe")
	var picture: Sprite2D = w._chunks.objects[tree]
	aim.pointer = Vector2(picture.position.x, picture.position.y - 34.0)
	_check(w.world_to_cell(aim.pointer) != tree, "pointing at the leaves, two tiles above the trunk")
	_check(aim.hit().cell == tree and aim.hit().state == "ok", "aims at the tree")
	_hold("wall")
	_check(aim.use().cell == w.world_to_cell(aim.pointer), "but a wall goes on the tile itself")

	print("Reach and side")
	_clear()
	_hold("axe")
	var far := here + Vector2i(3, 0)
	w.set_tile(far, w.T.FOREST)
	for level in 3:
		GameSettings.aim_help = level
		aim.pointer = w.ground.map_to_local(far)
		_check(aim.hit().state == "", "a tree 3 tiles away can't be hit (help %s)" % aim.HELP_NAMES[level])
	_clear()
	w.set_tile(here + Vector2i.LEFT, w.T.FOREST)
	for level in 3:
		GameSettings.aim_help = level
		aim.pointer = w.player.position + Vector2(20, 0)
		_check(aim.hit().state == "", "a tree behind you is left alone (help %s)" % aim.HELP_NAMES[level])

	print("Help")
	_clear()
	w.set_tile(here + Vector2i(2, 1), w.T.CACTUS)
	aim.pointer = w.ground.map_to_local(here + Vector2i(2, 0)) + Vector2(0, -7)
	GameSettings.aim_help = 0
	_check(aim.hit().state == "", "off: only what you point at")
	GameSettings.aim_help = 1
	_check(aim.hit().cell == here + Vector2i(2, 1), "light: something within a tile of the pointer")
	aim.pointer = w.ground.map_to_local(here + Vector2i(1, -1)) + Vector2(0, -7)
	_check(aim.hit().state == "", "light: not two tiles from it")
	aim.pointer = null
	w.player.facing = Vector2i.RIGHT
	GameSettings.aim_help = 2
	_check(aim.hit().cell == here + Vector2i(2, 1), "strong: anything in reach on the side you face")
	GameSettings.aim_help = 1

	print("Ladders and chests")
	for tile: String in ["CAVE_EXIT", "DUG_HOLE", "CAVE_CHEST", "STORAGE", "BED"]:
		_clear()
		w.set_tile(here + Vector2i.RIGHT, TileDefs.id_of(tile))
		w.set_tile(here + Vector2i(1, 1), w.T.ROCK)
		w.set_tile(here + Vector2i(1, -1), w.T.ROCK)
		_hold("pickaxe")
		aim.pointer = w.ground.map_to_local(here + Vector2i.RIGHT)
		var use = aim.use()
		_check(use.cell == here + Vector2i.RIGHT and use.state == "ok", "%s wins from the rocks beside it" % tile)
		_check(aim.hit().cell == here + Vector2i.RIGHT, "and a swing at it doesn't go to the rocks")

	print("The outline")
	_clear()
	w.set_tile(here + Vector2i.RIGHT, w.T.ROCK)
	aim.pointer = w.ground.map_to_local(here + Vector2i.RIGHT)
	_hold("axe")
	_check(aim.hit().state == "bad" and aim.hit().tool == "pickaxe", "a rock without a pickaxe is red, with the tool")
	_hold("pickaxe")
	_check(aim.hit().state == "ok", "and white with one")
	w.set_tile(here + Vector2i.RIGHT, w.T.IRON_ORE)
	_check(aim.hit().tool == "copper_pickaxe", "iron ore asks for a copper pick")
	w.controls.mouse_aim = false
	w.player.facing = Vector2i.RIGHT
	var mark: Dictionary = w.marker.shown()
	_check(not mark.is_empty() and not mark["good"] and mark["picture"] != null, "the marker shows it")
	_check(w.marker._outline(mark["picture"]) != null, "with an outline of its picture")
	_clear()
	_hold("sword")
	_check(w.marker.shown().is_empty(), "nothing is outlined on bare ground")
	_hold("shovel")
	_check(not w.marker.shown().is_empty(), "unless you hold a shovel")

	print("Swings")
	_clear()
	_hold("sword")
	for way: Vector2i in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]:
		_check(aim.eight(Vector2(way) * 20.0 + Vector2(1, 0)) == way, "direction %s" % way)
		var target: Vector2 = w.player.position + Vector2(way).normalized() * 20.0
		var slime = w.spawner._add(target, false)
		slime.hp = 99
		await _mouse(target + Vector2(0, -6))
		w.controls.primary()
		_check(slime.hp < 99, "a click at %s hits the slime there" % way)
		slime.free()
	var other = w.spawner._add(w.player.position + Vector2(-20, 0), false)
	other.hp = 99
	await _mouse(w.player.position + Vector2(30, 0))
	w.controls.primary()
	_check(other.hp == 99, "a slime on the other side is not hit")
	other.free()

	print("Clicking for real")
	_hold("axe")
	w.set_tile(tree, w.T.FOREST)
	picture = w._chunks.objects[tree]
	await _mouse(Vector2(picture.position.x, picture.position.y - 34.0))
	w.effects.clear(tree)
	w.controls.primary()
	_check(w.effects.damage.has(tree), "clicking the leaves chops the tree")
	_clear()
	w.set_tile(here + Vector2i(2, 0), w.T.CAVE_CHEST)
	w.set_tile(here + Vector2i(2, 1), w.T.ROCK)
	_hold("pickaxe")
	await _mouse(w.ground.map_to_local(here + Vector2i(2, 0)))
	w.controls.secondary()
	_check(w.get_tile(here + Vector2i(2, 0)) == w.T.CAVE_CHEST_OPEN and not w.effects.damage.has(here + Vector2i(2, 1)),
		"right click opens the chest beside the rock")

	print("Settings")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_Z
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	await process_frame
	_check(GameSettings.aim_help == 2 and w.hud._smart.text.contains("Strong"), "Z steps the help")
	GameSettings._loaded = false
	GameSettings.aim_help = 0
	GameSettings.load_once()
	_check(GameSettings.aim_help == 2, "and it is remembered")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


## Bare grass all around, and nothing half broken.
func _clear() -> void:
	for x in range(-7, 8):
		for y in range(-7, 8):
			w.set_tile(here + Vector2i(x, y), w.T.GRASS)
			w.effects.clear(here + Vector2i(x, y))


func _hold(id: String) -> void:
	for i in w.inventory.slots.size():
		if w.inventory.slots[i] != null and w.inventory.slots[i][0] == id:
			w.inventory.select(i)
	_check(w.inventory.held() == id, "holding %s" % id)


## Moves the real mouse to a point in the world.
func _mouse(at: Vector2) -> void:
	GameSettings.lean = false
	w.player.camera.reset_smoothing()
	await process_frame
	await process_frame
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * (w.get_canvas_transform() * at)
	event.global_position = event.position
	Input.parse_input_event(event)
	await process_frame
	w.controls.mouse_aim = true
	if w.get_global_mouse_position().distance_to(at) > 1.5:
		_check(false, "the mouse is where it should be (%s, not %s)" % [w.get_global_mouse_position(), at])


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
