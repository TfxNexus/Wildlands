extends SceneTree
## The reference scene (2.2) and icons by name.
##   godot --headless --path . -s tests/look_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://look_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	GameSettings.path = "user://look_test_settings.cfg"
	Totals.path = "user://look_test_totals.json"
	root.size = Vector2i(1440, 810)

	print("Icons")
	var names: Array = ItemDefs.load_json(Icons.NAMES_PATH)
	var unique := {}
	for icon: String in names:
		unique[icon] = true
	_check(unique.size() == names.size(), "no icon name is used twice")
	_check(ItemDefs.order().all(Icons.has), "every item has an icon with its own id")
	_check(Icons.region("wood") == Rect2(0, 0, 16, 16) and Icons.region("raft") == Rect2(48, 16, 16, 16), "names lead to the right place")
	var sheet: Image = (load(Icons.PATH) as Texture2D).get_image()
	_check(names.all(func(icon: String) -> bool: return not sheet.get_region(Rect2i(Icons.region(icon))).is_invisible()),
		"and there is a picture there")

	print("Reference scene")
	var look = load("res://tests/scenes/look.tscn").instantiate()
	root.add_child(look)
	await process_frame
	await process_frame
	var w = look.world
	_check(SaveSystem.path.begins_with("user://look_save"), "it has its own save")
	for i in 3:
		var strip: Array = look.STRIPS[i]
		_check(w.get_tile(look._cell(i, Vector2i(2, -3))) == TileDefs.id_of(strip[1])
			and w.get_tile(look._cell(i, Vector2i(8, -1))) == TileDefs.id_of("DOOR")
			and w._chunks.objects.has(look._cell(i, Vector2i(9, 2))), "%s has its tree, house and chest" % strip[0])
	_check(w.animals.animals().size() == 3 and w.spawner.enemies().size() == 3, "three animals and three slimes")
	look.set_light(0.95)
	look.set_torches(true)
	_check(w.clock.is_night() and w.spawner.enemies().size() == 3, "night, with the slimes still there")
	_check(w.get_tile(look._cell(1, Vector2i(4, 3))) == TileDefs.id_of("TORCH"), "torches")
	look.set_light(0.5)
	look.set_torches(false)
	_check(not w.clock.is_night() and w.spawner.enemies().size() == 3, "and back to day")
	var dropped = look.add_picture(ProjectSettings.globalize_path("res://assets/art/camp.png"))
	_check(dropped != null and dropped.scale == Vector2.ONE and dropped.texture.get_size() == Vector2(48, 48), "a dropped picture stands at its real size")
	look.clear_pictures()
	_check(look.newcomers.is_empty(), "and can be cleared")
	look.free()
	_check(SaveSystem.base == "user://look_test_save" and Totals.path == "user://look_test_totals.json", "your own save is back afterwards")

	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
