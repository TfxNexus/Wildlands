extends SceneTree
## Weather (3.4, D-161): where and when it comes, and what it does to fields, fires, power, travel,
## boats, creatures and you.
## Run: godot --headless --path . -s tests/weather_test.gd

var w: Node2D
var state: Node
var sky: Node2D
var _kinds: GDScript                   # weather.gd, loaded once the game is there
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  ok   " + what if ok else "  FAIL " + what)
	failures += 0 if ok else 1


func _run() -> void:
	SaveSystem.base = "user://test_weather"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	Totals.path = "user://test_weather_totals.json"
	GameSettings.path = "user://test_weather.cfg"
	state = root.get_node("GameState")
	_kinds = load("res://weather.gd")
	state.new_run()
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	w.spawner.enabled = false
	w.animals.enabled = false
	w.clock.running = false
	w.clock.set_clock(3, 0.5)
	w.survival.set_process(false)
	w.player.set_physics_process(false)
	sky = w.weather
	sky.set_process(false)
	_data()
	_come_and_go()
	_look()
	_warmth()
	_fields()
	_fire()
	_power()
	_travel()
	_sea()
	_senses()
	await _lightning()
	_people()
	_creative()
	_night()
	SaveSystem.delete()
	print("RESULT: " + ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(failures)


func _make(kind: String) -> void:
	sky.forced = kind
	sky.settle()


func _here() -> Vector2i:
	return w.world_to_cell(w.player.position)


func _data() -> void:
	print("Kinds")
	var kinds: Array = _kinds.kinds()
	_check(kinds.size() == 9 and kinds[0] == "clear", "nine kinds")
	_check(load("res://assets/art/weather.png").get_width() == kinds.size() * 13, "a picture for each")
	_check(_kinds.data()["lands"].values().all(func(land: Dictionary) -> bool: return land.values().all(func(k: String) -> bool: return k in kinds)), "lands only have kinds that exist")
	_check(_kinds.kind_for("grassland", 0.7, 0, 0.5) == "storm" and _kinds.kind_for("desert", 0.7, 0, 0.5) == "sandstorm" and _kinds.kind_for("snow", 0.7, 0, 0.5) == "blizzard", "the same front is a storm, a sandstorm or a blizzard")
	_check(_kinds.kind_for("forest", 0.4, 0, 0.5) == "rain" and _kinds.kind_for("snow", 0.4, 0, 0.5) == "snow" and _kinds.kind_for("desert", 0.4, 0, 0.5) == "clear", "and rain, snow or nothing")
	_check(_kinds.kind_for("grassland", 0.0, 0.5, 0.3) == "fog" and _kinds.kind_for("grassland", 0.0, 0.5, 0.6) == "clear" and _kinds.kind_for("swamp", 0.0, 0.5, 0.6) == "fog", "fog in the morning, in swamps all day")
	_check(_kinds.kind_for("desert", -0.6, 0, 0.5) == "heat" and _kinds.kind_for("desert", -0.6, 0, 0.9) == "clear" and _kinds.kind_for("forest", -0.6, 0, 0.5) == "clear", "heat only by day, and not under trees")


func _come_and_go() -> void:
	print("Where and when")
	_check(sky.at(_here()) == "clear", "tests have a clear sky")
	_kinds.enabled = true
	var count := {}
	var spells := 0
	var total := 0
	for x in range(-6, 6):
		for y in range(-6, 6):
			var cell := Vector2i(x, y) * 160
			var was := ""
			for i in 48:   # two days
				w.clock.set_clock(3 + i / 24, (i % 24) / 24.0)
				var kind: String = sky.at(cell)
				count[kind] = count.get(kind, 0) + 1
				spells += int(kind != was)
				was = kind
				total += 1
	var words := ""
	for kind: String in count:
		words += " %s %.1f%%" % [kind, 100.0 * count[kind] / total]
	print("  ", words, "   a spell lasts ", snappedf(240.0 / 24.0 * total / spells, 1), " s")
	_check(count.size() == 9, "all kinds come somewhere")
	_check(count["clear"] > total * 0.4, "most of the time it is fair")
	var wet: int = count.get("rain", 0) + count.get("storm", 0) + count.get("snow", 0) + count.get("blizzard", 0)
	_check(wet > total * 0.1 and wet < total * 0.35, "rain or snow now and then")
	_check(count["storm"] + count["blizzard"] + count["sandstorm"] < total * 0.1, "storms are rare")
	w.clock.set_clock(1, 0.9)
	var fair := true
	for x in range(-20, 20):
		fair = fair and sky.at(Vector2i(x * 50, x * 31)) == "clear"
	_check(fair, "the first day is fair everywhere")
	# the same front further east a little later
	w.clock.set_clock(4, 0.5)
	var same := 0
	for x in range(-20, 20):
		var spot := Vector2(x * 64, 300)
		var before: float = sky._noise.get_noise_3d(spot.x - _kinds.DRIFT.x * sky.now(), spot.y - _kinds.DRIFT.y * sky.now(), sky.now() * _kinds.CHANGE)
		var later: float = sky.now() + 20.0
		var moved: Vector2 = spot + _kinds.DRIFT * 20.0
		var after: float = sky._noise.get_noise_3d(moved.x - _kinds.DRIFT.x * later, moved.y - _kinds.DRIFT.y * later, later * _kinds.CHANGE)
		same += int(absf(before - after) < 0.12)
	_check(same >= 36, "fronts move from west to east")
	var again: String = sky.at(Vector2i(400, 300))
	sky._known.clear()
	_check(sky.at(Vector2i(400, 300)) == again, "the same place and time has the same weather")
	_kinds.enabled = false
	sky._known.clear()
	w.clock.set_clock(3, 0.5)


func _look() -> void:
	print("Look")
	_make("rain")
	_check(sky._air.visible and sky.shown["rain"] > 0.4, "you see it rain")
	_check(w.clock.color.get_luminance() < w.clock.plain.get_luminance(), "and it is darker")
	_check(w.audio._around["rain"].playing, "and you hear it")
	w.level = -1
	sky.settle()
	_check(not sky._air.visible and not w.audio._around["rain"].playing, "not in a cave")
	w.level = 0
	var here := _here()
	state.roofs[here] = ["thatch_roof", 0]
	sky.settle()
	_check(not sky.is_open(here) and sky.is_open(here + Vector2i(3, 0)), "a roof keeps it out")
	var picture: Image = sky._roofed
	_check(picture.get_pixelv(here - sky._cover_at).r > 0.5 and picture.get_pixelv(here + Vector2i(3, 0) - sky._cover_at).r < 0.5, "no rain is drawn in your room")
	state.roofs.erase(here)
	_make("clear")
	_check(not sky._air.visible and w.clock.color == w.clock.plain, "a clear sky leaves nothing behind")
	w.hud._toast.text = ""
	_make("fog")
	sky.advance(0.1)
	_check(not w.hud._toast.text.begins_with("Fog"), "you aren't told at once")
	for i in 30:
		sky.advance(0.1)
	_check(w.hud._toast.text.begins_with("Fog"), "but when it stays")


func _warmth() -> void:
	print("Warmth")
	_make("clear")
	var normal: float = w.survival.ambient()
	_make("storm")
	_check(is_equal_approx(w.survival.ambient(), normal - 12.0), "a storm is cold")
	_make("heat")
	_check(w.survival.ambient() > normal + 15.0, "a hot day is hot")
	_make("clear")


func _fields() -> void:
	print("Fields")
	var cells: Array[Vector2i] = [_here() + Vector2i(2, 2), _here() + Vector2i(3, 2)]
	for cell in cells:
		w.set_tile(cell, w.T.GRASS)
		w.set_tile(cell, TileDefs.id_of(w.farm.TILE))
		state.farm[cell] = w.farm.fresh() if w.farm.has_method("fresh") else {"crop": "", "grown": 0.0, "wet": 0.0, "bare": 0.0, "likes": 0, "rich": 0}
		state.farm[cell]["crop"] = "wheat"
	state.roofs[cells[1]] = ["thatch_roof", 0]
	_make("rain")
	w.farm.advance(2.0)
	_check(w.farm.is_wet(cells[0]) and not w.farm.is_wet(cells[1]), "rain wets a field, not under a roof")
	_check(state.farm[cells[0]]["grown"] > 0.0 and state.farm[cells[1]]["grown"] == 0.0, "and it grows")
	state.roofs.erase(cells[1])
	var fast: float = w.farm.speed(cells[0])
	_make("snow")
	_check(is_equal_approx(w.farm.speed(cells[0]), fast * 0.5), "half as fast in snow")
	_make("heat")
	var wet: float = state.farm[cells[0]]["wet"]
	w.farm.advance(2.0)
	_check(is_equal_approx(wet - state.farm[cells[0]]["wet"], 4.0), "soil dries twice as fast in the heat")
	_make("clear")


func _fire() -> void:
	print("Fire")
	var cell := _here() + Vector2i(-3, 0)
	w.set_tile(cell, w.T.CAMPFIRE)
	var near: Vector2 = w.cell_to_world(cell) + Vector2(24, 0)
	var far: Vector2 = w.cell_to_world(cell) + Vector2(50, 0)
	_check(w.lights.covers(near) and w.lights.covers(far), "a campfire keeps you safe")
	_make("storm")
	_check(w.lights.covers(near) and not w.lights.covers(far), "in a storm only close to it")
	for i in 60:
		w.lights.update(0.1, w.clock.color)
	_check(is_equal_approx(w.lights.cells[cell].texture_scale, 0.5), "and it looks smaller")
	state.roofs[cell] = ["thatch_roof", 0]
	_check(w.lights.covers(far), "not with a roof over it")
	state.roofs.erase(cell)
	w.set_tile(cell, w.T.GRASS)
	_make("clear")


func _power() -> void:
	print("Power")
	var cell := _here() + Vector2i(0, -3)
	state.power[cell] = {"makes": 10.0, "charge": 0.0, "fuel": 0.0}
	_check(w.power._gives(cell, {"from": "wind"}, 1.0) == 10.0 and w.power._gives(cell, {"from": "sun"}, 1.0) == 10.0, "a clear day is as before")
	_make("storm")
	_check(is_equal_approx(w.power._gives(cell, {"from": "wind"}, 1.0), 18.0) and is_equal_approx(w.power._gives(cell, {"from": "sun"}, 1.0), 2.0), "a storm is good for windmills, not for panels")
	_check(w.power._gives(cell, {"from": "water"}, 1.0) == 10.0, "rivers don't mind")
	state.power.erase(cell)
	_make("clear")


func _travel() -> void:
	print("On foot")
	_make("blizzard")
	w.hazards.advance(0.01)
	_check(is_equal_approx(w.player.speed_scale, 0.75), "a blizzard slows you")
	state.roofs[_here()] = ["thatch_roof", 0]
	w.hazards.advance(0.01)
	_check(w.player.speed_scale == 1.0, "not under a roof")
	state.roofs.erase(_here())
	_make("rain")
	w.hazards.advance(0.01)
	_check(w.player.speed_scale == 1.0, "rain doesn't")
	_make("clear")


func _sea() -> void:
	print("At sea")
	_make("storm")
	_check(sky.sail(Vector2.RIGHT) > 1.3 and sky.sail(Vector2.LEFT) < 0.7, "with the wind you sail faster, against it slower")
	_check(sky.push() == Vector2.ZERO, "on land nothing pushes you")
	var home: Vector2 = w.player.position
	var sea: Variant = null
	for ring in range(20, 400, 10):
		for i in 16:
			var cell := Vector2i(Vector2.from_angle(TAU * i / 16.0) * ring)
			if sea == null and w.map.generator.is_water(cell) and w.water_depth(cell) > load("res://seabed.gd").ROCK_DEPTH:
				sea = cell
	_check(sea != null, "there is open sea")
	w.player.position = w.cell_to_world(sea)
	w.player.set_boating(true)
	_check(sky.push().x > 0.0, "out at sea the storm pushes you east")
	state.boats.assign([{"id": 1, "kind": "canoe", "health": 50.0, "parts": [], "slots": []}])
	state.boat = 1
	sky._batter(4.5)
	_check(state.boats[0]["health"] == 47.0, "and batters your boat")
	_make("rain")
	sky._batter(4.5)
	_check(state.boats[0]["health"] == 47.0 and sky.push() == Vector2.ZERO, "rain does neither")
	state.boats.clear()
	state.boat = 0
	w.player.set_boating(false)
	w.player.position = home
	_make("clear")


func _senses() -> void:
	print("Senses")
	_make("fog")
	_check(is_equal_approx(sky.here("sight"), 0.6), "in fog they notice you later")
	_make("rain")
	w.fishing._wait_again()
	_check(w.fishing._time_left <= float(w.fishing.number("wait_max")) * 0.7, "fish bite sooner in the rain")
	_make("clear")


func _lightning() -> void:
	print("Lightning")
	_make("storm")
	w.stats.health = 100.0
	w.player._invulnerable = 0.0
	var bolt: Node2D = sky.strike(w.player.position)
	bolt.set_physics_process(false)
	bolt.advance(0.5)
	_check(w.stats.health == 100.0, "first a ring on the ground")
	bolt.advance(0.7)
	_check(w.stats.health < 100.0, "then it strikes whoever stayed")
	w.stats.health = 100.0
	w.player._invulnerable = 0.0
	bolt = sky.strike(w.player.position + Vector2(40, 0))
	bolt.set_physics_process(false)
	bolt.advance(1.2)
	_check(w.stats.health == 100.0, "not who is out of the ring")
	var slime: Enemy = w.spawner.spawn_at(_here() + Vector2i(4, 0), false, false)
	slime.set_physics_process(false)
	var hp := slime.hp
	bolt = sky.strike(slime.global_position)
	bolt.set_physics_process(false)
	bolt.advance(1.2)
	_check(slime.hp < hp, "creatures are hit as well")
	state.roofs[_here()] = ["thatch_roof", 0]
	_check(sky.strike(w.player.position) == null, "never through a roof")
	state.roofs.erase(_here())
	w.spawner.despawn_all()
	await process_frame
	sky._next_strike = 0.0
	sky._thunder(0.1)
	_check(sky._next_strike >= 5.0 and w.get_children().any(func(one: Node) -> bool: return one.get_script() == load("res://lightning.gd") and not one._down), "in a storm it comes by itself")
	_make("clear")


func _people() -> void:
	print("People")
	var lines: Array = load("res://favors.gd").data()["lines"]
	var about: Array = lines.filter(func(line: Variant) -> bool: return line is Array and line[1].has("weather"))
	_check(about.size() >= 10 and about.all(func(line: Array) -> bool: return line[1]["weather"].all(func(k: String) -> bool: return k in _kinds.kinds())), "they talk about it")
	_make("storm")
	_check(sky.hides(_here()), "and go in when it storms")
	_make("rain")
	_check(not sky.hides(_here()), "not for a bit of rain")
	_make("clear")


func _creative() -> void:
	print("Creative mode")
	state.creative = true
	w.creative.weather = "sandstorm"
	w.creative.apply()
	_check(sky.at(_here()) == "sandstorm" and sky.kind == "sandstorm", "pick any weather")
	w.creative_menu.set_open(true) if w.creative_menu.has_method("set_open") else null
	w.creative.weather = ""
	w.creative.apply()
	_check(sky.forced == "", "and let it go again")
	state.creative = false


func _night() -> void:
	print("A night's sleep")
	_kinds.enabled = true
	w.clock.set_clock(5, 0.8)
	w.sleeping.pass_night()
	_check(sky.ahead == 0.0 and not w.clock.is_night(), "the weather goes on while you sleep")
	_kinds.enabled = false
