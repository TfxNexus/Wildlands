extends SceneTree
## Every region of the caves and the Deeps has three creatures of its own (2.7, D-121).
##   godot --headless --path . -s tests/cave_creatures_test.gd

var state: Node
var w: Node2D
var failed := 0
var hits := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failed += 1


func _run() -> void:
	state = root.get_node("GameState")
	SaveSystem.base = "user://test_cavelife_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_cavelife.cfg"
	Totals.path = "user://test_cavelife_totals.json"
	Drops.instant = true
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.spawner.enabled = false
	w.animals.enabled = false
	w.water_life.enabled = false
	w.survival.set_process(false)
	_homes()
	await _spawning()
	_sleepers()
	_shooters()
	_loot()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	quit(mini(failed, 1))


func _homes() -> void:
	print("Homes")
	var all := {}
	for region: String in CaveRegions.NAMES + CaveRegions.DEEP_NAMES:
		var kinds := {}
		for i in 80:
			kinds[w.animals.kind_for("cave", region)] = true
		_check(kinds.size() == 3, "%s: %s" % [region, ", ".join(kinds.keys())])
		for kind: String in kinds:
			_check(not all.has(kind), "%s lives nowhere else" % kind)
			all[kind] = true
	var old := {}
	for i in 80:
		old[w.animals.kind_for("cave")] = true
	_check(old.size() == 2 and old.has("bat") and old.has("spider"), "caves without regions keep bats and spiders")
	_check(w.animals.kind_for("grassland") in ["rabbit", "stag", "horse"] and w.animals.kind_for("snow") == "wolf", "nothing changed on the surface")


func _spawning() -> void:
	print("They come by themselves")
	for region: String in CaveRegions.NAMES + CaveRegions.DEEP_NAMES:
		w.creative.find_site(region.to_lower())
		await process_frame
		var here: Vector2i = w.world_to_cell(w.player.position)
		_check(w.animals.region_at(here) == region, "you are in %s" % region)
		w.animals.enabled = true
		for i in 60:
			w.animals._timer = 99.0
			w.animals._process(0.0)
			if not w.animals.animals().is_empty():
				break
		w.animals.enabled = false
		var one: Animal = null if w.animals.animals().is_empty() else w.animals.animals()[0]
		_check(one != null and one.def["region"] == w.animals.region_at(w.cell_of(one)), "%s: %s" % [region, one.def["id"] if one else "nobody came"])
		_clear()


func _clear() -> void:
	for one: Animal in w.animals.animals():
		one.free()
	w.animals._animals.clear()


## One beside you on open floor, that moves only when told.
func _beside(kind: String, away: float) -> Animal:
	_clear()
	var here: Vector2i = w.world_to_cell(w.player.position)
	for x in range(-9, 10):
		for y in range(-4, 5):
			w.set_tile(here + Vector2i(x, y), w.T.CAVE_FLOOR)
	var one: Animal = w.animals.spawn_at(here + Vector2i(5, 0), kind)
	one.set_physics_process(false)
	one.position = w.player.position + Vector2(away, 0)
	return one


func _sleepers() -> void:
	print("Sleepers")
	for kind: String in ["rock_golem", "ice_golem", "sand_worm", "capling", "sporeling", "stone_guard"]:
		var one := _beside(kind, 60.0)
		var from := one.position
		for i in 20:
			one._physics_process(0.1)
		_check(one.asleep and one.position == from and not one._shows_bar(), "%s sleeps and shows nothing" % kind)
		_check(int(one._sprite.region_rect.position.x) / one._cell == 14, "and looks like a part of the cave")
		one.position = w.player.position + Vector2(25, 0)
		one._physics_process(0.1)
		_check(not one.asleep and one.position == w.player.position + Vector2(25, 0), "it wakes, and takes a moment")
		for i in 12:
			one._physics_process(0.1)
		_check(one.position.x < w.player.position.x + 25.0 or one.is_attacking(), "then it comes")
		one = _beside(kind, 60.0)
		one.hurt(1, Vector2.RIGHT)
		_check(not one.asleep, "a hit wakes it")


func _shooters() -> void:
	print("Shooters")
	for kind: String in ["toad", "wisp"]:
		var one := _beside(kind, 80.0)
		one._physics_process(0.05)
		_check(one.is_attacking() and _globs().is_empty(), "%s winds up first" % kind)
		for i in 10:
			one._physics_process(0.05)
		_check(_globs().size() == 1 and _globs()[0].colour == Color(one.def["shot"]), "then one glob flies, in its colour")
		w.player.set("_invulnerable", 0.0)   # a sleeper just hit you
		var health: float = w.stats.health
		for i in 60:
			for glob: Projectile in _globs():
				glob.advance(0.05)
		_check(w.stats.health < health, "and hits you")
		for glob: Projectile in _globs():
			glob.free()
		w.stats.health = 100.0
		one = _beside(kind, 20.0)
		one._hit_cd = 9.0
		one._physics_process(0.1)
		_check(one.position.x > w.player.position.x + 20.0, "it backs off when you are close")
		one = _beside(kind, 80.0)
		w.set_tile(w.world_to_cell(w.player.position) + Vector2i(2, 0), w.T.CAVE_WALL)
		one._physics_process(0.05)
		_check(not one.is_attacking(), "it doesn't shoot at rock")


func _globs() -> Array:
	return w.get_children().filter(func(n: Node) -> bool: return n is Projectile and not n.is_queued_for_deletion())


func _loot() -> void:
	print("Loot and panel")
	var tables: Dictionary = ItemDefs.load_json("res://data/drops.json")["tables"]
	var listed: Array = load("res://creative_menu.gd").creatures(w).map(func(row: Array) -> String: return row[0])
	for def: Dictionary in ItemDefs.load_json(AnimalSpawner.PATH):
		if def["biome"] != "cave":
			continue
		var id: String = def["id"]
		_check(tables.has(id) and not (tables[id] as Array).is_empty() and id in listed, "%s leaves something and is in the panel" % id)
		var one := _beside(id, 60.0)
		_check(one.has_node("ContactShadow") or one.get_child_count() >= 2, "%s can be placed" % id)
		if def["behaviour"] == "flee":
			_check(not one.hunts() and def["damage"] == 0, "and is harmless")
	_clear()
