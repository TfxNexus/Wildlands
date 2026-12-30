extends SceneTree
## Places on the surface (2.8, D-130): the data and pictures, where they are, that you can walk up
## to them, what each is for, guards, the merchant who comes and goes, the dock, and older worlds.
## Run: godot --headless --path . -s tests/surface_places_test.gd

const RINGS := 4

var w: Node2D
var state: Node
var places: RefCounted
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  ok   " + what if ok else "  FAIL " + what)
	failures += 0 if ok else 1


func _fresh(gen: int = SaveSystem.WORLD_GEN) -> void:
	if w != null:
		w.queue_free()
		await process_frame
	state.new_run()
	SaveSystem.new_gen = gen
	state.world_gen = gen
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	w.spawner.enabled = false
	w.animals.enabled = false
	w.clock.running = false
	w.clock.set_clock(2, 0.45)
	w.survival.set_process(false)
	places = w.landmarks.places


func _of(id: String) -> Array:
	return w.landmarks.sites.filter(func(s: Dictionary) -> bool: return s["type"] == id and s.has("place"))


## The first one, looked for if none is known yet.
func _one(id: String) -> Dictionary:
	if _of(id).is_empty():
		w.creative.find_site(id)
	return {} if _of(id).is_empty() else _of(id)[0]


func _go(cell: Vector2i) -> void:
	w.player.position = w.cell_to_world(cell)
	for i in 30:
		w.map.update(cell)
	await process_frame


func _run() -> void:
	SaveSystem.base = "user://test_surface_places"
	SaveSystem.use_slot(1)
	Totals.path = "user://test_surface_places_totals.json"
	GameSettings.path = "user://test_surface_places.cfg"
	state = root.get_node("GameState")
	await _fresh()
	_data()
	_where()
	await _uses()
	await _guards()
	await _merchant()
	_dock()
	await _go(w.landmarks.sites[0]["cell"])
	await _saved()
	SaveSystem.new_gen = SaveSystem.WORLD_GEN
	SaveSystem.delete()
	print("RESULT: " + ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(failures)


func _data() -> void:
	var all: Array = places.all()
	_check(all.size() >= 20, "%d places" % all.size())
	var sheet: Texture2D = load("res://assets/art/surface_places.png")
	var good := true
	var tables: Dictionary = DropTables.tables()
	for def: Dictionary in all:
		for one: Array in def["things"]:
			var info: Dictionary = places.thing(one[0])
			var at: Array = info["at"]
			if not Rect2(Vector2.ZERO, sheet.get_size()).encloses(Rect2(at[0], at[1], at[2] * info["frames"], at[3])) \
					or one[1] < 0 or one[1] > def["size"][0] or one[2] < 0 or one[2] > def["size"][1]:
				good = false
				print("    ", def["id"], " ", one)
		if def.has("loot") and not tables.has(def["loot"]):
			good = false
			print("    no loot for ", def["id"])
		if def["use"] in ["search", "bless", "brew"] and not def.has("empty") or not def.has("found") or not def.has("say"):
			good = false
			print("    no words for ", def["id"])
		for land: String in def["lands"]:
			good = good and w.landmarks.FLOOR.has(land)
	_check(good, "things, loot and words are all there")
	var unknown := []
	for named: String in tables:
		if named.begins_with("place_") or named == "bandit":
			for entry: Dictionary in tables[named]:
				if not ItemDefs.order().has(entry["item"]):
					unknown.append(entry["item"])
	_check(unknown.is_empty(), "loot is made of real items %s" % [unknown])
	var twice: Array = w.creative.sites()
	_check(twice.all(func(id: String) -> bool: return twice.count(id) == 1), "every place has a name of its own")


func _where() -> void:
	var from := Time.get_ticks_msec()
	var slowest := 0
	for x in range(-RINGS, RINGS + 1):
		for y in range(-RINGS, RINGS + 1):
			var t := Time.get_ticks_msec()
			w.landmarks.plan_home(Vector2i(x, y))
			slowest = maxi(slowest, Time.get_ticks_msec() - t)
	print("  %d ms for all areas, %d at most" % [Time.get_ticks_msec() - from, slowest])
	var found: Array = w.landmarks.sites.filter(func(s: Dictionary) -> bool: return s.has("place"))
	var kinds := {}
	for s: Dictionary in found:
		kinds[s["type"]] = kinds.get(s["type"], 0) + 1
	print("  ", found.size(), " in ", (RINGS * 2 + 1) ** 2, " areas: ", kinds)
	_check(found.size() > 30 and kinds.size() >= 14, "many places of many kinds")
	var good := true
	var walk := true
	for s: Dictionary in found:
		var box: Rect2i = s["box"]
		var level: int = w.map.generator.heights.at(box.position)
		for x in range(box.position.x, box.end.x):
			for y in range(box.position.y, box.end.y):
				var cell := Vector2i(x, y)
				var type: int = w.landmarks._cleared.get(cell, w.map.generator.tile_at(cell))
				if w.map.generator.heights.at(cell) != level or type == w.T.WATER or not TileDefs.is_walkable(type):
					good = false
					print("    ", s["type"], " ", cell, " ", TileDefs.get_def(type)["name"])
		for other: Dictionary in found:
			if not is_same(other, s) and (other["box"] as Rect2i).intersects(box):
				good = false
				print("    ", s["type"], " on ", other["type"])
		for made: Dictionary in w.landmarks.homes.all.values():
			if made["box"] != box and (made["box"] as Rect2i).intersects(box):
				good = false
				print("    ", s["type"], " in a home")
		# you can walk to what you use, to the chest and to where guards stand
		var ends: Array = [] if w.landmarks._blocked.find_key(w.landmarks.sites.find(s)) == null else [s["cell"]]
		ends.append_array(s["guards"])
		if not s["chest"].is_empty():
			ends.append(s["chest"]["cell"])
		var seen := {box.position - Vector2i.ONE: true}
		var queue: Array = seen.keys()
		while not queue.is_empty():
			var cell: Vector2i = queue.pop_back()
			for way: Vector2i in w.DIRS4:
				if not seen.has(cell + way) and box.grow(1).has_point(cell + way):
					seen[cell + way] = true
					if not w.landmarks.blocks(cell + way):
						queue.append(cell + way)
		for end: Vector2i in ends:
			if not seen.has(end):
				walk = false
				print("    can't get to ", s["type"], " ", end)
		for guard: Vector2i in s["guards"]:
			walk = walk and not w.landmarks.blocks(guard)
	_check(good, "all on dry, level ground of their own")
	_check(walk, "and you can walk up to them")
	var same := 0
	for s: Dictionary in found:
		for other: Dictionary in found:
			var apart: Vector2i = (s["area"] - other["area"]).abs()
			same += int(s["type"] == other["type"] and apart.x + apart.y == 1)
	_check(same <= found.size() / 8, "neighbours are different (%d the same)" % (same / 2))


func _uses() -> void:
	for id: String in ["windmill", "shrine", "witch's hut", "watchtower", "standing stones", "old workshop", "hot spring", "igloo"]:
		var s := _one(id)
		if s.is_empty():
			_check(false, "found " + id)
			continue
		await _go(s["cell"] + Vector2i(0, 1))
		places.update(1.0)
		_check(places._parts.has(s["cell"]) and places._parts[s["cell"]].size() == s["place"]["things"].size(), id + ": its pictures")
		match String(s["place"]["use"]):
			"search":
				var before: int = w.inventory.count("berries") + w.loot.count() if w.get("loot") and w.loot.has_method("count") else -1
				_check(places.is_usable(s) and w.landmarks.interact(s["cell"]) and not places.is_usable(s), "search it once %d" % before)
				w.clock.set_clock(2 + int(Balance.num("old_places", "refill_days")), 0.45)
				_check(places.is_usable(s), "and again after many days")
				w.clock.set_clock(2, 0.45)
			"bless":
				w.stats.health = 30.0
				w.landmarks.interact(s["cell"])
				var after: float = w.stats.health
				_check(after > 60.0 and w.stats.rested > 0.0, "a blessing heals")
				w.landmarks.interact(s["cell"])
				_check(w.stats.health == after, "once a day")
			"brew":
				w.stats.poison = 9.0
				w.landmarks.interact(s["cell"])
				_check(w.stats.poison == 0.0, "the brew cures poison")
			"view":
				var far: Vector2i = s["cell"] + Vector2i(60, 0)
				var known: bool = w.minimap.is_explored(far)
				var t := Time.get_ticks_msec()
				w.landmarks.interact(s["cell"])
				var most := 0
				for i in 3000:
					if places._view.is_empty():
						break
					var from := Time.get_ticks_msec()
					places.update(0.01)
					most = maxi(most, Time.get_ticks_msec() - from)
				print("  %d ms for the view, %d in a frame" % [Time.get_ticks_msec() - t, most])
				_check(not known and w.minimap.is_explored(far), "the view goes on the map")
			"mark":
				var t := Time.get_ticks_msec()
				var points: int = state.waypoints.size()
				w.landmarks.interact(s["cell"])
				print("  %d ms for the signs" % (Time.get_ticks_msec() - t))
				_check(state.waypoints.size() == points + 1, "the stones show another place")
				state.waypoints.clear()
			"work":
				_check(w.survival.near_furnace() and w.survival.near_anvil(), "a forge and an anvil")
				await _go(s["cell"] + Vector2i(0, 20))
				_check(not w.survival.near_furnace(), "only there")
			"warm":
				w.clock.set_clock(2, 0.0)
				_check(w.survival.ambient() >= float(Balance.section("temperature")["comfort"]), "warm at night")
				w.clock.set_clock(2, 0.45)
	var camp := _one("totem poles")
	if not camp.is_empty():
		await _go(camp["cell"] + Vector2i(0, 2))
		var fire: Sprite2D = places._parts[camp["cell"]].filter(func(p: Array) -> bool: return p[1] == "campfire")[0][0]
		_check(w.in_safe_zone(fire.position + Vector2(0, 14)), "a fire of theirs warms you")


func _guards() -> void:
	var s := _one("bandit camp")
	if s.is_empty():
		_check(false, "found bandits")
		return
	w.animals.enabled = true
	await _go(s["box"].position + Vector2i(-8, 4))
	places.update(1.0)
	var bandits: Callable = func() -> int: return w.animals.animals().filter(func(a: Animal) -> bool: return a.def["id"] == "bandit").size()
	_check(bandits.call() == s["guards"].size(), "%d bandits" % bandits.call())
	_check(not w.in_safe_zone(places._parts[s["cell"]][3][0].position), "their fire doesn't protect you")
	_check(w.landmarks.interact(s["chest"]["cell"]) and w.landmarks.old.days_left(s["chest"]) > 0, "their chest opens")
	for a: Animal in w.animals.animals():
		a.queue_free()
	await process_frame
	places._awake.clear()
	places.update(1.0)
	_check(bandits.call() == 0, "and then nobody guards it")
	w.animals.enabled = false


func _merchant() -> void:
	var s := _one("travelling merchant")
	if s.is_empty():
		_check(false, "found a merchant")
		return
	var days := 0
	for day in range(1, 13):
		w.clock.set_clock(day, 0.45)
		days += int(places._is_market_day(s["area"]))
	_check(days == 8, "there on 8 of 12 days (%d)" % days)
	for here: bool in [true, false, true]:
		for day in range(1, 8):
			w.clock.set_clock(day, 0.45)
			if places._is_market_day(s["area"]) == here:
				break
		await _go(s["cell"] + Vector2i(60, 0))
		places.update(1.0)
		await _go(s["box"].position + Vector2i(6, 8))
		w.people.look_around(true)
		var who: Array = w.people.all().filter(func(p: Object) -> bool: return p.home.get("area") == s["key"])
		_check(who.size() == int(here) and w.landmarks.blocks(s["cell"]) == here, "the wagon and its merchant are %s" % ("there" if here else "gone"))
		if here and not who.is_empty():
			_check(who[0].def["id"] == "trader" and w.is_open(w.world_to_cell(who[0].position)), "ready to trade")


func _dock() -> void:
	var s := _one("fishing dock")
	if s.is_empty():
		_check(false, "found a dock")
		return
	var boards := []
	for cell in load("res://build_tools.gd").filled((s["box"] as Rect2i).grow(6)):
		if TileDefs.get_def(w.landmarks._cleared.get(cell, 0)).has("span"):
			boards.append(cell)
	_check(boards.size() >= 4, "a dock of %d boards over the water" % boards.size())


func _saved() -> void:
	state.opened_chests[Vector2i(3, 3)] = 5
	SaveSystem.new_gen = 16
	await _fresh(16)
	for x in range(-2, 3):
		for y in range(-2, 3):
			w.landmarks.plan_home(Vector2i(x, y))
	_check(w.landmarks.sites.all(func(s: Dictionary) -> bool: return not s.has("place")), "older worlds stay as they were")
