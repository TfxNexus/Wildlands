extends SceneTree
## Animals that come along (3.4, D-163): winning one over, following, jobs, riding, bags, saving.
## Run: godot --headless --path . -s tests/companions_test.gd

var w: Node2D
var state: Node
var pack: Node
var _class: GDScript      # companions.gd, loaded once the game is there
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  ok   " + what if ok else "  FAIL " + what)
	failures += 0 if ok else 1


func _wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await physics_frame


func _run() -> void:
	SaveSystem.base = "user://test_companions"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	Totals.path = "user://test_companions_totals.json"
	GameSettings.path = "user://test_companions.cfg"
	state = root.get_node("GameState")
	_class = load("res://companions.gd")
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
	w.stats.invincible = true
	Drops.instant = false
	pack = w.companions
	_field()
	_data()
	await _taming()
	await _following()
	await _fetching()
	await _guarding()
	await _riding()
	await _edges()
	_bags()
	_menu()
	_saving()
	SaveSystem.delete()
	print("RESULT: " + ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(failures)


## Flat grass, so nothing is in the way.
func _field() -> void:
	w.creative.find_biome("grassland")
	var here: Vector2i = w.world_to_cell(w.player.position)
	for x in range(-16, 17):
		for y in range(-10, 11):
			w.set_tile(here + Vector2i(x, y), w.T.GRASS)


func _hold(id: String, amount: int = 1) -> void:
	var bag: Dictionary = w.inventory.all()
	for other: String in bag:
		w.inventory.remove(other, bag[other])
	w.inventory.select(0)
	if id != "":
		w.inventory.add(id, amount)


func _here() -> Vector2i:
	return w.world_to_cell(w.player.position)


func _data() -> void:
	print("Data")
	for which: String in _class.kinds():
		var kind: Dictionary = _class.kinds()[which]
		_check(kind["likes"].all(func(f: String) -> bool: return ItemDefs.has_item(f) or f in ["meat", "fish"]) and kind.get("gear", []).all(ItemDefs.has_item), "%s: food and gear exist" % which)
		for look: String in kind["looks"]:
			for more: String in ["", "_tame"] + (["_ready"] if kind.has("gear") else []):
				_check(ResourceLoader.exists("res://assets/art/creatures/%s%s.png" % [look, more]), look + more)
			if kind.has("ride"):
				_check(ResourceLoader.exists("res://assets/art/%s_front.png" % look), look + " from the front")
	_check(_class.likes("wolf", "venison") and _class.likes("fox", "trout") and not _class.likes("horse", "venison"), "who eats what")
	var counts := {}
	for i in 600:
		var id: String = w.animals.kind_for("grassland")
		counts[id] = counts.get(id, 0) + 1
	_check(counts.has("horse") and counts["horse"] < counts["rabbit"], "wild horses live in grassland, rarer than rabbits %s" % counts)


func _taming() -> void:
	print("Winning one over")
	_hold("carrot", 20)
	var wild: Animal = w.animals.spawn_at(_here() + Vector2i(4, 0), "horse")
	w.inventory.select(8)
	await _wait(0.5)
	_check(wild.position.distance_to(w.player.position) > 66.0, "it runs from you")
	wild.position = w.player.position + Vector2(70, 0)
	w.inventory.select(0)
	await _wait(2.0)
	_check(wild.position.distance_to(w.player.position) < 26.0, "but comes to a carrot (%d px)" % wild.position.distance_to(w.player.position))
	pack._feed(wild, "carrot")
	_check(wild.trust == 1 and w.inventory.count("carrot") == 19, "it eats one")
	pack._feed(wild, "carrot")
	_check(wild.trust == 1 and w.inventory.count("carrot") == 19, "and chews before it wants more")
	w.inventory.select(8)
	await _wait(1.0)
	_check(wild.position.distance_to(w.player.position) < 60.0, "it stays calm now")
	wild.hurt(1)
	_check(wild.trust == 0, "hit it, and you start again")
	wild.hp = wild.max_hp
	w.inventory.select(0)
	for i in 4:
		wild.chews = 0.0
		pack._feed(wild, "carrot")
	_check(state.company.size() == 1 and w.companion_menu.is_open and state.company[0]["kind"] == "horse", "then it is yours, and you can name it")
	w.companion_menu._name.text = "  Thunderbolt  "
	w.companion_menu._name.text_changed.emit("  Thunderbolt  ")
	_check(state.company[0]["name"] == "Thunderbolt", "a name of your own")
	w.companion_menu.set_open(false)
	var wolf: Animal = w.animals.spawn_at(_here() + Vector2i(3, 0), "wolf")
	_hold("venison", 1)
	await _wait(1.0)
	_check(w.player._invulnerable == 0.0 and wolf.position.distance_to(w.player.position) < 30.0, "a wolf comes for meat without biting")
	wolf.queue_free()
	_hold("")


func _following() -> void:
	print("Following")
	await _wait(0.6)
	_check(pack.near().size() == 1, "its picture is there")
	var horse = pack.near()[0]
	w.player.position += Vector2(90, 0)
	await _wait(1.6)
	_check(horse.position.distance_to(w.player.position) < 60.0, "it follows")
	w.player.position += Vector2(-150, 60)
	horse.position = w.player.position + Vector2(400, 0)
	await _wait(0.2)
	_check(horse.position.distance_to(w.player.position) < 120.0, "one that lost you turns up again")
	pack.set_stays(state.company[0], true)
	var spot: Vector2 = horse.position
	w.player.position += Vector2(100, 0)
	await _wait(1.5)
	_check(horse.position.distance_to(spot) < 70.0 and state.company[0]["spot"] == spot, "it waits where you said")
	w.player.position -= Vector2(100, 0)
	_hold("whistle")
	pack.whistle()
	_check(not state.company[0]["stays"] and w.audio.last_sfx == "whistle", "and comes when you whistle")


func _fetching() -> void:
	print("Fox")
	pack.add("fox", w.player.position + Vector2(10, 10))
	await _wait(0.6)
	_hold("")
	w.drops.spawn("wood", 3, 0, w.player.position + Vector2(95, 0))
	await _wait(4.0)
	_check(w.inventory.count("wood") == 3, "it fetches what lies far away")
	w.drops.throw(0, 3)
	await _wait(2.5)
	_check(w.inventory.count("wood") == 0, "but not what you threw away")
	for drop in w.drops.list():
		drop.queue_free()


func _guarding() -> void:
	print("Wolf")
	pack.add("wolf", w.player.position + Vector2(-10, 10))
	await _wait(0.6)
	var boar: Animal = w.animals.spawn_at(_here() + Vector2i(7, 0), "boar")
	boar.set_physics_process(false)
	w.audio.last_sfx = ""
	await _wait(0.6)
	_check(w.audio.last_sfx == "growl" and boar.hp == boar.max_hp, "it growls from afar")
	boar.position = w.player.position + Vector2(50, 0)
	await _wait(1.5)
	_check(not is_instance_valid(boar) or boar.hp < boar.max_hp, "and bites what comes close")
	if is_instance_valid(boar):
		boar.queue_free()
	var deer: Animal = w.animals.spawn_at(_here() + Vector2i(3, 0), "deer")
	deer.set_physics_process(false)
	await _wait(1.0)
	_check(deer.hp == 6, "harmless animals have nothing to fear")
	deer.queue_free()


func _move(action: String, seconds: float) -> float:
	var from: Vector2 = w.player.position
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)
	return from.distance_to(w.player.position)


func _riding() -> void:
	print("Riding")
	var horse: Dictionary = state.company[0]
	_hold("")
	_check(not pack.get_on(horse) and not pack.equip(horse), "not without a saddle")
	w.inventory.add("saddle", 1)
	_check(pack.equip(horse) and w.inventory.count("saddle") == 0 and horse["ready"], "you put it on")
	w.creative.find_biome("grassland")
	_field()
	var walked: float = await _move("move_right", 0.6)
	w.player.position -= Vector2(walked, 0)
	await _wait(0.8)
	_check(pack.ride_key() and pack.is_riding(), "the key gets you on")
	await process_frame
	_check(pack._back.visible and w.player.riding and not w.player._shadow.visible and pack.near().size() == 2, "you sit on it, and it is not there twice")
	var rode: float = await _move("move_right", 0.6)
	_check(rode > walked * 1.45, "it is faster than you (%d px against %d)" % [rode, walked])
	_check(pack._back.region_rect.position.y == 96.0 and not pack._front.visible, "seen from the side")
	await _move("move_down", 0.1)
	await process_frame
	_check(pack._front.visible, "its head is in front of you when you ride down")
	w.player.start_hit_recovery(w.player.position + Vector2(10, 0))
	_check(pack.is_riding(), "a blow doesn't throw you off")
	_check(w.player.in_the_air() == 0.0, "on the ground")
	_check(pack.ride_key() and not pack.is_riding() and w.player.pace == 1.0 and w.player.raised == 0.0, "the same key gets you off")
	await _wait(0.6)
	_check(pack.near().size() == 3 and w.player._sprite.material == null and w.player._shadow.visible, "and it stands beside you again")


func _edges() -> void:
	print("Where it can't go")
	var horse: Dictionary = state.company[0]
	pack.get_on(horse)
	w.player.set_boating(true)
	await process_frame
	await process_frame
	_check(not pack.is_riding(), "not onto a boat")
	w.player.set_boating(false)
	await _wait(0.6)
	w.level = -1
	await _wait(0.6)
	var below: Array = pack.near().map(func(it) -> String: return it.one["kind"])
	_check(below.size() == 2 and not "horse" in below, "below ground only the small ones come along %s" % [below])
	w.level = 0
	w.creative.find_biome("grassland")
	_field()
	await _wait(0.8)
	_check(pack.near().size() == 3 and pack.near().all(func(it) -> bool: return it.position.distance_to(w.player.position) < 200.0), "up again, all are there")
	var camel: Dictionary = pack.add("camel", w.player.position)
	camel["ready"] = true
	_check(pack.get_on(camel) and pack.is_steady("QUICKSAND") and not pack.is_steady("BOG"), "a camel doesn't mind quicksand")
	pack.get_off()
	# a gallop over an edge, if a hill is near
	var edge := Vector2.INF
	w.level = 0
	for kind: String in ["mountains", "grassland", "forest"]:
		if edge == Vector2.INF and w.creative.find_biome(kind):
			edge = _edge()
	_check(edge != Vector2.INF, "an edge to jump off")
	w.player.position = edge
	horse["level"] = 0
	await _wait(0.5)
	w.player._hop_left = 0.0
	w.player.position = edge
	horse["at"] = edge
	_check(pack.get_on(horse), "on again, up there")
	w.player.position = edge
	w.player.sprint_scale = 1.0
	w.ledges.push(Vector2i.DOWN, false, 0.0)
	w.ledges.push(Vector2i.DOWN, true, 0.01)
	w.ledges.push(Vector2i.DOWN, true, 0.01)
	_check(not w.ledges.hopping, "at a walk it waits at the edge, as you do")
	w.player.sprint_scale = 1.45
	w.ledges.push(Vector2i.DOWN, true, 0.01)
	_check(w.ledges.hopping, "at a gallop it jumps at once")
	w.player.sprint_scale = 1.0
	await _wait(1.0)
	_check(pack.is_riding() and w.player.position.y > edge.y + 8.0 and not w.ledges.hopping, "and lands with you on its back")
	pack.get_off()
	await _wait(0.4)


## A spot near you from where you can jump down the screen.
func _edge() -> Vector2:
	var here := _here()
	for ring in range(1, 22):
		for x in range(-ring, ring + 1):
			for y: int in [-ring, ring]:
				var cell := here + Vector2i(x, y)
				if w.heights.at(cell) < 1 or not w.is_open(cell):
					continue
				w.player.position = w.cell_to_world(cell)
				if w.can_move_to(w.player.position) and w.ledges.landing(Vector2i.DOWN) != Vector2.INF:
					return w.player.position
	return Vector2.INF


func _bags() -> void:
	print("Bags")
	var donkey: Dictionary = pack.add("donkey", w.player.position + Vector2(20, 0))
	_check(donkey["hold"].size() == 18 and not _class.can_load(donkey), "18 slots, once it wears its bags")
	_hold("pack_bags")
	pack.equip(donkey)
	w.storage_menu.open_hold(donkey)
	_check(w.storage_menu.is_open and w.storage_menu._title.text.contains("BAGS"), w.storage_menu._title.text)
	w.inventory.add("stone", 20)
	w.storage_menu.deposit_all()
	w.storage_menu.set_open(false)
	donkey["hold"][3] = ["stone", 20, 0]
	_check(pack.why_keep(donkey) != "" and not pack.let_go(donkey), "you can't let it go with things in its bags")


func _menu() -> void:
	print("Page")
	for one: Dictionary in state.company:
		w.companion_menu.open(one)
		_check(w.companion_menu.is_open and w.companion_menu._does.text != "" and w.player.locked, "%s: %s" % [one["kind"], w.companion_menu._does.text])
		w.companion_menu.set_open(false)
	var fox: Dictionary = state.company[1]
	w.companion_menu.open(fox)
	w.companion_menu._let_go()
	_check(fox in state.company, "it asks first")
	w.companion_menu._let_go()
	_check(not fox in state.company and not w.companion_menu.is_open, "then it runs off")


func _saving() -> void:
	print("Saving")
	pack.get_on(state.company[0])
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict() if state.has_method("to_dict") else {"company": _class.to_rows(), "mounted": state.mounted}))
	_check(SaveSystem._is_company(data["company"]) and not SaveSystem._is_company([["fox", 3]]), "the rows are checked")
	var back: Array = _class.from_rows(data["company"])
	_check(back.size() == state.company.size() and back[0]["name"] == "Thunderbolt" and back[0]["ready"] and back[-1]["hold"][3] == ["stone", 20, 0], "all of it comes back")
	_check(int(data["mounted"]) == 0, "also that you were riding")
	pack.get_off()
	state.company.clear()
	_check(pack.make() == 5, "creative mode brings one of each")
