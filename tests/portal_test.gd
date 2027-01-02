extends SceneTree
## Portals: building, names and colours, travelling, what stops you, the page and saves (3.5, D-168).
##   godot --headless --path . -s tests/portal_test.gd

var state: Node
var w: Node2D
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failed += 1


func _start() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.spawner.enabled = false
	w.animals.enabled = false
	w.water_life.enabled = false
	w.portals.set_process(false)
	w.set_physics_process(false)


func _run() -> void:
	state = root.get_node("GameState")
	SaveSystem.base = "user://test_portal_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_portal.cfg"
	Totals.path = "user://test_portal_totals.json"
	_data()
	await _start()
	_building()
	_travel()
	await _page()
	_below()
	await _saves()
	_taken_down()
	_try_out()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	quit(mini(failed, 1))


func _tile() -> int:
	return TileDefs.id_of("PORTAL")


func _spot(from: Vector2i, reach := 30) -> Vector2i:
	return w.portals._room_near(from, reach)


func _here() -> Vector2i:
	return w.world_to_cell(w.player.position)


func _stand(cell: Vector2i) -> void:
	w.player.position = w.cell_to_world(cell)


func _row_drawn(cell: Vector2i) -> int:
	return int(w._chunks.objects[cell].region_rect.position.y / 64.0) if w._chunks.objects.has(cell) else -1


func _data() -> void:
	print("Data")
	var made := Crafting.recipes().filter(func(r: Dictionary) -> bool: return r["output"].has("portal"))
	_check(made.size() == 1 and made[0]["inputs"].has("obsidian"), "it is made with obsidian from the Core")
	_check(made.size() == 1 and made[0]["inputs"].keys().all(func(id: String) -> bool: return ItemDefs.order().has(id)), "from things that exist")
	var sheet: Texture2D = load("res://assets/art/portal.png")
	var portals: GDScript = load("res://portals.gd")
	_check(sheet.get_size() == portals.FRAME * Vector2(6, portals.COLOURS.size() + 1), "a row for each colour and one asleep")


var _first := Vector2i.ZERO
var _second := Vector2i.ZERO


func _building() -> void:
	print("Building")
	_first = _spot(_here())
	_check(w.building.why_not("portal", _first) == "", "it stands on open ground")
	_check(w.building.why_not("portal", Levels.on(_first, 2)) != "", "not inside a hill")
	w.set_tile(_first, _tile())
	_check(state.portals.size() == 1 and state.portals[_first]["name"] != "", "it has a name: %s" % state.portals[_first]["name"])
	_check(_row_drawn(_first) == 6, "alone it sleeps")
	_second = _spot(_first + Vector2i(12, 0))
	w.set_tile(_second, _tile())
	_check(_row_drawn(_first) == 0 and _row_drawn(_second) == 1, "two are awake, each in its own colour")
	_check(state.portals[_first]["name"] != state.portals[_second]["name"], "and no two are called the same")
	var third := _spot(_second + Vector2i(3, 3))
	w.change_together(func() -> void: w.set_tile(third, _tile()))
	_check(state.portals.size() == 3 and _row_drawn(third) == 2, "built among other changes it works as well")
	w.set_tile(third, w.T.GRASS)
	_check(state.portals.size() == 2, "taken down it is forgotten")
	w.portals.rename(_first, "   ")
	_check(state.portals[_first]["name"].strip_edges() != "", "a name is never empty")
	w.portals.rename(_first, "Home of a very long name indeed")
	_check(state.portals[_first]["name"].length() <= 20, "nor too long")
	w.portals.rename(_first, "Home")
	w.portals.paint(_first, 4)
	_check(_row_drawn(_first) == 4, "another colour shows at once")


func _go(to: Vector2i, seconds := 2.0) -> void:
	w.portals.go(to)
	for i in int(seconds / 0.1):
		w.portals.advance(0.1)


func _travel() -> void:
	print("Travelling")
	_stand(_first + Vector2i.DOWN)
	_check(w.controls.aim.is_usable(_first), "right click works on it")
	w.portals.go(_second)
	w.portals.advance(0.5)
	_check(w.portals.going == _second and _here() == _first + Vector2i.DOWN, "it takes a moment")
	w.player.position.x += 9.0
	w.portals.advance(0.1)
	_check(w.portals.going == null, "step away, and you stay")
	_stand(_first + Vector2i.DOWN)
	w.portals.go(_second)
	w.stats.health -= 10.0
	w.portals.advance(0.1)
	_check(w.portals.going == null, "a hit stops it")
	_go(_second)
	_check(Vector2(_here() - _second).length() < 3.0 and w.is_open(_here()), "then you step out of the other one")
	_check(_here().y >= _second.y, "in front of it")
	_go(_first)
	_check(Vector2(_here() - _first).length() < 3.0, "and back")
	w.bosses.summon("slime_king") if w.bosses.ids().has("slime_king") else w.bosses.summon(w.bosses.ids()[0])
	_check(w.bosses.alive() and w.portals.why_not() != "", "not while a boss is after you")
	_go(_second)
	_check(Vector2(_here() - _first).length() < 3.0, "you stay with it")
	w.bosses.dismiss()
	w.portals.go(Vector2i(900, 900))
	_check(w.portals.going == null, "nobody goes where there is none")


func _page() -> void:
	print("The page")
	await process_frame
	_check(w.portals.why_not() == "", "the boss is gone")
	_check(w._gathering != null and w.portals.interact(_first) and w.portal_menu.is_open, "a right click opens its page")
	_check(w.player.locked, "you stand still meanwhile")
	_check(w.portal_menu._name.text == "Home" and w.portal_menu._list.get_child_count() == 1, "with its name and the other portal")
	w.portal_menu._name.text_changed.emit("Camp")
	_check(state.portals[_first]["name"] == "Camp", "type a name, and it has it")
	w.portal_menu._dots[3].pressed.emit()
	_check(state.portals[_first]["colour"] == 3 and w.portal_menu._picture.region.position.y == 3 * 64.0, "click a colour, and it has it")
	w.portal_menu._list.get_child(0).pressed.emit()
	_check(not w.portal_menu.is_open and w.portals.going == _second and not w.player.locked, "one click, and you are on your way")
	w.portals.stop("")
	w.portals.interact(_first)
	w.set_tile(_first, w.T.GRASS)
	w.portal_menu._process(0.1)
	_check(not w.portal_menu.is_open, "it closes when the portal is gone")
	_check(_row_drawn(_second) == 6, "and the last one falls asleep")
	w.portals.interact(_second)
	_check(w.portal_menu._why.visible and w.portal_menu._list.get_child_count() == 0, "its page says what is missing")
	w.portal_menu.set_open(false)
	w.set_tile(_first, _tile())
	w.portals.rename(_first, "Camp")


var _cave := Vector2i.ZERO


func _below() -> void:
	print("Below ground and far away")
	_cave = _spot(Levels.on(_first, -1) + Vector2i(300, 0))
	w.set_tile(_cave, _tile())
	_check(state.portals.has(_cave) and state.portals[_cave]["name"] == "Caves", "one far away in the caves")
	_check("Caves, 30" in load("res://portals.gd").where(_cave, _first) or "E" in load("res://portals.gd").where(_cave, _first), "the list says where: %s" % load("res://portals.gd").where(_cave, _first))
	_check(load("res://portals.gd").others(_first) == [_second, _cave], "the nearest comes first")
	_stand(_first + Vector2i.DOWN)
	_go(_cave)
	_check(w.level == -1 and Vector2(_here() - _cave).length() < 3.0, "down into the caves")
	_check(_row_drawn(_cave) >= 0 and _row_drawn(_cave) < 6, "it is awake there")
	var holdings: GDScript = load("res://holdings.gd")
	var yours: Array = holdings.call("all", w, _here()).filter(func(one: RefCounted) -> bool: return one.parts.has("portal"))
	_check(not yours.is_empty(), "the map lists them among what is yours")
	_check(holdings.call("words_of", ["portal", "portal", Vector2(_cave), 1]) == "Portal: Caves", "with their names")


func _saves() -> void:
	print("Saves")
	var was: Dictionary = state.portals.duplicate(true)
	_check(w._saver.save(), "saved")
	w.queue_free()
	await process_frame
	await process_frame
	_check(state.load_game() == "", "and loaded")
	state.pending_load = true
	await _start()
	_check(state.portals == was, "names and colours are still there")
	_check(w.level == -1 and _row_drawn(_cave) == was[_cave]["colour"], "and the one beside you is awake")
	_go(_first)
	_check(w.level == 0 and Vector2(_here() - _first).length() < 3.0 and _row_drawn(_first) == was[_first]["colour"], "it still takes you home")
	var portals: GDScript = load("res://portals.gd")
	_check(portals.from_rows([[500, 500, 0, "Nowhere", 2]], state.places).is_empty(), "one that no longer stands is dropped")
	_check(not SaveSystem._are_portals([[1, 2, 0, 5, 1]]) and not SaveSystem._are_portals({}) and SaveSystem._are_portals([]), "a broken list is noticed")


func _taken_down() -> void:
	print("Taken down")
	w.portals.go(_second)
	w.set_tile(_second, w.T.GRASS)
	w.portals.advance(0.1)
	_check(w.portals.going == null, "nobody goes to one that is gone")
	for cell: Vector2i in state.portals.keys():
		w.set_tile(cell, w.T.CAVE_FLOOR if Levels.is_cave(cell) else w.T.GRASS)
	_check(state.portals.is_empty(), "none is left")


func _try_out() -> void:
	print("Creative mode")
	w.creative.set_enabled(true)
	_check(w.portals.make_pair(_here()) and state.portals.size() == 2, "\"Two portals\" makes a pair")
	var ends: Array = state.portals.keys()
	_check((Levels.flat(ends[0]) - Levels.flat(ends[1])).length() > 15.0, "far enough from each other")
