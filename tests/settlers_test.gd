extends SceneTree
## Settlers: asking someone in, beds, food, safety, jobs, chests, saving (3.0, D-139).
## Run: godot --headless --path . -s tests/settlers_test.gd

const DAY := 240.0

var _failures := 0
var _world
var _state: Node
var _folk
var _town: Vector2i
var _here: Vector2i


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	_failures += int(not ok)


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _put(cell: Vector2i, tile: String) -> void:
	_world.set_tile(cell, TileDefs.id_of(tile))


func _person(id: String, at: Vector2i) -> Node2D:
	return _world.people.spawn_at(at, id)


func _stock(id: String) -> int:
	return int(_folk.stock(_town).get(id, 0))


func _empty_chests() -> void:
	_state.storage.clear()


## Someone new with this job who lacks nothing.
func _worker(job: String) -> Vector2i:
	_state.folk.clear()
	_folk.homes.clear()
	_folk.bring(1, _town)
	var key: Vector2i = _state.folk.keys()[0]
	_folk.look(_town)
	_folk.give_job(key, job)
	_state.folk[key]["food"] = 100000.0
	_state.folk[key]["safe"] = true
	return key


func _run() -> void:
	_state = root.get_node("GameState")
	SaveSystem.base = "user://settlers_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://settlers_test.cfg"
	Totals.path = "user://settlers_test_totals.json"
	GameSettings.load_once()
	load("res://drops.gd").instant = true
	root.size = Vector2i(1440, 810)
	_world = load("res://main.tscn").instantiate()
	_world.world_seed = 12345
	root.add_child(_world)
	await _frames(5)
	_world.spawner.enabled = false
	_world.animals.enabled = false
	_world.small_life.enabled = false
	_world.clock.running = false
	_world.controls.mouse_aim = false
	_world.survival.set_process(false)
	_folk = _world.settlers
	_here = _world.world_to_cell(_world.player.position)
	for x in range(-20, 21):
		for y in range(-20, 21):
			_world.set_place(_here + Vector2i(x, y), [_world.T.GRASS, -1, -1])
	_world.clock.set_clock(3, 0.35)
	await _frames(3)
	_data()
	await _inviting()
	_needs()
	_jobs()
	_field()
	await _seen()
	_guarding()
	await _pages()
	_going()
	_saving()
	SaveSystem.delete()
	print("RESULT: " + ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(_failures)


func _data() -> void:
	print("Data")
	var ok := true
	for job: Dictionary in _folk.data()["jobs"]:
		ok = ok and Icons.has(job["icon"]) and CharacterArt.poses()["poses"].has(job["pose"]) and (job["id"] == "rest" or _folk.jobs.has_method("_" + job["id"]))
		for rows: Array in job.get("gives", {}).values() + [job.get("deep", [])]:
			ok = ok and rows.all(func(row: Array) -> bool: return ItemDefs.has_item(row[0]))
	_check(ok, "every job has a picture, a pose and work that exists")
	var kinds: Array = load("res://homes.gd").people()["people"].map(func(one: Dictionary) -> String: return one["id"])
	_check(kinds.all(func(id: String) -> bool: return not _folk.job(_folk.data()["best"].get(id, "")).is_empty()), "every kind of person has something to begin with")


func _inviting() -> void:
	print("Asking someone in")
	var one := _person("farmer", _here + Vector2i(1, 0))
	_check(not _folk.invite(one, _folk.NONE), "nobody comes without a camp")
	_town = _here + Vector2i(0, -2)
	_put(_town, "SETTLEMENT_BANNER")
	_put(_here + Vector2i(-3, 0), "CAMPFIRE")
	_put(_here + Vector2i(3, 0), "BED")
	_put(_here + Vector2i(-4, 2), "STORAGE")
	_world.settlement.look(_town)
	_state.bed = _here + Vector2i(3, 0)
	_world.favors.notes(one)["points"] = 45
	_check(not _folk.invite(one, _town), "nor with two hearts")
	_world.favors.notes(one)["points"] = 60
	_check(_folk.asks(one, _town).filter(func(row: Array) -> bool: return not row[0]).size() == 1 and not _folk.invite(one, _town), "your own bed is not theirs")
	_put(_here + Vector2i(5, 0), "BED")
	_check(_folk.invite(one, _town) and _state.folk.size() == 1 and one.away, "a friend comes if there is a bed")
	var key: Vector2i = _state.folk.keys()[0]
	_check(_state.folk[key]["comes"] == 4 and _folk.free_beds(_town).is_empty(), "they pack until tomorrow, and the bed is kept for them")
	_world.talk_menu.talk(one)
	_world.talk_menu.show_page(_world.talk_menu.LIVE)
	_check(not _folk.can_ask(one) and _world.talk_menu.is_open, "you can still talk, but not ask again")
	_world.talk_menu.set_open(false)
	one.queue_free()
	_world.clock.set_clock(4, 0.3)
	await _frames(4)
	var made: Dictionary = _state.folk[key]
	_check(made["comes"] == 0 and made["bed"] == _here + Vector2i(5, 0) and made["job"] == "farm", "the next morning they are there, with a bed and a job")
	_world.people.look_around(true)
	var them: Array = _world.people.all().filter(func(p: Node2D) -> bool: return p.has_method("job"))
	_check(them.size() == 1 and them[0].called == made["name"] and _world.favors.hearts(them[0]) == 3, "you can meet them, and they still know you")
	_world.building.interact(_here + Vector2i(5, 0))
	_check(_state.bed == _here + Vector2i(3, 0), "you don't sleep in their bed")
	_check(_world.settlement.have(_town, "settlers") == 1, "and they count for the settlement")
	_put(_here + Vector2i(5, 0), "GRASS")
	_world.settlement.look(_town)
	_check(made["bed"] == _folk.NONE and "bed" in _folk.lacks(made), "without the bed they lack one")
	_put(_here + Vector2i(5, 0), "BED")
	_world.settlement.look(_town)
	_check(made["bed"] == _here + Vector2i(5, 0), "a new one is theirs by itself")
	# from a real home
	var homes: Dictionary = _world.landmarks.homes.all
	for area: Vector2i in homes:
		if homes[area].has("bed") and homes[area]["person"] != "":
			var there: Vector2i = homes[area]["bed"]
			_check(not _world.landmarks.homes.owner_of(there).is_empty(), "the bed in a house out there belongs to someone")
			_folk._enter(area, homes[area]["person"], homes[area]["name"], homes[area]["look"], _town)
			_check(_world.landmarks.homes.owner_of(there).is_empty() and not _world.people.everyone().has(area) and _world.landmarks.homes.door_of(area) == Vector2i.ZERO, "who moves leaves it to you")
			_folk.look(_town)
			_check(_world.people.everyone()[area].has("settler"), "and lives with you instead")
			_folk.send_home(area)
			_check(not _world.people.everyone()[area].has("settler") and _state.people.has(area), "until you send them home")
			break


func _needs() -> void:
	print("Needs")
	var key := _worker("rest")
	var one: Dictionary = _state.folk[key]
	_folk.look_safe(_town)
	_check(",".join(_folk.lacks(one)) == "safe", "a bed under the sky is not safe")
	one["food"] = 5.0
	_empty_chests()
	_folk._live(one, 10.0, 0.9)
	_check(one["food"] == 0.0 and "food" in _folk.lacks(one), "with nothing in the chests they go hungry")
	_folk.store(_town, "berries", 2)
	_folk.store(_town, "meat", 2)
	_folk.store(_town, "pizza", 1)
	_folk._live(one, 1.0, 0.9)
	_check(one["food"] == DAY and _stock("berries") == 2 and _stock("pizza") == 0 and _stock("meat") == 2 and one["meal"], "they eat a meal if there is one, once a day, and nothing raw")
	_folk.give_job(key, "chop")
	one["safe"] = true
	var whole: float = _folk.speed(one)
	one["food"] = 0.0
	_check(is_equal_approx(_folk.speed(one), whole * 0.5), "hungry they work half as fast")
	one["food"] = 100.0
	_folk.bring(1, _town)
	var second: Vector2i = _state.folk.keys()[1]
	_folk.give_job(second, "haul")
	_check(is_equal_approx(_folk.speed(one), whole * 1.15), "a hauler helps the others")
	_folk.give_job(second, "guard")
	_folk.look_safe(_town)
	_check(not "safe" in _folk.lacks(one), "a guard makes it safe")


func _jobs() -> void:
	print("Jobs")
	var key := _worker("chop")
	_empty_chests()
	_world.clock.set_clock(4, 0.9)
	_folk.advance(DAY * 0.3)
	_check(_folk.stock(_town).is_empty(), "nobody works at night")
	_world.clock.set_clock(4, 0.25)
	_folk.advance(DAY)
	_check(_stock("wood") >= 12 and _stock("wood") <= 45, "a woodcutter brings %d wood in a day" % _stock("wood"))
	_empty_chests()
	_folk.give_job(key, "mine")
	_folk.advance(DAY * 3)
	_check(_stock("stone") > 30 and _stock("ore") + _stock("copper_ore") == 0, "a miner %d stone in three" % _stock("stone"))
	_put(_here + Vector2i(-8, 6), "MINE_SHAFT")
	_folk.look(_town)
	_folk.advance(DAY * 3)
	_check(_stock("ore") + _stock("copper_ore") > 0, "and ore where there is a mine")
	_folk.give_job(key, "craft")
	_empty_chests()
	_folk.store(_town, "ore", 8)
	_folk.store(_town, "wood", 20)
	_folk.advance(DAY)
	_check(_state.folk[key]["why"].contains("furnace") and _stock("ore") == 8, "a smith needs a furnace: %s" % _state.folk[key]["why"])
	_put(_here + Vector2i(-6, 6), "FURNACE")
	_folk.look(_town)
	_folk.advance(DAY)
	_check(_stock("iron_ingot") == 4 and _stock("ore") == 0 and _stock("wood") == 12, "then all ore becomes iron")
	_check(_state.folk[key]["why"].contains("no ore"), "and they tell you that there is no more")
	_folk.give_job(key, "cook")
	_empty_chests()
	_folk.store(_town, "trout", 3)
	_folk.store(_town, "potato", 2)
	_folk.store(_town, "rice", 2)
	_folk.advance(DAY)
	_check(_stock("cooked_trout") == 3 and _stock("baked_potato") == 2 and _stock("rice_bowl") == 1 and _stock("trout") == 0, "a cook makes what a campfire can: %s" % _folk.stock(_town))
	_folk.store(_town, "meat", 300)
	_folk.advance(DAY * 3)
	_check(_stock("cooked_meat") <= 30 and _stock("cooked_meat") > 5, "but stops when there is plenty (%d)" % _stock("cooked_meat"))
	_folk.give_job(key, "fish")
	_state.settlements[_town]["water"] = "pond"   # as it was seen before
	_folk._maps.clear()
	_folk.advance(DAY)
	_check(_stock("fish") + _stock("trout") + _stock("catfish") >= 5, "a fisher brings fish")
	_folk._maps[_town] = _folk.Lie.new()
	_folk.advance(DAY)
	_check(_state.folk[key]["why"].contains("water"), "but not where there is no water")
	_folk._maps.clear()
	_folk.give_job(key, "haul")
	_empty_chests()
	_world.drops.spawn("stone", 7, 0, _world.cell_to_world(_here + Vector2i(6, 6)))
	_folk.advance(DAY * 0.5)
	_check(_stock("stone") == 7, "a hauler picks up what lies around")
	_folk.give_job(key, "chop")
	var slots := []
	for i in 27:
		slots.append(["dirt_block", 1, 0])
	_state.storage[_here + Vector2i(-4, 2)] = slots
	_folk.advance(DAY)
	_check(_state.folk[key]["why"].contains("full") and _stock("wood") == 0, "a full chest stops the work")
	_empty_chests()


func _field() -> void:
	print("The farmer")
	var key := _worker("farm")
	_world.clock.set_clock(5, 0.25)
	_folk.advance(DAY)
	_check(_state.folk[key]["why"].contains("tilled"), "needs a field")
	for i in 4:
		_put(_here + Vector2i(-2 + i, 6), "TILLED")
	_empty_chests()
	_folk.store(_town, "wheat_seeds", 3)
	_folk.advance(DAY)
	var sown: Array = _folk.jobs.fields(_town).filter(func(cell: Vector2i) -> bool: return _world.farm.crop_at(cell) == "wheat")
	_check(sown.size() == 3 and _stock("wheat_seeds") == 0, "sows what seeds there are")
	_check(sown.all(func(cell: Vector2i) -> bool: return _world.farm.is_wet(cell)), "and waters them")
	for cell: Vector2i in sown:
		_state.farm[cell]["grown"] = 100000.0
	_folk.advance(DAY)
	_check(_stock("wheat") >= 6 and sown.all(func(cell: Vector2i) -> bool: return _world.farm.crop_at(cell) == "wheat" and not _world.farm.is_ripe(cell)), "harvests %d wheat and sows again" % _stock("wheat"))


func _seen() -> void:
	print("Seeing them")
	_put(_here + Vector2i(8, 8), "FOREST")
	_state.folk.clear()
	_folk.homes.clear()
	_folk.bring(8, _town, true)
	_world.settlement.look(_town)
	_check(_state.folk.values().all(func(one: Dictionary) -> bool: return one["bed"] != _folk.NONE), "creative mode brings eight with beds")
	await _frames(400)
	_check(_folk.ways(_town) != null, "the map of the land is drawn")
	_world.clock.set_clock(6, 0.4)
	_world.people.look_around(true)
	var them: Array = _world.people.all().filter(func(p: Node2D) -> bool: return p.has_method("job"))
	_check(them.size() == 8, "all of them are about (%d)" % them.size())
	var walked := {}
	for one: Node2D in them:
		walked[one] = one.position
	for i in 900:
		for one: Node2D in them:
			one._physics_process(0.033)
	_check(them.filter(func(p: Node2D) -> bool: return p.position.distance_to(walked[p]) > 8.0).size() >= 5, "and go about")
	var cook = them.filter(func(p: Node2D) -> bool: return p.job() == "cook")[0]
	cook.place_now()
	_check((_world.world_to_cell(cook.position) - (_here + Vector2i(-3, 0))).length() == 1.0, "the cook is by the fire")
	_check(cook.title() == "cook", "and is called one")
	_world.clock.set_clock(6, 0.95)
	for one: Node2D in them:
		one.place_now()
	_check(them.filter(func(p: Node2D) -> bool: return p.asleep).size() == 7, "at night all but the guard are in bed")
	_world.clock.set_clock(7, 0.4)


func _guarding() -> void:
	var guards: Array = _world.people.all().filter(func(p: Node2D) -> bool: return p.has_method("job") and p.job() == "guard")
	var guard = guards[0]
	guard.position = _world.cell_to_world(_here + Vector2i(0, 4))
	var slime = _world.spawner.spawn_at(_here + Vector2i(3, 5))
	slime.set_physics_process(false)
	for i in 400:
		if is_instance_valid(slime) and not slime.is_dying():
			guard._physics_process(0.033)
	_check(not is_instance_valid(slime) or slime.is_dying(), "the guard deals with a slime on your land")


func _pages() -> void:
	print("Pages")
	var menu = _world.settlement_menu
	menu.open(_town)
	menu.show_page(1)
	await _frames(40)
	_check(menu._tiles.size() == 8 and menu._card != null, "everyone is on the page of the settlement")
	var key: Vector2i = _state.folk.keys()[2]
	menu._choose(key)
	menu._card._buttons["mine"].pressed.emit()
	_check(_state.folk[key]["job"] == "mine", "a click gives another job")
	menu.show_page(0)
	menu.set_open(false)
	await _frames(3)
	_world.people.look_around(true)
	for one: Node2D in _world.people.all():
		if one.has_method("job") and one.home["area"] == key:
			_world.player.position = one.position
			_world.talk_menu.talk(one)
			_world.talk_menu.show_page(_world.talk_menu.LIVE)
			_check(_world.talk_menu._tabs[3].text == "Job" and one.title() == "miner", "or when you talk to them")
			_world.talk_menu._body.get_child(0)._buttons["chop"].pressed.emit()
			await _frames(2)
			_check(_world.talk_menu.is_open and _state.folk[key]["job"] == "chop", "and the talk goes on")
	_world.talk_menu.set_open(false)


func _going() -> void:
	print("Taking the banner down")
	_put(_town, "GRASS")
	_check(_folk.of_town(_folk.NONE).size() == 8 and _folk.homes.is_empty(), "they wait with the settlement")
	_town = _here + Vector2i(1, 3)
	_put(_town, "SETTLEMENT_BANNER")
	_check(_folk.of_town(_town).size() == 8 and _state.folk.values().all(func(one: Dictionary) -> bool: return one["bed"] != _folk.NONE), "and live on where you plant it")


func _saving() -> void:
	print("Saving")
	var before := str(_folk.to_rows())
	_state.save_game()
	_check(_state.load_game() == "" and _state.folk.size() == 8 and str(_folk.to_rows()) == before, "settlers are saved")
	_check(SaveSystem._is_folk([]) and not SaveSystem._is_folk([{"area": [1, 2]}]) and not SaveSystem._is_folk("x"), "a damaged row is noticed")
	_folk.homes.clear()
	_folk._maps.clear()
	_folk.update()
	_check(_folk.homes.size() == 8, "and at home again after loading")
	_state.new_run()
	_check(_state.folk.is_empty(), "a new run begins without them")
