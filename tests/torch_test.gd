extends SceneTree
## Held and placed torches (1.9).
##   godot --headless --path . -s tests/torch_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://torch_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://torch_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://torch_test_totals.json"
	var w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame

	var night := Color(0.27, 0.31, 0.55)
	w.lights.update(0.0, night)
	var bare: float = w.lights.player_light.texture_scale
	w.inventory.add("torch", 2)
	for i in Inventory.HOTBAR:
		if w.inventory.slots[i] != null and w.inventory.slots[i][0] == "torch":
			w.inventory.select(i)
	w.lights.update(0.0, night)
	_check(w.lights.player_light.texture_scale > bare and w.lights.player_light.energy > 0.8, "a held torch lights you")

	var here: Vector2i = w.world_to_cell(w.player.position)
	var spot := here + Vector2i(8, 0)
	var at: Vector2 = w.ground.map_to_local(spot)
	_check(not w.lights.torch_lit(at), "dark before placing")
	w.set_tile(spot, TileDefs.id_of("TORCH"))
	_check(w.lights.torch_lit(at + Vector2(20, 0)), "a placed torch lights around it")
	_check(not w.lights.torch_lit(at + Vector2(90, 0)), "but not far away")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
