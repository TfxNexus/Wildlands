extends SceneTree
## The menu pieces and whether every menu fits the smallest view.
## Run: godot --headless --path . -s tests/ui_style_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	GameSettings.path = "user://test_ui_style.cfg"
	Totals.path = "user://test_ui_style_totals.json"
	SaveSystem.base = "user://test_ui_style_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	var sheet: Image = load(UiStyle.PATH).get_image()
	for piece: String in UiStyle.PIECES:
		var style := UiStyle.box(piece)
		_check(Rect2(Vector2.ZERO, sheet.get_size()).encloses(style.region_rect) and
			sheet.get_region(Rect2i(style.region_rect)).get_used_rect().has_area(), "%s has a picture" % piece)

	var state: Node = root.get_node("GameState")
	state.setup_seed = 12345
	state.setup_creative = true
	var w: Node2D = load("res://main.tscn").instantiate()
	root.add_child(w)
	for i in 3:
		await process_frame
	var menus := {"bag": w.bag, "crafting": w.craft_menu, "creative": w.creative_menu, "pause": w.pause_menu}
	for named: String in menus:
		menus[named].set_open(true)
		if named == "pause":
			menus[named]._show_settings(true)
			for page: String in menus[named]._settings.PAGES:
				menus[named]._settings.show_page(page)
				for i in 2:
					await process_frame
				_fits(menus[named], "settings, " + page)
		for i in 3:
			await process_frame
		_fits(menus[named], named)
		menus[named].set_open(false)
	var cell: Vector2i = w.world_to_cell(w.player.position) + Vector2i(1, 0)
	w.set_tile(cell, TileDefs.id_of("STORAGE"))
	w.storage_menu.open_chest(cell)
	for i in 3:
		await process_frame
	_fits(w.storage_menu, "chest")
	w.storage_menu.set_open(false)
	GameSettings.interface_size = 2  # the largest: 480 x 270
	root.size = Vector2i(960, 540)
	ViewZoom.apply()
	for i in 3:
		state.waypoints.append({"cell": cell, "name": "A place with a name", "icon": "flag", "colour": 0, "hidden": false, "island": 1, "death": false})
	for tab in w.creative_menu.TABS.size():
		w.creative_menu._tab = tab
		w.creative_menu.set_open(true)
		await process_frame
		_fits(w.creative_menu, "creative, " + w.creative_menu.TABS[tab])
		w.creative_menu.set_open(false)
	w.set_tile(cell, TileDefs.id_of("SETTLEMENT_BANNER"))
	for rank in 5:
		state.settlements[cell]["rank"] = rank
		w.settlement_menu.cell = cell
		w.settlement_menu.set_open(true)
		for i in 2:
			await process_frame
		_fits(w.settlement_menu, "settlement, rank %d" % rank)
		w.settlement_menu.set_open(false)
	w.settlers.bring(20, cell)
	w.settlement_menu.set_open(true)
	w.settlement_menu.show_page(1)
	for i in 3:
		await process_frame
	_fits(w.settlement_menu, "people of a settlement")
	w.settlement_menu.show_page(5)
	for one: Dictionary in w.settlement_menu._works._cards.keys().map(func(kind: String) -> Dictionary: return {"kind": kind}):
		w.settlement_menu._works.chosen = one["kind"]
		w.settlement_menu._works.refresh()
		await process_frame
		await process_frame
		_fits(w.settlement_menu, "great works, " + one["kind"])
	w.settlement_menu.show_page(2)
	for i in 3:
		await process_frame
	_fits(w.settlement_menu, "stores of a settlement")
	w.settlement_menu.show_page(4)
	for i in 3:
		await process_frame
	_fits(w.settlement_menu, "trade of a settlement")
	w.settlement_menu.set_open(false)
	w.boats.board(w.boats.make("cargo_ship", w.player.position, Vector2i(1, 0)))
	w.boat_menu.open(w.boats.mine())
	for i in 3:
		await process_frame
	_fits(w.boat_menu, "page of a boat")
	w.boat_menu.set_open(false)
	w.boats.leave()
	w.companion_menu.open(w.companions.add("camel", w.player.position))
	for i in 3:
		await process_frame
	_fits(w.companion_menu, "page of a camel")
	w.companion_menu.set_open(false)
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _fits(menu: Node, named: String) -> void:
	var panels := menu.find_children("*", "PanelContainer", true, false).filter(
		func(p: PanelContainer) -> bool: return p.is_visible_in_tree() and p.get_parent() is CenterContainer)
	var need: Vector2 = (panels[0] as Control).get_combined_minimum_size() if panels.size() == 1 else Vector2.INF
	_check(need.x <= 480 and need.y <= 270, "%s fits 480 x 270 (needs %s)" % [named, need])


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
