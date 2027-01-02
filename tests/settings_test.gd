extends SceneTree
## The settings menu: every row works, numbers can be typed, everything is remembered and an
## old settings file is understood.
## godot --headless --path . -s tests/settings_test.gd

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
	SaveSystem.base = "user://settings_test_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://settings_test.cfg"
	Totals.path = "user://settings_test_totals.json"
	var old := ConfigFile.new()   # as version 2.4 wrote it
	old.set_value("audio", "music", 7)
	old.set_value("audio", "effects", 0)
	old.set_value("display", "shake", 3)
	old.set_value("display", "view", 2)
	old.set_value("input", "aim_help", 2)
	old.set_value("input", "version", 2)
	old.save(GameSettings.path)
	GameSettings.load_once()
	_check(GameSettings.music == 70 and GameSettings.effects == 0 and GameSettings.shake == 30, "0 to 10 becomes a percentage")
	_check(GameSettings.view == 2 and GameSettings.aim_help == 2 and GameSettings.vsync, "the rest is kept, new ones get their default")
	GameSettings.save()
	GameSettings._loaded = false
	GameSettings.load_once()
	_check(GameSettings.music == 70, "and it is converted only once")
	GameSettings.view = 1

	root.get_node("GameState").setup_seed = 12345
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	for i in 3:
		await process_frame
	w.pause_menu.set_open(true)
	w.pause_menu._show_settings(true)
	var panel = w.pause_menu._settings
	var seen := {}
	for page: String in panel.PAGES:
		panel.show_page(page)
		for row in panel._rows:
			seen[row.named] = true
			_check(load("res://menu_icons.gd").has(row.named), "%s has a picture" % row.named)
			var before: Variant = GameSettings.read(row.named)
			row.step(1, true)
			if GameSettings.read(row.named) == before:
				row.step(-1)
			_check(GameSettings.read(row.named) != before, "%s: %s changes" % [page, row.named])
			row.put(before)
	# these two have a button of their own, on the small map and in the crafting window
	for named: String in GameSettings.SAVED:
		_check(seen.has(named) or named in ["minimap_zoom", "craft_pictures"], "%s is in the menu" % named)

	panel.show_page("Sound")
	var row = panel.row_of("music")
	row._slider.value = 43
	_check(GameSettings.music == 43 and row._number.text == "43%", "the slider goes in steps of one")
	row._number.grab_focus()
	row._number.text = "67"
	row._number.text_submitted.emit("67")
	_check(GameSettings.music == 67 and row.has_focus() and row._slider.value == 67.0, "a typed number counts")
	row._number.grab_focus()
	row._number.text = "900"
	row.grab_focus()
	_check(GameSettings.music == 100, "too much becomes the most")
	row._number.grab_focus()
	row._number.text = "abc"
	row.grab_focus()
	_check(GameSettings.music == 100 and row._number.text == "100%", "words are ignored")
	await _press(KEY_A)
	_check(GameSettings.music == 99, "left lowers it")
	await _press(KEY_S)
	_check(root.gui_get_focus_owner() == panel.row_of("effects"), "down goes to the next row")
	await _press(KEY_TAB)
	_check(panel._page == "Screen", "Tab goes to the next page")
	panel._reset_page()
	panel.show_page("Sound")
	panel._reset_page()
	_check(GameSettings.music == 100 and GameSettings.effects == 100, "a page goes back to default")
	row = panel.row_of("music")
	row.put(12)
	panel.save_now()
	var file := ConfigFile.new()
	file.load(GameSettings.path)
	_check(int(file.get_value("audio", "music", -1)) == 12, "it is written to the file")

	print("What they do")
	var filter = load("res://screen_filter.gd")._one
	_check(filter != null and not filter._rect.visible, "nothing lies over the picture by default")
	panel.show_page("Colour")
	panel.row_of("colour_mode").step(1)
	_check(filter._rect.visible, "colourblind mode colours the whole picture")
	panel._reset_page()
	_check(not filter._rect.visible, "and off is off")
	w.pause_menu.set_open(false)
	GameSettings.minimap = false
	GameSettings.vignette = false
	GameSettings.hint = false
	for i in 2:
		await process_frame
	_check(not w.minimap._small.visible and not w.hud._edge.visible and not w.hud._hint.visible, "parts of the screen can be hidden")
	GameSettings.run_toggle = true
	Input.action_press("move_right")
	await _press(KEY_SHIFT)
	_check(w.player.wants_sprint(), "one press keeps you running")
	Input.action_release("move_right")
	await process_frame
	_check(not w.player._running, "until you stand still")
	GameSettings.pause_away = true
	w.pause_menu.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(paused, "leaving the window pauses")
	w.pause_menu.set_open(false)
	DirAccess.remove_absolute(GameSettings.path)
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _press(code: Key) -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		await process_frame
		await process_frame
