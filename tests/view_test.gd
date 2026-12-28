extends SceneTree
## View size, zoom steps, interface size and spawning outside the view (2.1, A-01, A-02).
##   godot --headless --path . -s tests/view_test.gd

const WINDOWS: Array[Vector2] = [Vector2(1024, 576), Vector2(1152, 648), Vector2(1280, 720), Vector2(1366, 768), Vector2(1440, 810),
	Vector2(1920, 1009), Vector2(1920, 1080), Vector2(2560, 1080), Vector2(2560, 1440), Vector2(3840, 2160)]

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Drops.instant = true
	SaveSystem.base = "user://view_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://view_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://view_test_totals.json"

	print("Sizes")
	ViewZoom.window = Vector2(1920, 1080)
	_check([0, 1, 2].map(func(i: int) -> int: return ViewZoom.world_pixels(i)) == [4, 3, 2], "1080p: 4, 3 and 2 pixels")
	GameSettings.view = 1
	_check(ViewZoom.half_view() * 2.0 == Vector2(640, 360), "1080p shows 640 x 360 by default")
	ViewZoom.window = Vector2(1920, 1009)
	_check(ViewZoom.world_pixels(1) == 3, "a maximized window keeps the step")
	for window in WINDOWS:
		ViewZoom.window = window
		_check(ViewZoom.world_pixels(0) > ViewZoom.world_pixels(1) and ViewZoom.world_pixels(1) > ViewZoom.world_pixels(2),
			"%s: three different steps" % window)
		var fits := true
		for size in 3:
			GameSettings.interface_size = size
			var room: Vector2 = window / ViewZoom.interface_pixels()
			fits = fits and room.x >= 479.9 and room.y >= 269.9
		_check(fits, "%s: menus fit at every interface size" % window)
		var sizes: Array = [0, 1, 2].map(func(i: int) -> float: return ViewZoom.interface_pixels(i))
		_check(sizes[0] < sizes[1] - 0.2 and sizes[1] < sizes[2] - 0.2, "%s: three different interface sizes %s" % [window, sizes])
	GameSettings.interface_size = 1

	print("Outside the view")
	for window in WINDOWS:
		ViewZoom.window = window
		for step in 3:
			GameSettings.view = step
			var half := ViewZoom.half_view()
			var good := true
			for i in 300:
				var at := ViewZoom.outside(Vector2.ZERO)
				var beyond := maxf(absf(at.x) - half.x, absf(at.y) - half.y)
				good = good and beyond >= ViewZoom.SPAWN_NEAR - 0.1 and beyond <= ViewZoom.SPAWN_FAR + 0.1 \
					and at.length() < ViewZoom.hunt_range()
			_check(good, "%s %s: 2 to 6 tiles outside, and near enough to hunt" % [window, ViewZoom.NAMES[step]])
	_check(ViewZoom.lean_to(Vector2(0.1, 0.1)) == Vector2.ZERO and ViewZoom.lean_to(Vector2(1, 1)).length() < ViewZoom.LEAN + 1.0,
		"the camera leans two tiles at most")

	print("In the game")
	root.size = Vector2i(1440, 810)
	GameSettings.view = 1
	var w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	_check(ViewZoom.window == Vector2(1440, 810) and root.get_visible_rect().size == Vector2(720, 405), "the window sets the menu size")
	var shown: Array = []
	for size: int in [0, 2, 1]:
		GameSettings.interface_size = size
		ViewZoom.apply()
		await process_frame
		shown.append(root.get_visible_rect().size.y)
	root.size = Vector2i(1280, 720)  # like the game window inside the editor
	for size: int in [0, 1, 2]:
		GameSettings.interface_size = size
		ViewZoom.apply()
		await process_frame
		_check(is_equal_approx(root.get_final_transform().x.x, ViewZoom.interface_pixels()),
			"1280 x 720 really draws the menus at %s" % ViewZoom.interface_pixels())
		_check(is_equal_approx(root.get_final_transform().x.x * w.player.camera.zoom.x, ViewZoom.world_pixels()), "and the world in whole pixels")
	GameSettings.interface_size = 1
	root.size = Vector2i(1440, 810)
	await process_frame
	_check(shown[0] > shown[2] and shown[2] > shown[1], "changing the interface size resizes the menus %s" % [shown])
	for step in 3:
		GameSettings.view = step
		for i in 3:
			await process_frame
		var pixels: float = w.player.camera.zoom.x * ViewZoom.interface_pixels()
		_check(is_equal_approx(pixels, ViewZoom.world_pixels()), "%s: whole pixels (%s)" % [ViewZoom.NAMES[step], pixels])
		var half := ViewZoom.half_view()
		var drawn := true
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			drawn = drawn and w._chunks.is_drawn(w.world_to_cell(w.player.position + corner * (half + Vector2(32, 32))))
		_check(drawn, "%s: the land is drawn to the corners" % ViewZoom.NAMES[step])
		w.spawner.despawn_all()
		w.spawner._enemies.clear()
		for i in 30:
			w.spawner._try_spawn()
		var seen := 0
		var view := Rect2(ViewZoom.centre_of(w) - half, half * 2.0)
		for slime in w.spawner.enemies():
			seen += int(view.has_point(slime.position))
		_check(w.spawner.count() > 0 and seen == 0, "%s: %d slimes appeared, none in view" % [ViewZoom.NAMES[step], w.spawner.count()])
	var hunter: Enemy = w.spawner.enemies()[0]
	hunter.position = w.player.position + Vector2(ViewZoom.half_view().x + 40.0, 0)
	_check(hunter.position.distance_to(w.player.position) < ViewZoom.hunt_range(), "a slime outside the view still hunts you")

	print("Keys and settings")
	w.view_zoom.change(-1)
	_check(GameSettings.view == 1, "zooming in from Far gives Normal")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_EQUAL
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	await process_frame
	_check(GameSettings.view == 0, "plus zooms in")
	GameSettings._loaded = false
	GameSettings.view = 2
	GameSettings.load_once()
	_check(GameSettings.view == 0, "the step is remembered")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
