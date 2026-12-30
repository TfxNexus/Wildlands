extends SceneTree
## Talk, trade, gifts and requests (2.8, D-127).
##   godot --headless --path . -s tests/favors_test.gd

var state: Node
var w: Node2D
var favors: Node
var one: Node2D
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failed += 1


func _run() -> void:
	state = root.get_node("GameState")
	SaveSystem.base = "user://test_favors_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_favors.cfg"
	Totals.path = "user://test_favors_totals.json"
	Drops.instant = true
	_data()
	await _start()
	await _meet()
	_talk()
	_trade()
	_gifts()
	for kind: String in ["bring", "defeat", "build", "find"]:
		await _request(kind)
	await _escort()
	await _window()
	await _saving()
	_guests()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	quit(mini(failed, 1))


func _start() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	favors = w.favors
	w.spawner.enabled = false
	w.animals.enabled = false
	w.water_life.enabled = false
	w.clock.running = false
	w.set_process(false)
	w.people.set_process(false)
	w.player.set_physics_process(false)


func _data() -> void:
	print("What is written down")
	var F: GDScript = load("res://favors.gd")
	var all: Dictionary = F.data()
	var bad := []
	var kinds := {}
	for id: String in all["worth"]:
		if not ItemDefs.has_item(id) or ItemDefs.max_stack(id) > 0 or int(all["worth"][id]) < 1:
			bad.append(id)
	var people: Array = load("res://homes.gd").people()["people"]
	for who: Dictionary in people:
		var kind: Dictionary = all["people"].get(who["id"], {})
		if kind.is_empty() or not "{name}" in kind["first"] or kind["lines"].size() < 4 or kind["requests"].size() < 4:
			bad.append(who["id"])
			continue
		for id: String in kind["loves"] + kind["wants"]:
			if F.worth(id) <= 0:
				bad.append(id)
		for what: Dictionary in kind["requests"]:
			kinds[what["kind"]] = true
			var fine: bool = what["ask"] != "" and what["thanks"] != "" and what["memory"] != "" and what["reward"].all(func(row: Array) -> bool: return F.worth(row[0]) > 0)
			fine = fine and (not what.has("amount") or str(int(what["amount"])) in what["ask"])
			match what["kind"]:
				"bring": fine = fine and F.worth(what["item"]) > 0
				"defeat": fine = fine and (what["what"] == "slime" or ResourceLoader.exists("res://assets/art/creatures/%s.png" % what["what"]))
				"build": fine = fine and TileDefs.has_name(what["piece"])
				"find": fine = fine and ItemDefs.has_item(what["thing"]) and "{place}" in what["ask"]
				"escort": fine = fine and "{place}" in what["ask"]
			if not fine:
				bad.append([who["id"], what["ask"]])
	_check(all["people"].size() == people.size() and bad.is_empty(), "eight people with lines, goods and requests %s" % ("" if bad.is_empty() else str(bad)))
	_check(kinds.size() == 5, "bring, build, defeat, find and escort")


func _go(at: Vector2) -> void:
	w.player.position = at
	w.map.update(w.world_to_cell(at))
	await process_frame


func _meet() -> void:
	var chunk: Vector2i = w.world_to_cell(w.player.position) / EndlessGenerator.CHUNK
	for x in [-4, 0, 4]:
		for y in [-4, 0, 4]:
			w.landmarks.plan_region(chunk + Vector2i(x, y))
	for made: Dictionary in w.landmarks.homes.all.values():
		if not made["m"].is_empty():
			w.clock.set_clock(4, 0.5)
			await _go(w.cell_to_world(made["door"] + Vector2i.DOWN))
			w.people.look_around(true)
			w.people.look_around(true)
			for p: Node2D in w.people.all():
				if p.home == made:
					one = p
			if one != null:
				break
	one.set_physics_process(false)
	one.place_now()
	await _go(one.position + Vector2(0, 14))


func _talk() -> void:
	print("Talk")
	var first: String = favors.say(one)
	_check(one.called in first and favors.notes(one)["met"], first)
	var said := {}
	for i in 30:
		said[favors.say(one)] = true
	_check(said.size() >= 4 and not said.has(first), "then %d other lines" % said.size())
	_check(int(favors.notes(one)["points"]) == 2, "talking counts once a day")
	w.clock.set_clock(5, 0.5)
	favors.say(one)
	_check(int(favors.notes(one)["points"]) == 4, "and again tomorrow")


func _empty() -> void:
	for id: String in w.inventory.all():
		w.inventory.remove(id, w.inventory.count(id))


func _trade() -> void:
	print("Trade")
	var F: GDScript = load("res://favors.gd")
	var bad := []
	var seen := {}
	for def: Dictionary in load("res://homes.gd").people()["people"]:   # everybody, for many days
		for biome: String in def["biomes"]:
			var other := {"area": Vector2i(def["id"].length(), biome.length()), "biome": biome, "door": Vector2i.ZERO}
			var was_def: Dictionary = one.def
			var was_home: Dictionary = one.home
			one.def = def
			one.home = other
			for day in range(1, 90, 3):
				w.clock.day = day
				for hearts: int in [0, 5]:
					favors.notes(one)["points"] = hearts * F.HEART
					var list: Array = favors.offers(one)
					if list.size() != F.GOODS + int(hearts == 5):
						bad.append("size")
					for offer: Dictionary in list:
						seen[offer["get"][0]] = true
						if F.worth(offer["give"][0]) * offer["give"][1] <= F.worth(offer["get"][0]) * offer["get"][1] or offer["give"][0] == offer["get"][0] or offer["give"][1] > F.MOST:
							bad.append(offer)
			state.people.erase(other["area"])
			one.def = was_def
			one.home = was_home
	_check(bad.is_empty() and seen.size() > 30, "%d goods, never for less than they are worth %s" % [seen.size(), "" if bad.is_empty() else str(bad.slice(0, 3))])
	w.clock.day = 6
	var before: Array = favors.offers(one)
	w.clock.day = 7
	_check(before.hash() == favors.offers(one).hash(), "the same goods the next day")
	w.clock.day = 9
	_check(before.hash() != favors.offers(one).hash(), "others after three days")
	_empty()
	var offer: Dictionary = favors.offers(one)[0]
	_check(not favors.swap(one, 0) and favors.why_not(offer) != "", "nothing for nothing")
	w.inventory.add(offer["give"][0], offer["give"][1] * 4)
	_check(favors.swap(one, 0) and w.inventory.count(offer["get"][0]) == offer["get"][1] and w.inventory.count(offer["give"][0]) == offer["give"][1] * 3, "a swap moves both")
	_check(favors.swap(one, 0) and favors.swap(one, 0) and not favors.swap(one, 0), "three times, then it's sold out")
	var price: int = 0
	for row: Dictionary in favors.offers(one):
		price += row["give"][1]
	favors.notes(one)["points"] = 100
	var cheaper: int = 0
	for row: Dictionary in favors.offers(one).slice(0, 4):
		cheaper += row["give"][1]
	_check(cheaper <= price and favors.offers(one).size() == 5, "friends pay less and see one more")
	favors.notes(one)["points"] = 4


func _gifts() -> void:
	print("Gifts")
	_empty()
	var F: GDScript = load("res://favors.gd")
	var love: String = F.of_kind(one.def["id"])["loves"][0]
	w.inventory.add(love, 3)
	w.inventory.add("hammer", 1)
	_check(favors.give(one, "hammer") == "" and w.inventory.count("hammer") == 1, "nobody takes your tools")
	var said: String = favors.give(one, love)
	_check("favourite" in said and w.inventory.count(love) == 2 and int(favors.notes(one)["points"]) == 16, said)
	_check(favors.give(one, love) == "" and w.inventory.count(love) == 2, "one a day")


## Makes them ask for something of this kind.
func _ask(kind: String) -> Dictionary:
	for def: Dictionary in load("res://homes.gd").people()["people"]:
		var list: Array = load("res://favors.gd").of_kind(def["id"])["requests"]
		for i in list.size():
			if list[i]["kind"] == kind:
				one.def = def
				var made := {"index": i, "accepted": false, "who": one.called, "person": def["id"], "have": 0}
				if kind in ["find", "escort"]:
					var spot: Dictionary = favors._spot_for(one, 0)
					_check(not spot.is_empty(), "there is a place to go: %s" % spot.get("place", ""))
					made["place"] = spot["place"]
					made["spot"] = spot["spot"]
				favors.notes(one)["request"] = made
				return list[i]
	return {}


func _request(kind: String) -> void:
	print("Request: " + kind)
	_empty()
	var home_def: Dictionary = one.def
	var what := _ask(kind)
	var points: int = favors.notes(one)["points"]
	var marks: int = state.waypoints.size()
	_check(favors.finish(one) == "" and not favors.is_done(one), "not before you said yes")
	favors.accept(one)
	_check(favors.active().size() == 1 and state.waypoints.size() == marks + 1 and w.hud._asked.size() == 1, "on the map and on the screen: %s" % ", ".join(w.hud._asked))
	_check(not favors.is_done(one), "not done yet")
	match kind:
		"bring":
			w.inventory.add(what["item"], int(what["amount"]) + 1)
		"defeat":
			for i in int(what["amount"]):
				var beaten: Node2D = w.animals.spawn_at(w.world_to_cell(w.player.position) + Vector2i(0, 1), what["what"]) if what["what"] != "slime" else w.spawner.spawn_at(w.world_to_cell(w.player.position) + Vector2i(0, 1), false, false)
				if beaten == null:
					for cell: Vector2i in _around(w.world_to_cell(w.player.position)):
						beaten = w.animals.spawn_at(cell, what["what"])
						if beaten != null:
							break
				beaten.hurt(9999)
				beaten.hurt(9999)
			_check(int(favors.request(one)["have"]) == int(what["amount"]), "each one counts once")
		"build":
			for i in int(what.get("amount", 1)):
				for cell: Vector2i in _around(one.home["door"]):
					if w.is_open(cell) and w.landmarks.homes.owner_of(cell).is_empty() and not state.places.has(cell):
						w.set_tile(cell, TileDefs.id_of(what["piece"]))
						break
		"find":
			var spot: Vector2i = favors._cell(favors.request(one)["spot"])
			await _go(w.cell_to_world(spot) + Vector2(0, 40))
			favors.tend()
			_check(w.is_open(spot) and favors._lost.size() == 1, "it lies there, on open ground")
			w.player.position = w.cell_to_world(spot)
			favors.tend()
			_check(favors._lost.is_empty() and int(favors.request(one)["have"]) == 1, "you pick it up")
			await _go(one.position + Vector2(0, 14))
	_check(favors.is_done(one), "done: %s" % str(favors.progress(one, favors.request(one))))
	w.clock.day += 1
	var said: String = favors.finish(one)
	_check(said == what["thanks"] and what["reward"].all(func(row: Array) -> bool: return w.inventory.count(row[0]) >= int(row[1])), said)
	_check(kind != "bring" or w.inventory.count(what["item"]) == 1, "they keep what you brought")
	_check(int(favors.notes(one)["points"]) > points and favors.active().is_empty() and state.waypoints.size() == marks, "they like you more, and the star is gone")
	_check(favors.request(one).is_empty(), "nothing more today")
	var remembered := false
	for i in 30:
		remembered = remembered or favors.say(one) == what["memory"]
	_check(remembered, "they remember: %s" % what["memory"])
	favors.notes(one)["helped"] = []
	w.clock.day += 1
	one.def = home_def
	_check(not favors.request(one).is_empty(), "tomorrow there is something else")


func _around(middle: Vector2i) -> Array:
	var out := []
	for reach in range(1, 8):
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				if maxi(absi(x), absi(y)) == reach:
					out.append(middle + Vector2i(x, y))
	return out


func _escort() -> void:
	print("Request: escort")
	var home_def: Dictionary = one.def
	var what := _ask("escort")
	favors.accept(one)
	_check(one.following, "they come with you")
	var to: Vector2 = w.cell_to_world(favors._cell(favors.request(one)["spot"]))
	var from: Vector2 = one.position
	var way := (to - from).normalized()
	var walls := 0
	var far := 0.0
	var steps := int(from.distance_to(to) / 8.0)
	for i in steps:   # you, on the way; they must keep up
		w.player.position = from + way * minf(i * 8.0, from.distance_to(to))
		if i % 10 == 0:
			w.map.update(w.world_to_cell(w.player.position))
		for k in 1:
			one._physics_process(0.08)
		walls += int(not w.is_walkable(one.position))
		far = maxf(far, one.position.distance_to(w.player.position))
		if i % 20 == 0:
			w.people.look_around(true)
	_check(walls == 0, "never through a wall or into the water")
	_check(far < 460.0, "never far behind (%d px)" % far)
	_check(w.people.all().has(one), "they don't vanish on the way")
	await _go(to)
	for i in 120:
		one._physics_process(0.1)
	w.people.look_around(true)
	_check(not one.following and one.away and favors.active().is_empty() and int(favors.notes(one)["points"]) > 0, "there: %s" % w.hud._toast.text)
	_check(what["thanks"] in w.hud._toast.text, "and they thank you at once")
	var home: Dictionary = one.home
	await _go(w.cell_to_world(home["door"] + Vector2i.DOWN))
	w.people.look_around(true)
	await process_frame
	w.people.look_around(true)
	var back: Array = w.people.all().filter(func(p: Node2D) -> bool: return p.home == home)
	_check(back.size() == 1 and back[0].position.distance_to(w.cell_to_world(home["door"])) < 200.0, "when you come home, so did they")
	one = back[0]
	one.set_physics_process(false)
	one.def = home_def
	favors.notes(one)["helped"] = []


func _window() -> void:
	print("The window")
	var menu: CanvasLayer = w.talk_menu
	w.clock.set_clock(w.clock.day + 1, 0.5)
	one.place_now()
	await _go(one.position + Vector2(0, 14))
	w.controls.mouse_aim = false
	one.greet()
	_check(menu.is_open and w.player.locked, "right click opens it, and you stand still")
	for i in 3:
		menu.show_page(i)
		await process_frame
		var size: Vector2 = menu._root.get_child(1).get_child(0).size
		_check(size.x <= 480.0 and size.y <= 270.0, "%s fits a small screen (%d x %d)" % [menu.PAGES[i], size.x, size.y])
	one.set_physics_process(true)
	var at: Vector2 = one.position
	w.clock.set_clock(w.clock.day, 0.6)
	for i in 30:
		one._physics_process(0.1)
	_check(one.position == at, "they stay while you talk")
	menu.show_page(menu.REQUEST)
	menu._on_accept()
	menu._on_decline()
	_check(favors.active().is_empty(), "you may say no")
	w.player.position += Vector2(100, 0)
	menu._process(0.1)
	_check(not menu.is_open and not w.player.locked, "walking away ends it")
	w.player.position -= Vector2(100, 0)
	one.greet()
	w.bag._close_other_screen()
	_check(not menu.is_open, "E closes it")
	state.creative = true
	favors.notes(one)["points"] = 5
	w.creative.to_people("more_hearts")
	w.creative.to_people("new_stock")
	w.creative.to_people("new_request")
	_check(favors.hearts(one) >= 1 and not favors.request(one).is_empty(), "the buttons of creative mode")
	state.creative = false


func _saving() -> void:
	print("Saving")
	var home: Dictionary = one.home
	var kept_def: Dictionary = one.def
	_ask("find")
	favors.accept(one)
	one.def = kept_def
	favors.notes(one)["helped"] = [0]
	var known: Dictionary = favors.notes(one).duplicate(true)
	_check(w._saver.save(), "saved")
	w.queue_free()
	for i in 3:
		await process_frame
	_check(state.load_game() == "" and _plain(state.people[home["area"]]) == _plain(known), "they remember all of it")
	state.pending_load = true
	await _start()
	_check(favors.active().size() == 1, "and what you promised")
	favors.tell()
	_check(w.hud._asked.size() == 1, ", ".join(w.hud._asked))
	var asked: Dictionary = state.people[home["area"]]["request"]
	var F: GDScript = load("res://favors.gd")
	for i in F.of_kind("healer")["requests"].size():
		if F.of_kind("healer")["requests"][i]["kind"] == "escort":
			asked["index"] = i
	asked["person"] = "healer"
	asked["walks"] = true
	w.people.look_around(true)
	var with_you: Array = w.people.all().filter(func(p: Node2D) -> bool: return p.following)
	_check(with_you.size() == 1 and with_you[0].position.distance_to(w.player.position) < 100.0, "who walked with you is still with you")
	state.people = {}
	_check(F.mended({"points": "x", "request": {"person": "nobody"}, "helped": ["a"]}).hash() == F.blank().hash(), "a damaged memory starts afresh")
	var old: Dictionary = SaveSystem.read()["data"]
	old.erase("people")
	_check(SaveSystem.write(old) and state.load_game() == "" and state.people.is_empty(), "a save from before opens")


## The same text for 3 and 3.0, which is what a save makes of it.
func _plain(memory: Dictionary) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(memory)), "", true)


func _guests() -> void:
	print("Guests of creative mode")
	for cell: Vector2i in _around(w.world_to_cell(w.player.position)):
		var guest: Node2D = w.people.spawn_at(cell, "trader")
		if guest != null:
			favors.say(guest)
			var asked: Dictionary = favors.request(guest)
			_check(not favors.offers(guest).is_empty() and not asked.is_empty() and state.people.is_empty(), "talk and trade, but leave nothing in the save")
			favors.accept(guest)
			_check(favors.active().size() == 1, "and ask for things")
			w.creative.clear_enemies()
			_check(favors.active().is_empty(), "taking them away ends it")
			return
	_check(false, "room for a guest")
