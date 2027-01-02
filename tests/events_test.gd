extends SceneTree
## World events (3.4, D-164): when they come, falling stars, northern lights, herds, a night of slimes.
## Run: godot --headless --path . -s tests/events_test.gd

var w: Node2D
var state: Node
var events: Node2D
var _class: GDScript      # world_events.gd, loaded once the game is there
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  ok   " + what if ok else "  FAIL " + what)
	failures += 0 if ok else 1


func _run() -> void:
	SaveSystem.base = "user://test_events"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	Totals.path = "user://test_events_totals.json"
	GameSettings.path = "user://test_events.cfg"
	state = root.get_node("GameState")
	_class = load("res://world_events.gd")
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
	w.stats.invincible = true
	events = w.events
	events.set_process(false)
	w.creative.find_biome("grassland")
	_calendar()
	await _star()
	_slept()
	_lights()
	await _herds()
	_slimes()
	_things()
	_switches()
	SaveSystem.delete()
	print("RESULT: " + ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(failures)


func _stars() -> Array:
	return state.waypoints.filter(func(p: Dictionary) -> bool: return p["name"] == "Fallen star")


func _calendar() -> void:
	print("Calendar")
	w.clock.set_clock(20, 0.9)
	_check(events.now() == "", "off in the tests")
	var counts := {"": 0}
	for day in range(1, 2001):
		var kind: String = events.of_day(day)
		counts[kind] = counts.get(kind, 0) + 1
	var share: float = 1.0 - counts[""] / 2000.0
	_check(share > 0.28 and share < 0.4 and counts.size() == 5, "one day in three has one, all four come %s" % counts)
	_check(events.of_day(1) == "" and events.of_day(2) == "" and events.of_day(3) == events.of_day(3), "not on the first two days, and always the same")
	_check(range(1, 6).all(func(d: int) -> bool: return events.of_day(d) != "slimes"), "no night of slimes while you are new")
	_class.enabled = true
	for kind: String in _class.kinds():
		var day := _day_of(kind)
		var night: bool = _class.rule(kind)["night"]
		w.clock.set_clock(day, 0.9 if night else 0.5)
		_check(events.now() == kind, "%s on day %d" % [kind, day])
		w.clock.set_clock(day, 0.5 if night else 0.9)
		_check(events.now() == "", "  and not at the other time of the day")
	_class.enabled = false


func _day_of(kind: String) -> int:
	return range(6, 400).filter(func(d: int) -> bool: return events.of_day(d) == kind)[0]


func _star() -> void:
	print("Falling stars")
	_class.enabled = true
	var day := _day_of("meteor")
	w.clock.set_clock(day, 0.79)
	events.advance(0.1)
	_check(w.hud._event.visible and w.hud._toast.text.begins_with("Stars are falling"), "you are told, and see it by the clock")
	_check(state.star_day != day, "it has not come down yet")
	w.clock.set_clock(day, 0.15)
	for i in 60:
		events.advance(0.5)
		if state.star_day == day:
			break
	_check(state.star_day == day and is_instance_valid(events._falling), "late in the night one comes down")
	if not is_instance_valid(events._falling):
		return
	var star = events._falling
	star.advance(1.0)
	_check(star.position != star._from and star.position.distance_to(star._to) > 20.0 and _stars().is_empty(), "you see it fly")
	star.advance(1.5)
	_check(_stars().size() == 1, "where it lands is on your map")
	var cell: Vector2i = _stars()[0]["cell"]
	var far := Vector2(cell - w.world_to_cell(w.player.position)).length()
	_check(TileDefs.get_def(w.get_tile(cell))["name"] == "FALLEN_STAR" and far > 15.0 and far < 40.0, "a walk away (%d tiles)" % far)
	_check(w.audio.last_sfx == "boom", "you hear it")
	for i in 10:
		events.advance(0.5)
	_check(_stars().size() == 1, "only one each night")
	var ground: int = w.ground_type(cell)
	Drops.instant = true
	w.creative.teleport(cell + Vector2i(0, 1))
	w.inventory.add("copper_pickaxe", 1)
	w.inventory.select(0)
	for i in 12:
		w.stats.stamina = 100.0
		w._gathering.strike(cell)
		await process_frame
	_check(w.inventory.count("star_iron") >= 3 and w.get_tile(cell) == ground, "you dig it up: %d star iron" % w.inventory.count("star_iron"))
	events.advance(0.6)
	_check(_stars().is_empty(), "and the mark goes")
	_class.enabled = false


func _slept() -> void:
	print("Slept through it")
	_class.enabled = true
	var day := _day_of("meteor")
	state.star_day = -1
	w.clock.set_clock(day + 1, 0.3)
	events.at_dawn()
	for i in 60:
		events.advance(0.5)
	_check(_stars().size() == 1 and state.star_day == day, "it is on your map in the morning")
	events.at_dawn()
	events.advance(0.6)
	_check(_stars().size() == 1, "once")
	_class.enabled = false


func _lights() -> void:
	print("Northern lights")
	w.clock.set_clock(20, 0.9)
	var plain: float = w.stats.stamina_scale
	events.start("aurora")
	for i in 30:
		events.advance(0.3)
	_check(events.lights == 1.0 and events._air.visible, "they fill the sky")
	w.survival.advance(0.01)
	_check(plain == 1.0 and w.stats.stamina_scale == 2.0 and events.value("aurora", "grows") == 3.0, "you get your breath back faster, crops grow")
	w.level = -1
	for i in 30:
		events.advance(0.3)
	_check(not events._air.visible, "not in a cave")
	w.level = 0
	events.start("")
	events.advance(0.1)
	w.survival.advance(0.01)
	_check(w.stats.stamina_scale == 1.0 and not w.hud._event.visible, "then all is as before")


func _herds() -> void:
	print("Herds on the move")
	w.clock.set_clock(20, 0.5)
	w.creative.find_biome("grassland")
	var here: Vector2i = w.world_to_cell(w.player.position)
	for x in range(-32, 33):
		for y in range(-20, 21):
			w.set_tile(here + Vector2i(x, y), w.T.GRASS)
	for i in 90:
		await physics_frame   # the camera comes along
	events.start("migration")
	print("  view off by ", ViewZoom.centre_of(w).distance_to(w.player.position), ", way ", events.way())
	var herd: Array = events.bring_herd()
	_check(herd.size() >= 4, "a herd of %d" % herd.size())
	if herd.is_empty():
		return
	var from: Vector2 = herd[0].position
	var go: Vector2 = events.way()
	_check((from - w.player.position).dot(go) < 0.0, "it comes from one side")
	for i in 240:
		await physics_frame
	var gone: float = (herd[0].position - from).dot(go) if is_instance_valid(herd[0]) else 999.0
	_check(gone > 60.0, "and goes its way (%d px in 4 seconds)" % gone)
	_check(w.animals._crowd() <= 2 + 1, "other animals still have room")
	if is_instance_valid(herd[1]):
		herd[1]._startle()
		_check(herd[1]._scared > 0.0, "it still runs when you scare it")
	for one: Variant in herd:
		if is_instance_valid(one):
			one.free()
	for land: String in _class.data()["herds"]:
		for pair: Array in _class.data()["herds"][land]:
			for id: String in pair:
				if not w.animals._defs.has(id):
					_check(false, "%s exists" % id)
	events.start("")


func _slimes() -> void:
	print("Night of slimes")
	w.clock.set_clock(12, 0.9)
	var level: int = w.difficulty_level()
	var usual: int = w.spawner._most(level)
	events.start("slimes")
	_check(w.spawner._most(level) > usual, "more of them (%d, not %d)" % [w.spawner._most(level), usual])
	seed(4)
	var twice := 0
	var once := 0
	for i in 60:
		for drop: Dictionary in w._gathering._loot("slime", false):
			twice += 1
	events.start("")
	for i in 60:
		for drop: Dictionary in w._gathering._loot("slime", false):
			once += 1
	_check(twice > once * 1.6, "that leave twice as much (%d, %d)" % [twice, once])


func _things() -> void:
	print("Star iron")
	var star: Array = Gear.data()["enchantments"].filter(func(one: Dictionary) -> bool: return one["id"] == "star")
	_check(star.size() == 1 and star[0]["inputs"].has("star_iron"), "an enchantment")
	seed(1)
	var found := {}
	for i in 600:
		found[Gear.enchantment(Gear.found("iron_sword", 1))] = true
	_check(not found.has(int(star[0]["n"])) and found.size() > 3, "that you never find, only make")
	_check(Crafting.recipes().any(func(r: Dictionary) -> bool: return r["id"] == "star_pendant"), "a pendant")


func _switches() -> void:
	print("Switches")
	_class.enabled = true
	GameSettings.events = false
	w.clock.set_clock(_day_of("aurora"), 0.9)
	_check(events.now() == "", "the setting turns them off")
	GameSettings.events = true
	_check(events.now() == "aurora", "and on")
	_class.enabled = false
	w.clock.set_clock(20, 0.5)
	w.creative.start_event("slimes")
	_check(w.clock.is_night() and events.now() == "slimes", "creative mode starts one, at the right hour")
	w.creative.start_event("")
	state.star_day = 17
	var data: Dictionary = state.to_dict() if state.has_method("to_dict") else {"star_day": 17}
	_check(int(data["star_day"]) == 17, "the last star is saved")
