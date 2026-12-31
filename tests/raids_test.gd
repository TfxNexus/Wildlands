extends SceneTree
## Guard towers, traps, and raids that are announced, fought or counted (3.0, D-142).
## Run: godot --headless --path . -s tests/raids_test.gd

var _failures := 0
var _world
var _state: Node
var _raids
var _defence


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	_failures += int(not ok)


func _initialize() -> void:
	Engine.physics_ticks_per_second = 240   # four times as fast, in steps of the same size
	Engine.time_scale = 4.0
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _ticks(count: int) -> void:
	for i in count:
		await process_frame


func _put(cell: Vector2i, tile: String) -> void:
	_world.set_tile(cell, TileDefs.id_of(tile))


## Flat open grass around a cell.
func _clear(box: Rect2i) -> void:
	for x in range(box.position.x, box.end.x):
		for y in range(box.position.y, box.end.y):
			_put(Vector2i(x, y), "GRASS")


func _drops_of(id: String) -> int:
	return _world.drops.to_rows().filter(func(row: Array) -> bool: return id in row).size()


func _gone_raiders() -> void:
	for one in _world.spawner.enemies():
		one.free()


## A stretch of flat land without hills or water near the start.
func _find_land(reach: int) -> Vector2i:
	var start: Vector2i = _world.world_to_cell(_world.player.position)
	for far in range(0, 30, 3):
		for x in range(-far, far + 1, 3):
			for y in range(-far, far + 1, 3):
				var here := start + Vector2i(x, y)
				var fits := true
				for a in range(-reach, reach + 1, 2):
					for b in range(-reach, reach + 1, 2):
						var cell := here + Vector2i(a, b)
						if not _world._grid.has(cell) or _world.heights.at(cell) != 0 or _world.heights.is_cliff(cell) or _world.heights.slope_on(cell) != null or _world.landmarks.blocks(cell):
							fits = false
							break
					if not fits:
						break
				if fits:
					return here
	return Vector2i.MAX


func _run() -> void:
	_state = root.get_node("GameState")
	SaveSystem.base = "user://raids_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://raids_test.cfg"
	Totals.path = "user://raids_test_totals.json"
	GameSettings.load_once()
	GameSettings.raids = 1
	root.size = Vector2i(1440, 810)
	_world = load("res://main.tscn").instantiate()
	_world.world_seed = 12345
	root.add_child(_world)
	await _frames(5)
	_world.spawner.enabled = false
	_world.animals.enabled = false
	_world.small_life.enabled = false
	for one in _world.animals.animals():
		one.queue_free()
	_world.stats.health = 100.0
	_raids = _world.raids
	_defence = _world.defence
	var Raids: GDScript = load("res://raids.gd")
	var here := _find_land(16)
	_check(here != Vector2i.MAX, "there is flat land to test on")
	if here == Vector2i.MAX:
		_end()
		return
	_clear(Rect2i(here - Vector2i(22, 22), Vector2i(45, 45)))
	_world.player.position = _world.cell_to_world(here + Vector2i(0, 2))
	_world.creative.god = true
	await _frames(5)

	# --- Towers -----------------------------------------------------------------------------
	var inv = _state.inventory
	inv.add("guard_tower", 1)
	var tower := here + Vector2i(4, 0)
	_check(_world.building.can_place("guard_tower", tower), "a guard tower can be placed")
	_world.building.put("guard_tower", tower)
	_check(_state.towers.get(tower, -1) == 0 and _defence.column(tower) == 1, "it has no arrows at first")
	_check(_world.controls.aim.is_usable(tower), "right click does something with it")
	inv.add("arrow", 30)
	_defence.use(tower)
	_check(_state.towers[tower] == 30 and inv.count("arrow") == 0, "right click loads your arrows")
	inv.add("arrow", 30)
	_defence.use(tower)
	_check(_state.towers[tower] == 40 and inv.count("arrow") == 20, "it holds 40")
	var foe = _world.spawner.spawn_at(tower + Vector2i(6, 0))
	foe.set_physics_process(false)
	foe.hp = 9
	await _frames(100)
	_check(not is_instance_valid(foe) or foe.hp < 9, "it shoots at a slime six tiles away")
	_check(_state.towers[tower] < 40, "and uses arrows")
	await _frames(300)
	_check(not is_instance_valid(foe) or foe.is_dying(), "until it is gone")
	foe = _world.spawner.spawn_at(tower + Vector2i(12, 0))
	foe.set_physics_process(false)
	var arrows: int = _state.towers[tower]
	await _frames(120)
	_check(_state.towers[tower] == arrows, "it doesn't shoot further than it reaches")
	foe.free()
	_put(tower + Vector2i(3, 0), "WALL")
	foe = _world.spawner.spawn_at(tower + Vector2i(5, 0))
	foe.set_physics_process(false)
	foe.hp = 30
	await _frames(100)
	_check(foe.hp < 30, "it shoots over your walls")
	foe.free()
	_put(tower + Vector2i(3, 0), "GRASS")
	var deer = _world.animals.spawn_at(tower + Vector2i(3, 1), "deer")
	if deer != null:
		var hp: int = deer.hp
		await _frames(120)
		_check(not is_instance_valid(deer) or deer.hp == hp, "it leaves deer alone")
		if is_instance_valid(deer):
			deer.free()
	_state.towers[tower] = 0
	foe = _world.spawner.spawn_at(tower + Vector2i(4, 0))
	foe.set_physics_process(false)
	foe.hp = 30
	await _frames(120)
	_check(foe.hp == 30, "without arrows it does nothing")
	foe.free()

	# --- Traps -------------------------------------------------------------------------------
	var trap := here + Vector2i(-6, 6)
	_check(_world.building.can_place("spike_trap", trap), "a spike trap can be placed")
	_world.building.put("spike_trap", trap)
	_check(not _world.building.can_place("wall", trap), "nothing else fits on it")
	var health: float = _world.stats.health
	_world.creative.god = false
	_world.player.position = _world.cell_to_world(trap)
	await _frames(90)
	_check(_world.stats.health >= health - 0.5, "you can stand on it")
	_world.creative.god = true
	_world.player.position = _world.cell_to_world(here + Vector2i(0, 2))
	foe = _world.spawner.spawn_at(trap)
	foe.set_physics_process(false)
	foe.hp = 30
	await _frames(12)
	_check(foe.hp == 30 - int(Balance.num("defence", "spikes")), "spikes hurt a slime at once")
	_check(_defence.column(trap) == 2, "and you see them come out")
	await _frames(70)
	_check(foe.hp == 30 - 2 * int(Balance.num("defence", "spikes")) and _defence.column(trap) in [0, 1, 2], "and again after a second")
	foe.free()
	await _frames(60)
	_check(_defence.column(trap) == 0, "then they go back in")
	var glue := here + Vector2i(0, 10)
	var ways := []
	for sticky in [false, true]:
		for x in 5:
			_put(glue + Vector2i(x - 2, 0), "STICKY_TRAP" if sticky else "GRASS")
		foe = _world.spawner.spawn_at(glue + Vector2i(-2, 0))
		foe.mood = ""
		_world.player.position = _world.cell_to_world(glue + Vector2i(8, 0))
		var from: Vector2 = foe.position
		await _frames(60)
		ways.append(foe.position.distance_to(from))
		foe.free()
	_check(ways[0] > 15.0 and ways[1] < ways[0] * 0.5, "sticky traps slow them down (%.0f and %.0f px)" % ways)
	for x in 5:
		_put(glue + Vector2i(x - 2, 0), "GRASS")
	_world.player.position = _world.cell_to_world(here + Vector2i(0, 2))

	# --- Announced ----------------------------------------------------------------------------
	var town := here + Vector2i(0, -1)
	_put(town, "SETTLEMENT_BANNER")
	_check(_state.settlements.has(town), "a banner stands")
	var one: Dictionary = _state.settlements[town]
	one["rank"] = 1
	_state.raid_next = 0
	for i in 8:
		_world.clock.day += 1
		await _ticks(3)
	_check(_state.raid.is_empty() and _state.raid_next == 0, "nobody robs a camp")
	one["rank"] = 2
	_world.clock.day += 1
	await _ticks(3)
	_check(_state.raid.is_empty() and _state.raid_next > _world.clock.day, "a village is left alone for the first days")
	_world.clock.day = _state.raid_next
	await _ticks(3)
	_check(_state.raid.get("town") == town and _state.raid["day"] == _world.clock.day + 1 and not Raids.is_on(), "then a raid is announced a day ahead")
	_check(_state.raid["size"] == Raids.data()["size"][2], "sized to its rank")
	_check(Raids.mark() != Settlement_none(), "the map shows from where")
	GameSettings.raids = 0
	_raids.replan()
	await _ticks(3)
	_check(_state.raid.is_empty(), "switched off, it doesn't come")
	_world.clock.day += 30
	await _ticks(3)
	_check(_state.raid.is_empty(), "nor another one")
	GameSettings.raids = 2
	_check(Raids.size_for(town) > Raids.data()["size"][2], "hard brings more")
	GameSettings.raids = 1
	_state.raid_next = _world.clock.day + 50
	_raids.replan()
	await _ticks(3)

	# --- What defends the place ----------------------------------------------------------------
	_state.towers[tower] = 0
	var spikes := 0.5
	_check(_raids.strength(town) == int(spikes), "an empty tower counts for nothing")
	_defence.load_up(tower, 40)
	_check(_raids.strength(town) == int(3 + spikes), "a loaded one does")
	var chest := here + Vector2i(-3, 0)
	_put(chest, "STORAGE")
	_state.storage[chest] = load("res://chest_slots.gd").empty()
	_state.storage[chest][0] = ["arrow", 50, 0]
	_state.storage[chest][1] = ["wheat", 40, 0]
	_world.settlement.look(town)
	_state.towers[tower] = 2
	_defence._fetch_arrows()
	_check(_state.towers[tower] == 22 and _state.storage[chest][0][1] == 30, "a tower on your land takes arrows out of your chests")

	# --- While you are away ---------------------------------------------------------------------
	_world.player.position = _world.cell_to_world(here + Vector2i(0, 60))
	_state.towers[tower] = 0
	_state.kept_items["arrow"] = true   # so that it stays empty
	var before := _amount(chest)
	_raids.come_now(town)
	_check(_state.raid.is_empty() and _amount(chest) < before and _amount(chest) >= before - 5 * 8, "a weak place loses a little (%d of %d)" % [before - _amount(chest), before])
	_check(not _state.raid_last.is_empty() and _state.raid_last[1] == false and _state.raid_next > _world.clock.day, "you are told, and the next one is days away")
	_state.kept_items.clear()
	for step in [Vector2i(6, 0), Vector2i(8, 0)]:
		_world.building.put("guard_tower", here + step)
	for cell: Vector2i in _state.towers:
		_state.towers[cell] = 40
	before = _amount(chest)
	_raids.come_now(town)
	_check(_state.raid_last[1] == true and _amount(chest) > before, "a strong one holds, and the prize is in the chests")
	_check(_state.towers[tower] < 40, "towers used arrows")

	# --- At home: the thief ---------------------------------------------------------------------
	for cell: Vector2i in _state.towers.keys():
		_put(cell, "GRASS")
	_put(trap, "GRASS")
	_world.player.position = _world.cell_to_world(here + Vector2i(0, 18))
	await _frames(5)
	_state.storage[chest] = load("res://chest_slots.gd").empty()
	_state.storage[chest][0] = ["wheat", 40, 0]
	_raids.come_now(town)
	_state.raid["side"] = 0
	_check(Raids.is_on() and _world.sleeping.enemy_near() is bool, "with you at home they really come")
	await _until(func() -> bool: return _raids.raiders().size() >= 2, 900)
	_check(_raids.raiders().size() >= 2, "one after the other")
	_check(_world.hud._boss_box.visible and _world.hud._boss_name.text.begins_with("Raiders"), "a bar shows how many are left")
	var first = _raids.raiders()[0]
	_check(first.position.y < _world.cell_to_world(town).y - 100, "from the announced side")
	await _until(func() -> bool: return _raids.raiders().any(func(r) -> bool: return not r.sack.is_empty()), 1800)
	var thieves: Array = _raids.raiders().filter(func(r) -> bool: return not r.sack.is_empty())
	_check(not thieves.is_empty() and _amount(chest) < 40, "one takes something out of the chest")
	if not thieves.is_empty():
		var lies := _drops_of("wheat")
		thieves[0].hurt(999)
		_check(_state.raid["slain"] == 1 and _drops_of("wheat") > lies, "and drops it when beaten")
	_check(_world.sleeping.why_not() != "", "you can't sleep now")
	# saved in the middle
	var left: int = Raids.left()
	_check(_world._saver.save(), "it can be saved")
	_check(_state.enemies.is_empty(), "raiders are not saved as slimes")
	var kept: Dictionary = _state.raid.duplicate()
	_check(_state.load_game() == "" and _state.raid == kept and Raids.left() == left, "and goes on after loading")
	_check(_state.settlements.has(town), "with the settlement")
	await _until(func() -> bool: return not Raids.is_on(), 3600)
	_check(not Raids.is_on() and _state.raid_last[1] == false, "they get away with the rest: %s" % str(_state.raid_last))
	_gone_raiders()

	# --- Behind a wall --------------------------------------------------------------------------
	_state.storage[chest] = load("res://chest_slots.gd").empty()
	_state.storage[chest][0] = ["wheat", 40, 0]
	var ring := Rect2i(here - Vector2i(7, 7), Vector2i(15, 15))
	for wood in [false, true]:
		for x in range(ring.position.x, ring.end.x):
			for y in range(ring.position.y, ring.end.y):
				if not ring.grow(-1).has_point(Vector2i(x, y)):
					_put(Vector2i(x, y), "WALL" if wood else "GRANITE_WALL")
		if wood:
			_put(here + Vector2i(0, -7), "DOOR")
		_raids.come_now(town)
		_state.raid["side"] = 0
		await _until(func() -> bool: return _raids.raiders().size() >= 3, 900)
		await _until(func() -> bool: return _amount(chest) < 40, 1500)
		if wood:
			_check(_amount(chest) < 40, "through wood they hack their way")
		else:
			_check(_amount(chest) == 40 and _raids.raiders().size() >= 3, "a stone wall keeps them out (%d stand there)" % _raids.raiders().size())
			_raids.at_dawn()
			_check(not Raids.is_on() and "empty hands" in _state.raid_last[2], "in the morning they leave")
			_gone_raiders()

	# --- Won -------------------------------------------------------------------------------------
	_gone_raiders()
	_state.raid = {}
	var folk_before: int = _drops_of("iron_ingot")
	_raids.come_now(town)
	for i in 40:
		await _frames(60)
		for r in _raids.raiders():
			r.sack = []
			r.hurt(999)
		if not Raids.is_on():
			break
	_check(_state.raid_last[1] == true and _drops_of("iron_ingot") > folk_before, "beat them all and the prize lies at the banner")

	# --- A guard ----------------------------------------------------------------------------------
	_world.settlers.bring(1, town, true)
	await _frames(30)
	var key: Vector2i = _state.folk.keys()[0]
	_world.settlers.give_job(key, "guard")
	_check(_raids.parts(town)[0]["many"] == 1 and _raids.strength(town) >= 4, "a guard counts")
	_world.player.position = _world.cell_to_world(here + Vector2i(2, 3))
	await _frames(200)
	var guard = null
	for who in _world.people.all():
		if who.has_method("job"):
			guard = who
	_check(guard != null, "the guard is there")
	if guard != null:
		_raids.come_now(town)
		await _until(func() -> bool: return not _raids.raiders().is_empty(), 600)
		if not _raids.raiders().is_empty():
			var r = _raids.raiders()[0]
			r.set_physics_process(false)
			r.position = _world.cell_to_world(here + Vector2i(5, 5))
			var hp: int = r.hp
			await _until(func() -> bool: return not is_instance_valid(r) or r.hp < hp, 900)
			_check(not is_instance_valid(r) or r.hp < hp, "and goes after a raider")
			_check(not guard.asleep, "awake while they are here")
	_gone_raiders()
	_state.raid = {}

	# --- The page ----------------------------------------------------------------------------------
	_raids.announce(town)
	_world.player.position = _world.cell_to_world(here + Vector2i(0, 1))
	_world.settlement_menu.open(town)
	_world.settlement_menu.show_page(3)
	await _ticks(4)
	var page = _world.settlement_menu._defence
	_check(page.visible and "tomorrow night" in page._news.text, "the banner tells when they come: %s" % page._news.text)
	var high: float = _world.settlement_menu._root.get_child(1).get_child(0).get_combined_minimum_size().y
	_check(high <= 270.0, "the page fits (%d px)" % high)
	page._choices[0].pressed.emit()
	await _ticks(4)
	_check(GameSettings.raids == 0 and _state.raid.is_empty(), "raids can be switched off there")
	_world.settlement_menu.set_open(false)
	_end()


func Settlement_none() -> Vector2i:
	return Vector2i(2147483647, 2147483647)


func _amount(chest: Vector2i) -> int:
	var sum := 0
	for slot in _state.storage.get(chest, []):
		if slot != null:
			sum += int(slot[1])
	return sum


func _until(done: Callable, frames: int) -> void:
	for i in frames:
		if done.call():
			return
		await physics_frame


func _end() -> void:
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)
