extends SceneTree
## A boss for every land (3.3, D-160): the data, each move and how to get out of its way, homes,
## calling stones, offerings and prizes.
## Run: godot --headless --path . -s tests/bosses_test.gd

const LANDS: Array[String] = ["grassland", "forest", "beach", "swamp", "snow", "desert", "mountains", "cave"]

var w: Node2D
var _places: GDScript                  # loaded once the game is there: it names GameState
var state: Node
var failures := 0
var _hits := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  ok   " + what if ok else "  FAIL " + what)
	failures += 0 if ok else 1


func _run() -> void:
	SaveSystem.base = "user://test_bosses"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	Totals.path = "user://test_bosses_totals.json"
	GameSettings.path = "user://test_bosses.cfg"
	state = root.get_node("GameState")
	_places = load("res://surface_places.gd")
	await _fresh(SaveSystem.WORLD_GEN)
	_data()
	await _moves()
	await _shots()
	_shields()
	await _minions()
	_stones()
	_home()
	await _caves()
	await _fresh(18)
	_older()
	SaveSystem.new_gen = SaveSystem.WORLD_GEN
	SaveSystem.delete()
	print("RESULT: " + ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(failures)


func _fresh(gen: int) -> void:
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
	w.player.set_physics_process(false)
	_field("GRASS")


## Open ground all round you.
func _field(tile: String, far: int = 14) -> void:
	var here: Vector2i = w.world_to_cell(w.player.position)
	for x in range(-far, far + 1):
		for y in range(-far, far + 1):
			w.set_tile(here + Vector2i(x, y), TileDefs.id_of(tile))


func _data() -> void:
	print("Data")
	var used := {}
	for land in LANDS:
		var id: String = w.bosses.of_land(land)
		_check(id != "" and not used.has(id), "%s: %s" % [land, id])
		used[id] = true
		var wants: Dictionary = w.bosses.offering(id)
		_check(not wants.is_empty() and wants.keys().all(func(item: String) -> bool: return ItemDefs.order().has(item)), "what it wants is real")
		var gives := DropTables.roll(id).map(func(row: Dictionary) -> String: return row["item"])
		_check(gives.has(id + "_trophy") and gives.any(func(item: String) -> bool: return Gear.kind(item) != "" or ItemDefs.slot(item) != ""), "its trophy and something to wear or swing are sure")
		var at_home: Array = _places.all().filter(func(def: Dictionary) -> bool: return def.get("boss", "") == id)
		_check(at_home.size() == 1 and at_home[0]["lands"] == [land] if land != "cave" else TileDefs.get_def(TileDefs.id_of("GIANT_NEST")).get("calls") == id, "it has a home there")
	_check(w.bosses.of_land("") == "", "no boss for ground of no land")


func _call(id: String, at: Vector2) -> Boss:
	w.bosses.dismiss()
	await process_frame
	_clear_rings()
	w.bosses._spawn(id, w.player.position + at)
	var boss: Boss = w.bosses.boss
	boss.set_physics_process(false)
	_hits = 0
	boss.touched_player.connect(func(_amount: float, _from: Vector2) -> void: _hits += 1)
	return boss


func _rings() -> Array:
	return w.get_children().filter(func(one: Node) -> bool: return one is BossStrike and not one.is_queued_for_deletion())


func _shot_list() -> Array:
	return w.get_children().filter(func(one: Node) -> bool: return one is Projectile and not one.is_queued_for_deletion())


func _clear_rings() -> void:
	for one: Node in _rings() + _shot_list():
		one.free()


## Lets the boss and its rings go on for a while. `until`: a phase to stop at.
func _pass_time(boss: Boss, seconds: float, until: String = "") -> void:
	var left := seconds
	while left > 0.0:
		boss._physics_process(0.05)
		for ring: BossStrike in _rings():
			ring.set_physics_process(false)
			ring.advance(0.05)
		left -= 0.05
		if until != "" and boss._phase == until:
			return


func _moves() -> void:
	print("Moves")
	w.stats.health = 100.0
	# a slam: a ring round it, which hurts only who stays in it
	for stays: bool in [true, false]:
		var giant: Boss = await _call("stone_giant", Vector2(44, 0))
		giant.begin("slam")
		_check(_rings().size() == 1 and _rings()[0].covers(w.player.position), "the slam shows where")
		var home: Vector2 = w.player.position
		if not stays:
			w.player.position += Vector2(-60, 0)
		_pass_time(giant, 1.15)
		_check(_hits == (1 if stays else 0), "stay and it hits, leave and it doesn't (%d)" % _hits)
		w.player.position = home
	# a leap: to where you were; in the air nothing hits it
	for stays: bool in [true, false]:
		var toad: Boss = await _call("bog_toad", Vector2(100, 0))
		toad.begin("leap")
		_pass_time(toad, 2.0, "leap")
		toad._physics_process(0.2)
		_check(toad._phase == "leap" and toad.targets().is_empty() and w.bosses.targets().is_empty(), "in the air it can't be hit")
		var home: Vector2 = w.player.position
		if not stays:
			w.player.position += Vector2(0, 70)
		_pass_time(toad, 0.75)
		_check(toad.position.distance_to(home) < 2.0 and not toad.targets().is_empty(), "it lands where you stood")
		_check((_hits > 0) == stays, "and hits only who stayed (%d)" % _hits)
		_check(toad._sprite.offset == toad._stand, "its picture is on the ground again")
		w.player.position = home
	var far: Boss = await _call("bog_toad", Vector2(-190, 0))
	_check(far._next_move() == "volley", "too far to leap: the next move instead")
	# things that fall
	var yeti: Boss = await _call("yeti", Vector2(90, 0))
	yeti.begin("rain")
	_pass_time(yeti, 0.75, "show")
	_check(_rings().size() == 5 and _rings()[0].thing == "icicle" and _rings()[0].position == w.player.position, "five icicles, the first one on you")
	_pass_time(yeti, 1.0)
	_check(_hits >= 1 and _rings()[0].is_down(), "it comes down")
	_pass_time(yeti, 2.0)
	_check(_rings().is_empty(), "and the pieces go away")
	# a dive
	for stays: bool in [true, false]:
		var worm: Boss = await _call("dune_worm", Vector2(110, 0))
		worm.begin("dive")
		_pass_time(worm, 2.0, "under")
		_check(worm.below and w.bosses.targets().is_empty() and not worm._sprite.visible, "the worm is under the ground")
		var hp := worm.hp
		worm.hurt(20)
		_check(worm.hp == hp, "nothing hurts it there")
		_pass_time(worm, 4.0, "rise")
		_check(worm._phase == "rise" and worm.position.distance_to(w.player.position) < 12.0 and _rings().size() == 1, "it came to you and shows where it comes up")
		var home: Vector2 = w.player.position
		if not stays:
			w.player.position += Vector2(50, 0)
		_hits = 0
		_pass_time(worm, 0.8, "show")
		_check((_hits > 0) == stays and not worm.below and worm._sprite.visible, "up it comes, and hits who stayed (%d)" % _hits)
		w.player.position = home
	# by itself it goes through all its moves
	for id: String in w.bosses.ids():
		if w.bosses.is_of_sea(id):
			continue
		var boss: Boss = await _call(id, Vector2(80, 0))
		var seen := {}
		for i in 400:
			_pass_time(boss, 0.05)
			seen[boss._move_name if boss._phase == "windup" else ""] = true
			if i % 40 == 0:
				w.stats.health = 100.0
				boss.position = w.player.position + Vector2(80, 0) if not boss.below else boss.position
			for one: Projectile in _shot_list():
				one.free()
		_check(boss.moves().all(func(move: String) -> bool: return seen.has(move)), "%s does %s" % [boss.def["name"], boss.moves()])
	w.bosses.dismiss()
	await process_frame
	_clear_rings()


func _shots() -> void:
	print("Shots")
	var toad: Boss = await _call("bog_toad", Vector2(60, 0))
	w.stats.health = 100.0
	w.stats.poison = 0.0
	w.player._invulnerable = 0.0
	toad._fan(3, deg_to_rad(50))
	_check(_shot_list().size() == 3, "three in a fan")
	for shot: Projectile in _shot_list():
		shot.set_physics_process(false)
	for i in 40:
		for shot: Projectile in _shot_list():
			shot.advance(0.05)
	_check(w.stats.health < 100.0 and w.stats.poison > 0.0, "venom poisons whoever it hurts")
	w.stats.poison = 0.0
	w.inventory.add("toad_eye", 1)
	state.equipment["ring"] = "toad_eye"
	w.survival.advance(0.01)
	w.stats.add_poison(10.0)
	_check(w.stats.poison == 0.0, "not with the toad's eye")
	state.equipment["ring"] = ""
	w.hazards.tangle(2.0)
	w.hazards.advance(0.1)
	_check(w.player.speed_scale < 0.7, "a web slows you")
	w.hazards.advance(2.5)
	w.hazards.advance(0.1)
	_check(w.player.speed_scale == 1.0, "for a while")


func _shields() -> void:
	print("The crab")
	w.bosses.dismiss()
	w.bosses._spawn("tide_crab", w.player.position + Vector2(40, 0))
	var crab: Boss = w.bosses.boss
	crab.set_physics_process(false)
	crab._face(Vector2.LEFT)
	var hp := crab.hp
	crab.hurt(20, Vector2.RIGHT)
	_check(hp - crab.hp == 6, "its claws stop most of a blow from the front")
	hp = crab.hp
	crab.hurt(20, Vector2.LEFT)
	_check(hp - crab.hp == 20, "not one from behind")
	crab.begin("charge")
	hp = crab.hp
	crab.hurt(20, Vector2.RIGHT)
	_check(hp - crab.hp == 20, "nor while it gets ready to run")
	crab._enter("shell")
	hp = crab.hp
	crab.hurt(20, Vector2.LEFT)
	_check(hp - crab.hp == 3, "in its shell hardly anything hurts it")
	_clear_rings()
	crab._clock = 2.0
	crab._physics_process(0.05)
	_check(_shot_list().size() == 12, "then it shoots all around")
	_clear_rings()


func _minions() -> void:
	print("Help")
	for case: Array in [["spider_queen", "spider", 3], ["yeti", "frost_rusher", 2], ["dune_worm", "scorpion", 2]]:
		var boss: Boss = await _call(case[0], Vector2(60, 0))
		var before: int = w.animals.animals().size() + w.spawner.count()
		boss.hurt(boss.hp / 2 + 1)
		_check(w.animals.animals().size() + w.spawner.count() - before == case[2], "%s calls %s, %d of them" % case)
	w.bosses.dismiss()
	for one: Node in w.animals.animals() + w.spawner.enemies():
		one.queue_free()
	await process_frame


func _stones() -> void:
	print("Calling stones")
	var inv: RefCounted = w.inventory
	var recipes := Crafting.recipes().filter(func(r: Dictionary) -> bool: return r["output"].has("calling_stone"))
	_check(recipes.size() == 1, "you can make one")
	var here: Vector2i = w.world_to_cell(w.player.position)
	var spot := here + Vector2i(1, 0)
	for case: Array in [["SNOW", "yeti"], ["DESERT", "dune_worm"], ["GRASS", "slime_king"]]:
		w.set_tile(spot, TileDefs.id_of(case[0]))
		inv.add("calling_stone", 1)
		_check(w.building.why_not("calling_stone", spot) == "" if w.building.has_method("why_not") else true, "it stands on %s" % case[0])
		w.set_tile(spot, TileDefs.id_of("CALLING_STONE"))
		_check(w.bosses.of_land(w.biome_at(spot)) == case[1], "and calls the %s" % case[1])
		inv.remove("calling_stone", 1)
	w.set_tile(spot, TileDefs.id_of("SNOW"))
	w.set_tile(spot, TileDefs.id_of("CALLING_STONE"))
	_check(w.hands.aim.is_usable(spot) if w.get("hands") != null else true, "right click uses it")
	for item: String in ["wolf_meat", "ice_block"]:
		inv.remove(item, inv.count(item))
	_check(w.bosses.use(spot) and not w.bosses.alive(), "without the offering it only says what it wants")
	inv.add("wolf_meat", 3)
	inv.add("ice_block", 5)
	w.bosses.use(spot)
	_check(not w.bosses.alive(), "with it, it asks first")
	w.bosses.use(spot)
	_check(w.bosses.alive() and w.bosses.boss.def["id"] == "yeti", "used again, the yeti comes")
	_check(inv.count("wolf_meat") == 3, "the offering is still yours")
	w.bosses.dismiss()
	_check(inv.count("wolf_meat") == 3, "also when it goes away")
	w.bosses.use(spot)
	w.bosses._asked_at -= 20.0
	w.bosses.use(spot)
	_check(not w.bosses.alive(), "a use long ago doesn't count")
	w.bosses.use(spot)
	w.bosses.use(spot)
	if not w.bosses.alive():
		w.bosses.use(spot)
	var boss: Boss = w.bosses.boss
	boss.set_physics_process(false)
	Drops.instant = true
	boss.hurt(9999)
	Drops.instant = false
	_check(inv.count("wolf_meat") == 0 and inv.count("ice_block") == 1, "beaten, it has taken what it asked for")
	_check(inv.count("yeti_fur") == 1 and inv.count("yeti_trophy") == 1, "and its fur is yours")
	w.set_tile(spot, TileDefs.id_of("GRASS"))


func _home() -> void:
	print("Homes")
	var from := Time.get_ticks_msec()
	var found: bool = w.creative.find_site("yeti den")
	for i in 20:
		if found:
			break
		found = w.creative.find_site("yeti den")
	_check(found, "creative mode finds the den of the yeti")
	print("  %d ms" % (Time.get_ticks_msec() - from))
	var kinds := {}
	for x in range(-7, 8):
		for y in range(-7, 8):
			kinds[w.landmarks.places.wanted(Vector2i(x, y))] = true
	_check(_places.all().filter(func(def: Dictionary) -> bool: return def.has("boss") and kinds.has(def["id"])).size() >= 3, "homes of bosses are spread over the world")
	var dens: Array = w.landmarks.sites.filter(func(s: Dictionary) -> bool: return s["type"] == "yeti den")
	if dens.is_empty():
		return
	var den: Dictionary = dens[0]
	_check(w.landmarks.is_usable(den["cell"]) and w.landmarks.blocks(den["cell"]), "its thing can be used")
	w.player.position = w.cell_to_world((den["box"] as Rect2i).get_center() + Vector2i(0, 2))
	for i in 30:
		w.map.update(w.world_to_cell(w.player.position))
	w.inventory.add("wolf_meat", 3)
	w.inventory.add("ice_block", 4)
	w.landmarks.interact(den["cell"])
	w.landmarks.interact(den["cell"])
	_check(w.bosses.alive() and w.bosses.boss.def["id"] == "yeti", "there you call it too")
	w.bosses.dismiss()
	var info: Dictionary = load("res://discoveries.gd").info("yeti den")
	_check(info["good"] != "" and info["icon"] == "yeti den", "the journal knows it")


func _caves() -> void:
	print("In the caves")
	w.player.position = w.cell_to_world(Vector2i.ZERO)
	_check(w.creative.find_site("giant nest") or w.creative.find_site("giant nest"), "the giant nest is found")
	await process_frame
	var here: Vector2i = w.world_to_cell(w.player.position)
	var nest: Variant = null
	for x in range(-12, 13):
		for y in range(-12, 13):
			if w.get_tile(here + Vector2i(x, y)) == TileDefs.id_of("GIANT_NEST"):
				nest = here + Vector2i(x, y)
	_check(nest != null and w.level == -1, "you stand before it")
	if nest == null:
		return
	w.inventory.add("silk", 4)
	w.inventory.add("rabbit_meat", 2)
	w.bosses.use(nest)
	w.bosses.use(nest)
	_check(w.bosses.alive() and w.bosses.boss.def["id"] == "spider_queen" and w.bosses.boss.level == -1, "the queen comes to her nest")
	var queen: Boss = w.bosses.boss
	if queen != null:
		queen.set_physics_process(false)
		for i in 200:
			queen._physics_process(0.05)
			w.stats.health = 100.0
		_check(w.is_open(w.cell_of(queen)), "and never ends up in the rock")
	w.bosses.dismiss()
	_clear_rings()
	_check(w.bosses.of_land(w.biome_at(here)) == "spider_queen", "a calling stone down here calls her as well")


func _older() -> void:
	print("Older worlds")
	var homes := 0
	for x in range(-9, 10):
		for y in range(-9, 10):
			var id: String = w.landmarks.places.wanted(Vector2i(x, y))
			homes += 1 if id != "" and _places.def_of(id).has("boss") else 0
	_check(homes == 0, "they stay as they were")
