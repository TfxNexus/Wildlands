extends SceneTree
## The four seasons (3.4, D-162): when they come, what grows, how the land looks, finds, special days.
## Run: godot --headless --path . -s tests/seasons_test.gd

var w: Node2D
var state: Node
var year: RefCounted
var _class: GDScript      # seasons.gd, loaded once the game is there
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  ok   " + what if ok else "  FAIL " + what)
	failures += 0 if ok else 1


func _run() -> void:
	SaveSystem.base = "user://test_seasons"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	Totals.path = "user://test_seasons_totals.json"
	GameSettings.path = "user://test_seasons.cfg"
	state = root.get_node("GameState")
	_class = load("res://seasons.gd")
	state.new_run()
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	w.spawner.enabled = false
	w.animals.enabled = false
	w.clock.running = false
	w.survival.set_process(false)
	w.player.set_physics_process(false)
	w.set_process(false)
	year = w.seasons
	_check(year.now() == "summer" and not year.is_on() and year.warmth("forest") == 0.0, "off in the tests: a summer without effects")
	_class.enabled = true
	_calendar()
	_weather()
	_warmth()
	_crops()
	_bushes()
	_look()
	_finds()
	_feasts()
	_items()
	_switch()
	SaveSystem.delete()
	print("RESULT: " + ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(failures)


func _day(day: int, time: float = 0.5) -> void:
	w.clock.set_clock(day, time)
	year.settle()


func _here() -> Vector2i:
	return w.world_to_cell(w.player.position)


func _calendar() -> void:
	print("Calendar")
	var at := func(day: int) -> String: return _class.names()[_class.of_day(day)]
	_check(at.call(1) == "spring" and at.call(10) == "spring" and at.call(11) == "summer" and at.call(21) == "autumn" and at.call(31) == "winter" and at.call(40) == "winter" and at.call(41) == "spring", "ten days each, then from the start")
	_day(1)
	_check(year.news().begins_with("Spring begins") and year.share() == Vector4(1, 0, 0, 0), "the world begins in full spring")
	_day(5)
	_check(year.news() == "Tomorrow is Blossom Day", "the special day is announced")
	_day(11, 0.25)
	_check(year.share().x > 0.9, "the first morning of summer still looks like spring")
	_day(11, 0.75)
	_check(is_equal_approx(year.share().y, 0.5), "by evening half of it has turned")
	_day(12)
	_check(year.share() == Vector4(0, 1, 0, 0), "a day later all")
	var was := -1.0
	var back := false
	w.clock.set_clock(3, 0.3)
	for i in 60:   # two days and a half
		w.clock.advance(10.0)
		back = back or w.clock.days() < was
		was = w.clock.days()
	_check(not back and is_equal_approx(was, 3.3 + 600.0 / 240.0), "time never jumps back, also not at midnight (%.2f)" % was)


func _weather() -> void:
	print("Weather")
	var sky: GDScript = load("res://weather.gd")
	_day(35)
	_check(sky.kind_for("grassland", 0.4, 0, 0.5, year) == "snow" and sky.kind_for("forest", 0.7, 0, 0.5, year) == "blizzard", "in winter rain falls as snow")
	_check(sky.kind_for("beach", 0.4, 0, 0.5, year) == "rain", "not on the beach")
	_check(sky.kind_for("desert", -0.9, 0, 0.5, year) == "clear", "no hot days")
	_day(15)
	_check(sky.kind_for("grassland", -0.45, 0, 0.5, year) == "heat" and sky.kind_for("grassland", -0.45, 0, 0.5) == "clear", "more of them in summer")
	_day(25)
	_check(sky.kind_for("grassland", 0.0, 0.18, 0.3, year) == "fog" and sky.kind_for("grassland", 0.0, 0.18, 0.3) == "clear", "more fog in autumn")


func _warmth() -> void:
	print("Warmth")
	_day(5)
	var spring: float = w.survival.ambient()
	_day(35)
	var winter: float = w.survival.ambient()
	_check(year.warmth("forest") == -14.0 and year.warmth("beach") == -7.0, "winter is cold, half as much in mild lands")
	_check(winter < spring - 6.0, "and you feel it (%d, %d)" % [spring, winter])


func _crops() -> void:
	print("Crops")
	var bad: Array = w.farm.crops().values().filter(func(c: Dictionary) -> bool: return not c.has("seasons") or c["seasons"].is_empty() or c["seasons"].size() > 3)
	_check(bad.is_empty(), "every crop has its seasons")
	for season: String in _class.names():
		_check(w.farm.crops().values().filter(func(c: Dictionary) -> bool: return season in c["seasons"] and not c.get("tree", false)).size() >= 3, "three or more crops for %s" % season)
	# the nearest bit of land where it snows, and one where it doesn't
	var cold := Vector2i.MAX
	var mild := Vector2i.MAX
	for ring in range(0, 1200, 32):
		for i in 12:
			var cell := Vector2i(Vector2.from_angle(TAU * i / 12.0) * ring)
			var land: String = year._land(cell)
			if cold == Vector2i.MAX and land in ["grassland", "forest"]:
				cold = cell
			if mild == Vector2i.MAX and land in ["beach", "desert"]:
				mild = cell
	_day(15)
	_check(year.grows("melon", cold) == 1.0 and year.grows("cabbage", cold) == 0.5, "in summer melons grow, cabbage waits")
	_day(35)
	_check(year.grows("melon", cold) == 0.0 and year.grows("cabbage", cold) == 1.0, "in winter only hardy crops grow")
	_check(year.grows("melon", mild) == 0.5, "but on a beach or in a desert the others go on slowly")
	state.roofs[cold] = ["glass_roof", 0]
	_check(year.grows("melon", cold) == 1.0, "and under glass everything does")
	state.roofs.erase(cold)
	var cell := _here() + Vector2i(2, 2)
	w.set_tile(cell, w.T.GRASS)
	w.set_tile(cell, TileDefs.id_of(w.farm.TILE))
	w.farm.sow("wheat", cell)
	state.farm[cell]["grown"] = 50.0
	_check(w.farm.status(cell).contains("Rests until spring") or w.farm.status(cell).contains("its time"), "the field says so: " + w.farm.status(cell))
	w.farm.wet(cell)
	var before: float = state.farm[cell]["grown"]
	w.farm.advance(5.0)
	_check(state.farm[cell]["grown"] - before < 4.0 and state.farm[cell]["crop"] == "wheat", "it waits, but nothing dies")


func _bushes() -> void:
	print("Picked plants")
	var berries := TileDefs.harvest(w.T.BUSH)
	var wood := TileDefs.harvest(w.T.FOREST)
	var cold := Vector2i.ZERO
	for ring in range(0, 1200, 32):
		if year._land(Vector2i(ring, ring)) in ["grassland", "forest"]:
			cold = Vector2i(ring, ring)
			break
	_day(3)
	_check(year.regrows(cold, berries) == 1.5 and year.regrows(cold, wood) == 1.0, "faster in spring, trees don't mind")
	_day(35)
	_check(is_equal_approx(year.regrows(cold, berries), 0.3), "slow in winter")
	var cell := _here() + Vector2i(4, 1)
	w.regrow_timers[cell] = 100.0
	w._gathering.update_regrow(1.0)
	_check(w.regrow_timers[cell] < 99.95 and is_equal_approx(w.regrow_timers[cell], 100.0 - year.pace(cell)), "the clock of each goes by it")
	w.regrow_timers.erase(cell)


func _look() -> void:
	print("Look")
	var tree := _here() + Vector2i(3, 0)
	w.set_tile(tree, w.T.FOREST)
	_day(15)
	var row: float = w._chunks.objects[tree].region_rect.position.y
	_day(35)
	_check(row == 0.0 and w._chunks.objects[tree].region_rect.position.y == 64.0, "trees stand in snow in winter")
	_check(w.hud._year.visible and (w.hud._year.texture as AtlasTexture).region.position.x == 39.0, "a snowflake beside the clock")
	_day(45)
	_check(w._chunks.objects[tree].region_rect.position.y == 0.0, "and are green again in spring")
	_check(w._chunks._open.decor.material != null and load("res://assets/art/season_finds.png") != null, "tufts change too")


func _finds() -> void:
	print("Finds")
	var kinds: Array = _class.names().map(func(s: String) -> String: return _class.data()["seasons"][s]["find"])
	_check(kinds.all(func(k: String) -> bool: return TileDefs.get_def(TileDefs.id_of(k)).has("find")), "one for every season")
	# go where the grass is
	w.creative.find_biome("forest")
	w.map.update(_here(), true) if w.map.get_method_argument_count("update") > 1 else w.map.update(_here())
	state.finds = {}
	state.finds_of = -1
	_day(3)
	year._first = true
	year.update(2.0)
	year._first = true
	year.update(2.0)
	_check(state.finds.size() >= 2, "wild garlic grows around you (%d)" % state.finds.size())
	var spots: Array = state.finds.values()
	_check(spots.all(func(c: Vector2i) -> bool: return w.get_tile(c) == TileDefs.id_of("WILD_GARLIC")), "on the map")
	var ground: Array = spots.map(func(c: Vector2i) -> int: return w.ground_type(c))
	Drops.instant = true
	w._gathering.strike(spots[0])
	_check(w.inventory.count("wild_garlic") >= 2 and w.get_tile(spots[0]) == ground[0] and not w.data.places.has(spots[0]), "pick it, and the ground is as it was")
	year.update(2.0)
	_check(w.get_tile(spots[0]) == ground[0], "it doesn't come back this season")
	var rows: Array = JSON.parse_string(JSON.stringify(_class.to_rows(state.finds)))
	_check(_class.from_rows(rows) == state.finds, "saved and loaded")
	var data: Dictionary = state.to_dict() if state.has_method("to_dict") else {}
	_check(data.is_empty() or data.has("finds"), "in the save")
	_day(15)
	year.update(2.0)
	_check(spots.all(func(c: Vector2i) -> bool: return TileDefs.get_def(w.get_tile(c))["name"] != "WILD_GARLIC"), "gone when summer comes")
	_check(state.finds_of == 1, "and raspberries take their turn")


func _feasts() -> void:
	print("Special days")
	_day(6)
	_check(year.is_feast_of("spring") and year.grows("carrot", _here()) == 2.0 and year.regrows(_here(), TileDefs.harvest(w.T.BUSH)) == 8.0, "Blossom Day: everything grows fast")
	_check((w.hud._year.texture as AtlasTexture).region.position.y == 13.0, "a star beside the clock")
	_day(16, 0.9)
	w.spawner.enabled = true
	w.spawner.active = true
	for i in 200:
		w.spawner._process(1.0)
	_check(w.spawner.count() == 0, "Midsummer: nobody comes at night")
	w.spawner.enabled = false
	_day(26)
	var cell := _here() + Vector2i(2, 0)
	w.set_tile(cell, w.T.GRASS)
	w.set_tile(cell, TileDefs.id_of(w.farm.TILE))
	w.farm.sow("pumpkin", cell)
	state.farm[cell]["grown"] = 840.0
	w.inventory.remove("pumpkin", w.inventory.count("pumpkin"))
	w.farm.harvest(cell)
	_check(w.inventory.count("pumpkin") >= 2, "the Harvest Feast: double (%d)" % w.inventory.count("pumpkin"))
	_day(36, 0.9)
	var loot: Array = w._gathering._loot("slime", false)
	_check(year.is_feast_of("winter") and not loot.is_empty(), "the Long Night")
	_check(_class.data()["seasons"].values().all(func(s: Dictionary) -> bool: return s["feast"]["say"].length() < 90 and s["say"].length() < 130), "short words")


func _items() -> void:
	print("Meals")
	for id: String in ["garlic_bread", "raspberry_cooler", "roast_chestnuts", "winter_punch"]:
		_check(Icons.has(id) and ItemDefs.field(id, "boon") != "" and FileAccess.get_file_as_string("res://data/recipes.json").contains("\"output\": {\"%s\"" % id), id + " can be made")
	var lines: Array = load("res://favors.gd").data()["lines"]
	_check(lines.filter(func(l: Variant) -> bool: return l is Array and (l[1].has("season") or l[1].has("feast"))).size() >= 8, "people talk about it")


func _switch() -> void:
	print("Switch")
	_day(35)
	GameSettings.seasons = false
	year.settle()
	_check(year.now() == "summer" and year.warmth("forest") == 0.0 and not w.hud._year.visible and year.share() == Vector4(0, 1, 0, 0), "off in the settings: always summer")
	GameSettings.seasons = true
	state.creative = true
	w.creative.season = "autumn"
	w.creative.feast = true
	w.creative.apply()
	_check(year.now() == "autumn" and year.is_feast_of("autumn") and year.share().z == 1.0, "creative mode picks one, and its special day")
	w.creative.season = ""
	w.creative.feast = false
	w.creative.apply()
	_check(year.now() == "winter" and not year.is_feast(), "and lets it go")
	state.creative = false
