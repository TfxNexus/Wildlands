extends SceneTree
## Map zoom, coordinates and waypoints (roadmap 1.6).
## godot --headless --path . -s tests/map_test.gd

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _key(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.unicode = int(key) if key >= KEY_SPACE and key <= KEY_Z else 0
		event.pressed = down
		root.push_input(event)


func _click(at: Vector2, button: MouseButton) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = at
		event.global_position = at
		event.pressed = down
		root.push_input(event, true)


func _initialize() -> void:
	SaveSystem.base = "user://map_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://map_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://map_test_totals.json"
	await process_frame
	root.size = Vector2i(1440, 810)  # without a display the window is tiny
	var state = root.get_node("GameState")
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await _frames(10)
	var map = w.minimap
	var points = load("res://waypoints.gd")
	var chunk_of := func(cell: Vector2i) -> Vector2i: return Vector2i((Vector2(cell) / 16.0).floor())
	var spawn: Vector2i = map.spawn_cell()

	_check(GameSettings.coordinates and map._coords.visible and map._coords.text == "0, 0", "coordinates are on and 0, 0 at spawn")
	_check(points.coords(spawn + Vector2i(3, -4), spawn) == Vector2i(3, 4), "east is +X and north is +Y")
	_check(points.coords(spawn + Vector2i(0, CaveGenerator.DEPTH), spawn) == Vector2i.ZERO, "the cave shares coordinates")
	_check(points.bearing(spawn, spawn + Vector2i(10, -10)) == "14 NE", "distance and direction")

	_key(KEY_X)
	await _frames(2)
	_check(GameSettings.minimap_zoom == 2 and map._view.region.size.x == 28.0, "the zoom key zooms the corner map")
	_key(KEY_X)
	await _frames(2)
	_check(map._view.region.size.x == 112.0, "and wraps to the widest step")

	_click(map._small.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_UP)
	await _frames(2)
	_check(GameSettings.minimap_zoom == 1, "the wheel over the corner map zooms it")
	var plus: Button = map.get_children().filter(func(n: Node) -> bool: return n is Button and n.text == "+")[0]
	_click(plus.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await _frames(2)
	_check(GameSettings.minimap_zoom == 2, "so does the + button")

	_key(KEY_M)
	await _frames(2)
	_check(map.full_open and not w.player.locked, "M opens the full map")
	var screen_area: Rect2 = map.screen.get_global_rect()
	_check(screen_area == map.screen.get_viewport_rect(), "the map covers the whole screen")
	_check(not w.hud.visible and not map._small.visible and not map._coords.visible, "no HUD text behind the map")
	map.screen._edit(null, spawn)
	_check(w.player.locked, "typing a name holds the player still")
	_key(KEY_M)
	await _frames(1)
	_check(map.full_open, "M in the name box does not close the map")
	_key(KEY_ESCAPE)
	await _frames(1)
	_check(map.full_open and not map.screen.is_editing() and not w.player.locked, "Esc leaves the box, not the map")
	map.screen._edit(null, spawn)
	map.screen._name.text = "  Base  "
	map.screen._pick_icon("home")
	map.screen._save()
	await _frames(2)
	_check(state.waypoints.size() == 1 and state.waypoints[0]["name"] == "Base" and state.waypoints[0]["icon"] == "home", "a waypoint is made")
	map.screen._edit(state.waypoints[0], spawn)
	map.screen._name.text = "Home"
	map.screen._save()
	await _frames(1)
	_check(state.waypoints.size() == 1 and state.waypoints[0]["name"] == "Home", "and renamed")
	map.screen._on_delete()
	_check(state.waypoints.size() == 1, "delete asks first")
	_key(KEY_ESCAPE)
	await _frames(1)
	_check(not map.full_open, "Esc closes the map")
	await _frames(1)
	_check(w.hud.visible and map._small.visible and map._coords.visible, "and the HUD comes back")

	map.screen.view.centre = Vector2(spawn)
	var view = map.screen.view
	_check(view.cell_at(view.point_of(spawn + Vector2i(5, 7))) == spawn + Vector2i(5, 7), "clicks land on the right tile")

	w.player.position = w.ground.map_to_local(spawn + Vector2i(300, 0))
	await _frames(5)
	_check(map._coords.text.begins_with("300, "), "coordinates follow the player")
	_key(KEY_M)
	await _frames(3)
	view.set_zoom(0)
	view.centre = Vector2(spawn)
	await _frames(30)
	_check(map.has_chunk(chunk_of.call(spawn)), "home can still be panned to from far away")
	map.set_full(false)

	points.mark_death(spawn + Vector2i(2, 2))
	points.mark_death(spawn + Vector2i(4, 4))
	_check(state.waypoints.size() == 2 and state.waypoints[1]["cell"] == spawn + Vector2i(4, 4), "one death marker, the latest")
	state.waypoints[0]["hidden"] = true
	_check(points.shown_with(spawn).size() == 1, "hidden ones are not drawn")
	_check(points.shown_with(spawn + Vector2i(0, CaveGenerator.DEPTH)).is_empty(), "nor ones from the other layer")

	_check(w._saver.save(), "saving works")
	w.free()
	var error: String = state.load_game()
	_check(error == "" and state.waypoints.size() == 2 and state.waypoints[0]["name"] == "Home"
		and state.waypoints[0]["hidden"] and state.waypoints[0]["cell"] == spawn, "waypoints are saved and loaded")
	var data: Dictionary = SaveSystem.read()["data"]
	data.erase("waypoints")
	SaveSystem.write(data)
	_check(state.load_game() == "" and state.waypoints.is_empty(), "a save without waypoints still loads")
	data["waypoints"] = [[1, 2]]
	SaveSystem.write(data)
	_check(state.load_game() != "", "a damaged waypoint is reported")

	GameSettings.coordinates = false
	GameSettings.save()
	GameSettings.coordinates = true
	GameSettings._loaded = false
	GameSettings.load_once()
	_check(not GameSettings.coordinates, "the coordinates setting is remembered")
	GameSettings.keys = {"interact": KEY_X}
	_check(Keybinds.key_of("map_zoom") == KEY_NONE, "an X you already use stays yours")

	SaveSystem.delete()
	print("RESULT: " + ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(mini(_failed, 1))
