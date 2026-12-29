extends SceneTree
## Rooms (2.6, D-108): what makes a bedroom, kitchen, workshop and hall, what each one gives,
## what you are told, and big halls that count as indoors (A-14).
## Run: godot --headless --path . -s tests/rooms_test.gd

var _failed := 0
var w: Node2D
var state: Node
var rooms: RefCounted
var stats: RefCounted
var here: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _run() -> void:
	SaveSystem.base = "user://test_rooms_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://rooms_test_settings.cfg"
	Totals.path = "user://rooms_test_totals.json"
	Drops.instant = true
	state = root.get_node("GameState")
	_start()
	for i in 3:
		await process_frame
	here = w.world_to_cell(w.player.position)
	_kinds()
	_told()
	_bedroom()
	_kitchen()
	_workshop()
	_hall()
	_creative()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _start() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	w.animals.set_process(false)
	w.spawner.set_process(false)
	w.creative.clear_enemies()
	w.set_process(false)
	rooms = w.rooms
	stats = w.stats
	w.survival.set_process(false)
	w.controls.mouse_aim = false


func _at(x: int, y: int) -> Vector2i:
	return here + Vector2i(x, y)


## An empty room of this size inside, with its corner at (-3, -3), and you in it at (0, 0).
func _room(wide: int, high: int) -> void:
	state.hung.clear()
	w.change_together(func() -> void:
		for x in range(-6, 22):
			for y in range(-6, 22):
				if w.data.at(_at(x, y)) != [w.T.GRASS, WorldData.NOTHING, WorldData.NOTHING]:
					w.set_place(_at(x, y), [w.T.GRASS, WorldData.NOTHING, WorldData.NOTHING])
		for x in wide + 2:
			for y in high + 2:
				if x in [0, wide + 1] or y in [0, high + 1]:
					w.set_tile(_at(x - 4, y - 4), w.T.WALL if Vector2i(x, y) != Vector2i(4, high + 1) else w.T.DOOR))
	w.player.position = w.cell_to_world(here)
	w.level = 0


func _add(tile: String, x: int, y: int) -> void:
	w.set_tile(_at(x, y), TileDefs.id_of(tile))


func _now() -> Array:
	return rooms.look(here).kinds


func _said() -> String:
	return w.hud._toast.text


func _kinds() -> void:
	print("What a room is")
	_room(6, 5)
	_check(rooms.look(here).tiles == 30 and _now() == [], "an empty room is nothing yet")
	_check(rooms.look(_at(0, 10)).tiles == 0 and rooms.lines() == ["a plain room"], "and outdoors is no room")
	_add("BED", -3, -3)
	_check(_now() == [] and rooms.look(here).missing == {"bedroom": "a light"}, "a bed needs a light")
	_add("TORCH", -2, -3)
	_check(_now() == ["bedroom"], "then it is a bedroom")
	_add("CAMPFIRE", 1, -3)
	_check(rooms.look(here).missing == {"kitchen": "a table or counter"}, "a fire asks for a table")
	_add("PINE_COUNTER", 2, -3)
	_check(_now() == ["bedroom", "kitchen"] and rooms.title(_now()) == "Bedroom and kitchen", "with a fire and a counter a kitchen too")
	_add("PALM_BARREL", 0, -3)
	_add("FURNACE", -3, 0)
	_check(rooms.look(here).missing == {"workshop": "an anvil"}, "a furnace asks for an anvil")
	_add("ANVIL", -3, 1)
	_check(rooms.lines() == ["Bedroom, kitchen,", "workshop"], "the stats screen has room for all")
	_check(_now() == ["bedroom", "kitchen", "workshop"] and rooms.title(_now()) == "Bedroom, kitchen and workshop", "a hut can be everything at once")
	w.set_tile(_at(-3, 3), w.T.GRASS)
	w.set_tile(_at(-4, 0), w.T.GRASS)
	_check(_now() == [], "with a hole in the wall it is nothing")
	w.set_tile(_at(-4, 0), w.T.WALL)
	_check(_now().size() == 3, "until you close it")


func _told() -> void:
	print("What you are told")
	_room(5, 5)
	rooms.update()
	w.hud.toast("-")
	_add("BED", -3, -3)
	rooms.update()
	_check(_said() == "Add a light to make this a bedroom", "what is missing")
	w.hud.toast("-")
	rooms.update()
	_check(_said() == "-", "once")
	_add("TORCH", 0, -3)
	rooms.update()
	_check(_said() == "Bedroom. You wake up rested", "what it is and gives")
	w.hud.toast("-")
	w.player.position = w.cell_to_world(_at(0, 8))
	rooms.update()
	w.player.position = w.cell_to_world(here)
	rooms.update()
	_check(_said() == "-", "and not again when you come back")
	_check(rooms.lines() == ["Bedroom"], "the stats screen lists it")


func _bedroom() -> void:
	print("Bedroom")
	state.bed = _at(-3, -3)
	for bedroom: bool in [false, true]:
		w.set_tile(_at(0, -3), w.T.TORCH if bedroom else w.T.GRASS)
		stats.hunger = 100.0
		stats.thirst = 100.0
		w.clock.set_clock(1, 0.9)
		w.sleeping.pass_night()
		if not bedroom:
			state.set_meta("plain", 100.0 - stats.hunger)
			_check(stats.rested == 0.0, "a night elsewhere is just a night")
	_check(absf((100.0 - stats.hunger) * 2.0 - float(state.get_meta("plain"))) < 0.2, "a night costs half as much")
	_check(stats.rested > 0.0 and stats.effects().any(func(e: String) -> bool: return e.begins_with("Rested")), "and you are rested")
	var gain := func() -> float:
		stats.stamina = 10.0
		stats._rest = 0.0
		stats.tick(0.5)
		return stats.stamina - 10.0
	stats.hunger = 100.0
	stats.thirst = 100.0
	var with: float = gain.call()
	stats.rested = 0.0
	_check(is_equal_approx(with / gain.call(), 1.3), "stamina comes back faster")
	stats.rested = 77.0
	_check(w._saver.save() and SaveSystem.read()["data"]["rested"] == 77.0, "that is saved")
	stats.rested = 0.0


func _kitchen() -> void:
	print("Kitchen")
	_room(12, 6)
	var eat := func() -> Array:
		w.inventory.add("stew", 1)
		stats.hunger = 10.0
		stats.well_fed = 0.0
		w._actions.consume("stew")
		return [stats.hunger - 10.0, stats.well_fed]
	var plain: Array = eat.call()
	_add("CAMPFIRE", 8, -3)
	_add("TABLE", 7, -3)
	_check(_now() == ["kitchen"], "a fire and a table")
	var good: Array = eat.call()
	_check(is_equal_approx(good[0], plain[0] * 1.25) and is_equal_approx(good[1], plain[1] * 1.5), "a meal does more good")
	w.player.position = w.cell_to_world(_at(-3, 2))
	_check(w.survival.can_cook(), "you can cook anywhere in it")
	w.player.position = w.cell_to_world(_at(-3, 10))
	_check(not w.survival.can_cook(), "not outside")


func _workshop() -> void:
	print("Workshop")
	_room(12, 4)
	_add("FURNACE", 8, -3)
	_add("ANVIL", 7, -3)
	var recipe: Dictionary = Crafting.recipes().filter(func(r: Dictionary) -> bool: return r["id"] == "copper_ingot")[0]
	_check(not w.survival.near_furnace(), "too far from the furnace")
	_add("STORAGE", 6, -3)
	_check(_now() == ["workshop"] and w.survival.near_furnace() and w.survival.near_anvil(), "in a workshop you reach both")
	w.inventory.add("copper_ore", 80)
	w.inventory.add("wood", 44)
	w._actions.craft(recipe, 40)
	_check(w.inventory.count("copper_ingot") == 40 and w.inventory.count("copper_ore") == 10, "one in four gives back an ore")
	_add("STORAGE", 6, -3)
	w.set_tile(_at(6, -3), w.T.GRASS)
	w.player.position = w.cell_to_world(_at(7, -2))
	w._actions.craft(recipe, 4)
	_check(w.inventory.count("copper_ore") == 2, "nowhere else")


func _hall() -> void:
	print("Hall")
	var seats := ["CHAIR", "BIRCH_CHAIR", "STOOL", "PINE_STOOL", "BENCH", "PALM_BENCH"]
	for wide in [6, 7]:
		_room(wide, 6)
		_add("TABLE", 2, 1)
		if wide == 7:
			_check(rooms.look(here).missing == {"hall": "6 seats and 2 banners"}, "a table in a big room asks for the rest")
		for x in 6:
			_add(seats[x], x - 3, -3)
		for x in [-2, 1]:
			w.hangings.put("banner", _at(x, -4))
		_check(_now() == ([] if wide == 6 else ["hall"]), "36 tiles are too few" if wide == 6 else "42 tiles, a table, six seats and two banners")
	w.survival.advance(0.0)
	_check(stats.regen_scale == 1.5, "you heal faster")
	w.player.position = w.cell_to_world(_at(0, 12))
	w.survival.advance(0.0)
	_check(stats.regen_scale == 1.0, "only in there")
	_room(20, 20)
	_check(rooms.look(here).tiles == 400 and not w.can_spawn_at(_at(5, 5)), "nothing appears in a hall of 400 tiles")
	_room(21, 20)
	_check(rooms.look(here).tiles == 0 and w.building.is_enclosed(_at(3, 3)) == false, "that is the limit")
	var start := Time.get_ticks_usec()
	for x in range(-10, 10):
		for y in range(-10, 10):
			w.building.is_enclosed(_at(x, y))
	_check(Time.get_ticks_usec() - start < 60000, "and looking is quick (%d us)" % (Time.get_ticks_usec() - start))


func _creative() -> void:
	print("Creative mode")
	_room(8, 6)
	w.creative.costless = true
	Crafting.costless = true
	w.creative.furnish()
	Crafting.costless = false
	_check(_now() == ["bedroom", "kitchen", "workshop", "hall"], "one button furnishes a room (%s)" % str(_now()))
