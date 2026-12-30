extends SceneTree
## People, their homes and their day (2.8, D-126).
##   godot --headless --path . -s tests/people_test.gd

const WAYS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var state: Node
var w: Node2D
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failed += 1


func _type(cell: Vector2i) -> String:
	return TileDefs.get_def(w.get_tile(cell))["name"]


func _run() -> void:
	state = root.get_node("GameState")
	SaveSystem.base = "user://test_people_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_people.cfg"
	Totals.path = "user://test_people_totals.json"
	Drops.instant = true
	await _start()
	_data()
	_layouts()
	var made: Dictionary = _placed()
	await _visit(made)
	_day(made)
	_blocked(made)
	_greeting(made)
	_safe(made)
	await _creative()
	await _saving(made)
	await _older()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	quit(mini(failed, 1))


func _start() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.spawner.enabled = false
	w.animals.enabled = false
	w.water_life.enabled = false
	w.clock.running = false
	w.set_process(false)
	w.people.set_process(false)
	w.player.set_physics_process(false)


func _data() -> void:
	print("Who there is")
	var people: Array = load("res://homes.gd").people()["people"]
	var ids: Array = people.map(func(one: Dictionary) -> String: return one["id"])
	_check(ids == ["farmer", "fisher", "smith", "healer", "trader", "explorer", "hermit", "guard"], "eight kinds of people")
	var good := true
	var parts := {}
	var looks := {}
	for one: Dictionary in people:
		good = good and not one["likes"].is_empty() and not load("res://homes.gd").home(one["home"]).is_empty() \
			and CharacterArt.poses()["poses"].has(one["work"]["pose"]) \
			and (not one["work"].has("hold") or ItemDefs.has_item(one["work"]["hold"]))
		for hour in 48:
			parts[load("res://person.gd").part_at(one, hour / 48.0)] = true
		for i in 40:
			var who: Dictionary = load("res://homes.gd").someone(one, func(salt: int) -> int: return WorldGenerator.cell_rand(i, Vector2i(3, 4), salt))
			good = good and who["name"] != "" and who["look"] == CharacterArt.repaired(who["look"])
			looks[str(who["look"])] = true
	_check(good, "each with a home, work, likes and a proper look")
	_check(looks.size() > 150, "they rarely look the same: %d looks in 320" % looks.size())
	_check(["sleep", "morning", "work", "noon", "stroll", "evening"].all(func(part: String) -> bool: return parts.has(part)), "their day has every part")


## Every home, both ways round: can its owner get everywhere?
func _layouts() -> void:
	print("The homes")
	var homes: RefCounted = w.landmarks.homes
	for one: Dictionary in load("res://homes.gd").people()["people"]:
		var bad := []
		var flips := {}
		for i in 8:
			var box := Rect2i(Vector2i.ZERO, homes.size_of(one["home"]))
			var made: Dictionary = homes._make(Vector2i(i, 90), one["id"], one["biomes"].keys()[0], box)
			flips[made["door"]] = true
			var closed := func(cell: Vector2i) -> bool:
				if not box.grow(1).has_point(cell):
					return true
				if not made["places"].has(cell) or cell == made["bed"]:
					return false
				var type: int = WorldData.top(made["places"][cell])
				return not (TileDefs.is_walkable(type) or cell == made["door"])
			var seen := {made["door"]: true}
			var queue: Array[Vector2i] = [made["door"]]
			while not queue.is_empty():
				var at: Vector2i = queue.pop_back()
				for way in WAYS:
					if not seen.has(at + way) and not closed.call(at + way):
						seen[at + way] = true
						queue.append(at + way)
			for spot: Vector2i in made["m"] + made["i"] + [made["bed"]] + (made["w"] if one["id"] != "fisher" else []):
				if not seen.has(spot):
					bad.append(spot)
			if made["m"].is_empty() or made["i"].is_empty() or made["house"].size() < 20 or (made["w"].is_empty() and one["id"] not in ["fisher", "explorer"]):
				bad.append("something is missing")
			if not made["house"].has(made["i"][0]) or made["house"].has(made["m"][0]) or not ItemDefs.has_item(made["roof"]):
				bad.append("inside out")
		_check(bad.is_empty(), "%s: bed, work, table and fire can be reached %s" % [one["id"], "" if bad.is_empty() else str(bad)])


func _placed() -> Dictionary:
	print("Where they live")
	var from: Vector2i = w.world_to_cell(w.player.position) / EndlessGenerator.CHUNK
	for x in [-4, 0, 4]:
		for y in [-4, 0, 4]:
			w.landmarks.plan_region(from + Vector2i(x, y))
	var all: Dictionary = w.landmarks.homes.all
	_check(all.size() >= 4, "%d homes around the start" % all.size())
	var good := true
	var generator: EndlessGenerator = w.map.generator
	for made: Dictionary in all.values():
		var box: Rect2i = made["box"]
		good = good and generator.heights.is_level(box)
		for x in range(box.position.x, box.end.x):
			for y in range(box.position.y, box.end.y):
				var type: int = w.landmarks._cleared.get(Vector2i(x, y), generator.tile_at(Vector2i(x, y)))
				good = good and TileDefs.is_walkable(type) and not TileDefs.get_def(type).has("hazard")
		for site: Dictionary in w.landmarks.sites:
			good = good and (site["cell"] == made["door"] or not box.has_point(site["cell"]))
	_check(good, "on level, dry ground that nothing else stands on")
	_check(state.homes.size() == all.size(), "every home is remembered as built")
	var again: Dictionary = all.values()[0]
	_check(w.landmarks.homes._make(again["area"], again["person"], again["biome"], again["box"]).hash() == again.hash(), "the seed always makes the same home")
	for made: Dictionary in all.values():
		if not made["w"].is_empty() and made["person"] not in ["guard", "explorer"]:
			return made
	return again


func _go(cell: Vector2i) -> void:
	w.player.position = w.cell_to_world(cell)
	w.map.update(cell)
	for i in 4:
		await process_frame


func _visit(made: Dictionary) -> void:
	print("Coming near")
	w.clock.set_clock(2, 0.4)
	w.people.look_around(true)
	await _go(made["door"] + Vector2i.DOWN)
	w.people.look_around()
	_check(_of(made) == null or w.people._sheets.size() > 0, "their picture is made beside the game")
	w.people.look_around(true)
	w.people.look_around(true)
	var one: Node2D = _of(made)
	_check(one != null and w.people.all().filter(func(p: Node2D) -> bool: return p.home == made).size() == 1, "%s, the %s, is there once" % [made["name"], made["person"]])
	one.set_physics_process(false)
	_check(w.get_tile(made["bed"]) == w.T.BED and _type(made["door"]).ends_with("DOOR") and state.roofs.has(made["bed"]), "with a bed, a door and a roof")


func _of(made: Dictionary) -> Node2D:
	for one: Node2D in w.people.all():
		if one.home == made:
			return one
	return null


## Lets time pass for one of them, up to `seconds` or until they have arrived.
func _wait(one: Node2D, seconds: float) -> void:
	for i in int(seconds * 10):
		one._physics_process(0.1)
		if one._path.is_empty() and i > 2:
			return


func _day(made: Dictionary) -> void:
	print("A day of %s" % made["name"])
	var one: Node2D = _of(made)
	one._late = 0.0
	var spots := {0.4: made["w"], 0.5: made["m"], 0.6: made["w"], 0.82: made["i"], 0.95: [made["bed"]], 0.1: [made["bed"]], 0.27: made["m"]}
	for time: float in spots:
		w.clock.set_clock(2, time)
		_wait(one, 60.0)
		var at: Vector2i = one._goal
		_check(at in spots[time] and one._path.is_empty(), "%s: %s" % [w.clock.clock_text(), one.part])
		_check(one.asleep == (one.part == "sleep") and (one.asleep or w.world_to_cell(one.position) == at), "  is really there%s" % (", asleep" if one.asleep else ""))
	w.clock.set_clock(2, 0.75)
	var stuck := 0
	var last: Vector2 = one.position
	var walked := 0.0
	for i in 1500:
		one._physics_process(0.1)
		walked += one.position.distance_to(last)
		last = one.position
		stuck += int(not w.is_walkable(one.position))
	_check(walked > 100.0 and stuck == 0, "strolls about (%d px) and never through a wall" % walked)
	w.clock.set_clock(2, 0.95)
	one.place_now()
	_check(one.asleep, "coming at night, you find them in bed")
	w.clock.set_clock(2, 0.5)
	one.place_now()
	_check(not one.asleep and w.world_to_cell(one.position) in made["m"], "and at noon at the fire")


## You build round them: they wait, and go on when the way is free.
func _blocked(made: Dictionary) -> void:
	print("In the way")
	var one: Node2D = _of(made)
	w.clock.set_clock(2, 0.5)
	one.place_now()
	var here: Vector2i = w.world_to_cell(one.position)
	var put := []
	for x in range(-1, 2):
		for y in range(-1, 2):
			var cell := here + Vector2i(x, y)
			if (x != 0 or y != 0) and w.is_open(cell):
				put.append([cell, w.get_tile(cell)])
				w.set_tile(cell, TileDefs.id_of("WALL"))
	w.clock.set_clock(2, 0.6)
	for i in 100:
		one._physics_process(0.1)
	_check(w.world_to_cell(one.position) == here, "walled in, they stay put")
	for row: Array in put:
		w.set_tile(row[0], row[1])
	var from := one.position
	for i in 300:
		one._physics_process(0.1)
	_check(one.position != from, "and go on when the way is free")


func _greeting(made: Dictionary) -> void:
	print("Hello")
	var one: Node2D = _of(made)
	w.clock.set_clock(2, 0.5)
	one.place_now()
	w.player.position = one.position + Vector2(0, 16)
	w.controls.mouse_aim = false
	_check(w.people.greet(w.world_to_cell(one.position)), "you can say hello")
	_check(w.talk_menu.is_open and w.talk_menu.one == one and one._hail > 0.0 and made["name"] in w.talk_menu._words.text, w.talk_menu._words.text)
	w.talk_menu.set_open(false)
	_check(not w.people.greet(w.world_to_cell(one.position) + Vector2i(5, 5)), "but not to thin air")
	one.hurt(50, Vector2.RIGHT)
	_check(one.hp > 0 and not w.creatures().has(one), "nobody can hurt them")


func _safe(made: Dictionary) -> void:
	print("What is theirs")
	state.creative = false
	var homes: RefCounted = w.landmarks.homes
	var door: Vector2i = made["door"]
	for i in 30:
		w.building.strike(door)
		w.building.strike(made["bed"])
	_check(_type(door).ends_with("DOOR") and w.get_tile(made["bed"]) == w.T.BED, "you can't break their things")
	_check(not w.siege.is_weak(door), "and creatures leave the house alone")
	var chest: Vector2i = Vector2i.MAX
	for cell: Vector2i in made["places"]:
		if TileDefs.get_def(WorldData.top(made["places"][cell])).has("holds"):
			chest = cell
	w.hud._toast.text = ""
	_check(chest != Vector2i.MAX and w.building.interact(chest) and made["name"] in w.hud._toast.text, "their chest stays shut")
	_check(w.building.interact(made["bed"]) and made["name"] in w.hud._toast.text, "and you can't sleep in their bed")
	var inside: Vector2i = made["i"][0]
	_check(w.building.why_not("granite_floor", inside) == homes.THEIRS, "you can't lay your own floor in it")
	_check(w.roofs.plan_over("slate_roof", inside).why == homes.THEIRS and w.storeys.plan(inside, "granite").why == homes.THEIRS and w.storeys.cellars.plan(inside, "granite").why == homes.THEIRS, "nor build on it, nor dig under it")
	state.bed = Vector2i(5, 5)
	w.building._choose_other_bed()
	_check(state.bed == state.NO_BED, "and you never wake up in it")
	state.creative = true
	_check(not homes.forbids(door), "in creative mode you may")
	state.creative = false
	_check(homes.owner_of(door + Vector2i(40, 40)).is_empty(), "nothing else belongs to them")


func _creative() -> void:
	print("Creative mode")
	state.creative = true
	var names: Array = load("res://creative_menu.gd").creatures(w).map(func(row: Array) -> String: return row[0])
	var good := true
	for one: Dictionary in load("res://homes.gd").people()["people"]:
		good = good and names.has(one["id"]) and w.creative.sites().has(one["id"] + "'s home") \
			and load("res://creative_pictures.gd").creature(one["id"]) != null and load("res://creative_pictures.gd").site(one["id"] + "'s home") != null
	_check(good, "all eight and their homes are in the panel, with pictures")
	var before: int = w.people.all().size()
	_check(w.creative.spawn("healer") and w.people.all().size() > before, "you can add one")
	w.creative.clear_enemies()
	await process_frame
	state.creative = false


func _saving(made: Dictionary) -> void:
	print("Saving")
	var gone: Vector2i = Vector2i.MAX
	for cell: Vector2i in made["places"]:   # something you took away in creative mode stays away
		if w.get_tile(cell) == w.T.CAMPFIRE:
			gone = cell
	state.creative = true
	if gone != Vector2i.MAX:
		state.places.erase(gone)
	state.creative = false
	var places: int = state.places.size()
	var homes: Dictionary = state.homes.duplicate()
	_check(w._saver.save(), "saved")
	await _end()
	state.new_run()
	_check(state.homes.is_empty(), "a new game starts without them")
	var error: String = state.load_game()
	_check(error == "" and state.homes == homes and state.places.size() == places, "the save knows the homes %s" % error)
	state.pending_load = true
	await _start()
	w.landmarks.plan_region(made["door"] / EndlessGenerator.CHUNK)
	await _go(made["door"] + Vector2i.DOWN)
	var again: Dictionary = w.landmarks.homes.all.get(made["area"], {})
	_check(again.get("name", "") == made["name"] and again["box"] == made["box"], "%s still lives there" % made["name"])
	_check(_type(made["door"]).ends_with("DOOR") and (gone == Vector2i.MAX or w.get_tile(gone) != w.T.CAMPFIRE), "and what you took away stays away")
	w.people.look_around(true)
	_check(w.people.all().filter(func(p: Node2D) -> bool: return p.home["area"] == made["area"]).size() == 1, "once")
	await _end()


func _end() -> void:
	w.queue_free()
	for i in 3:
		await process_frame


func _older() -> void:
	print("Older worlds")
	SaveSystem.delete()
	SaveSystem.new_gen = 13
	state.new_run()
	await _start()
	_check(state.world_gen == 13 and w.landmarks.homes.all.is_empty() and state.homes.is_empty(), "nobody lives in a world from before")
	await _end()
	SaveSystem.new_gen = SaveSystem.WORLD_GEN
