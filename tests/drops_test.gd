extends SceneTree
## Loot on the ground: dropping, picking up, merging, a full bag, saving.
## godot --headless --path . -s tests/drops_test.gd

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
	SaveSystem.base = "user://drops_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://drops_test_settings.cfg"
	Totals.path = "user://drops_test_totals.json"
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await _frames(5)
	var inv: Inventory = w.inventory
	var here: Vector2i = w.world_to_cell(w.player.position)
	for x in range(-4, 5):
		for y in range(-4, 5):
			w.set_tile(here + Vector2i(x, y), TileDefs.id_of("GRASS"))
	w.player.position = w.ground.map_to_local(here)
	var far: Vector2 = w.player.position + Vector2(48, 0)

	var wood: int = inv.count("wood")
	w._gathering.give([{"item": "wood", "min": 3, "max": 3}], far)
	await _frames(20)
	_check(w.drops.list().size() == 1 and inv.count("wood") == wood, "loot out of reach stays on the ground")
	w._gathering.give([{"item": "wood", "min": 2, "max": 2}], far)
	_check(w.drops.list().size() == 1 and w.drops.list()[0].amount == 5, "same items merge")

	_check(w._saver.save(), "saving works with loot on the ground")
	w.free()
	var state = root.get_node("GameState")
	var error: String = state.load_game()
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await _frames(5)
	inv = w.inventory
	_check(error == "" and w.drops.list().size() == 1 and w.drops.list()[0].amount == 5, "loot is saved and loaded")
	far = w.drops.list()[0].position

	wood = inv.count("wood")
	w.player.position = far + Vector2(-12, 0)
	await _frames(30)
	_check(inv.count("wood") == wood + 5 and w.drops.list().is_empty(), "walking close picks it up")

	for i in Inventory.SIZE:
		inv.add("stone", Inventory.STACK)
	var stone: int = inv.count("stone")
	w.drops.spawn("fiber", 4, 0, w.player.position)
	await _frames(20)
	_check(w.drops.list().size() == 1 and inv.count("fiber") == 0, "a full bag leaves it lying")
	inv.remove("stone", stone)
	await _frames(20)
	_check(inv.count("fiber") == 4 and w.drops.list().is_empty(), "it is picked up once there is room")

	w.drops.spawn("wood", 1, 0, w.player.position + Vector2(48, 0)).age = 599.99
	w.drops.spawn("axe", 1, 0, w.player.position + Vector2(-48, 0)).age = 599.99
	await _frames(5)
	_check(w.drops.list().size() == 1 and w.drops.list()[0].id == "axe", "old materials despawn, gear stays")
	w.drops.list()[0].queue_free()

	var water: Vector2i = here + Vector2i(4, 0)
	w.set_tile(water, w.T.WATER)
	var drop = w.drops.spawn("wood", 1, 0, w.ground.map_to_local(water))
	_check(w.is_walkable(drop.position), "loot never lands in water")

	SaveSystem.delete()
	print("RESULT: ", "PASS" if _failed == 0 else "FAIL (%d)" % _failed)
	quit(1 if _failed > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
