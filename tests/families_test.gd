extends SceneTree
## Enemy families and their roles (3.3, D-157).
##   godot --headless --path . -s tests/families_test.gd

var _failed := 0
var _w: Node2D
var _here: Vector2i
var _hits := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://families_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://families_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://families_test_totals.json"
	_w = load("res://main.tscn").instantiate()
	_w.world_seed = 12345
	root.add_child(_w)
	await process_frame
	await process_frame
	_w.spawner.enabled = false
	_w.animals.enabled = false
	_w.water_life.enabled = false
	_w.survival.set_process(false)
	_w.set_process(false)
	_here = _w.world_to_cell(_w.player.position)
	for x in range(-14, 15):
		for y in range(-9, 10):
			_w.set_place(_here + Vector2i(x, y), [_w.T.GRASS, -1, -1])
	_w.player.position = _w.cell_to_world(_here)
	_w.player.set_physics_process(false)
	_w.spawner.enemy_touched_player.connect(func(_amount: float, _from: Vector2) -> void: _hits += 1)
	_data_is_whole()
	_rusher()
	_guard()
	_healer()
	_digger()
	_together()
	_saving()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(1 if _failed > 0 else 0)


func _data_is_whole() -> void:
	print("Families")
	_check(Families.ids().size() == 25, "five families of five roles")
	for family: Dictionary in Families.all():
		for role: String in Families.ROLES:
			var id := Families.id_of(family, role)
			_check(ResourceLoader.exists(Creature.SHEETS % id) and Families.name_of(id) != "" and Families.role(id) == role, "%s has a picture and a name" % id)
		_check(not DropTables.roll(family["loot"]) == null and not (ItemDefs.load_json("res://data/drops.json")["tables"] as Dictionary).get(family["loot"], []).is_empty(), "%s drops things" % family["id"])
	for biome: String in ["grassland", "forest", "swamp", "snow", "mountains", "desert", "beach", "cave"]:
		_check(Families.all().filter(func(one: Dictionary) -> bool: return biome in one["biomes"]).size() == 1, "%s has one family" % biome)
	var seen := {}
	for i in 300:
		for role in Families.pack(Families.pack_size(0), 0):
			seen[role] = true
		var big := Families.pack(4, 20)
		if not "rusher" in big or big.count("healer") > 1 or big.count("guard") > 1:
			seen["wrong"] = true
	_check(seen.keys().all(func(role: String) -> bool: return role in ["rusher", "shooter"]), "the first nights are simple, and no pack is out of balance")


func _one(id: String, step: Vector2) -> Enemy:
	var one: Enemy = _w.spawner.spawn_kind(_here + Vector2i((step / 16.0).round()), id)
	one.position = _w.player.position + step
	one.set_physics_process(false)
	return one


func _clear() -> void:
	_w.spawner.despawn_all()
	for one: Enemy in _w.spawner.enemies():
		one.free()
	_w.spawner._enemies.clear()
	_w.stats.health = 100.0
	_hits = 0


func _rusher() -> void:
	print("Rusher")
	var one: Foe = _one("thorn_rusher", Vector2(60, 0))
	one._dash = 0.0
	one.think(0.05)
	_check(one._crouch > 0.5 and one._heading(Vector2(-60, 0)) == Vector2.ZERO, "crouches first, and stands still for it")
	var from := one.position
	one.think(0.3)
	_check(one.position == from, "there is time to step aside")
	for i in 30:
		one.think(0.03)
	_check(_hits == 1, "then the dash hits once")
	_clear()
	one = _one("thorn_rusher", Vector2(60, 0))
	one._dash = 0.0
	one.think(0.05)
	_w.player.position += Vector2(0, 30)
	for i in 30:
		one.think(0.04)
	_check(_hits == 0, "and misses who stepped aside")
	_w.player.position = _w.cell_to_world(_here)
	_clear()


func _guard() -> void:
	print("Guard")
	var one: Foe = _one("frost_guard", Vector2(20, 0))
	one._face(Vector2.LEFT)
	one.hp = 40
	one.max_hp = 40
	one.hurt(8, Vector2.RIGHT)
	_check(one.hp == 38, "the shield stops three quarters from the front (%d)" % one.hp)
	one.hurt(8, Vector2.LEFT)
	_check(one.hp == 30, "nothing from behind (%d)" % one.hp)
	one._turn_left = 0.0
	one._face(Vector2.LEFT)
	_w.weapons.stun(one, 1.0)
	one.hurt(8, Vector2.RIGHT)
	_check(one.hp == 22, "a dazed guard drops it (%d)" % one.hp)
	_w.weapons._stunned.clear()
	one._turn_left = 0.0
	one._face(Vector2.LEFT)
	one._face(Vector2.RIGHT)
	_check(one.looks_away(Vector2.RIGHT, 0.9), "turns round")
	one._face(Vector2.LEFT)
	_check(one.looks_away(Vector2.RIGHT, 0.9), "but not at once again")
	_clear()


func _healer() -> void:
	print("Healer")
	var healer: Foe = _one("dust_healer", Vector2(80, 0))
	var hurt := _one("dust_rusher", Vector2(50, 0))
	healer.pack = [healer, hurt]
	hurt.pack = healer.pack
	hurt.max_hp = 10
	hurt.hp = 3
	healer._mend = 0.0
	healer.think(0.05)
	_check(healer._mending > 0.9, "a light grows in its staff first")
	healer.hurt(1, Vector2.RIGHT)
	_check(healer._mending == 0.0 and hurt.hp == 3, "a blow breaks it off")
	healer._mend = 0.0
	healer.think(0.05)
	healer.think(1.1)
	_check(hurt.hp == 6, "then it heals (%d)" % hurt.hp)
	_check(healer._heading(Vector2(-40, 0)).x > 0.0, "keeps away from you")
	hurt.hp = 10
	healer._mend = 0.0
	healer.think(0.05)
	_check(healer._mending <= 0.0, "and doesn't when nobody is hurt")
	_clear()


func _digger() -> void:
	print("Digger")
	var one: Foe = _one("delve_digger", Vector2(100, 0))
	one._dig = 0.0
	one.think(0.05)
	_check(one._way == Foe.Way.SINKING, "goes down")
	one._tunnel(0.4)
	_check(one.below and not one in _w.creatures(), "nothing can hit it down there")
	var before := one.hp
	one.hurt(5, Vector2.RIGHT)
	_check(one.hp == before, "nor hurt it")
	var steps := 0
	while one._way == Foe.Way.UNDER and steps < 200:
		one._tunnel(0.03)
		steps += 1
	_check(one._way == Foe.Way.RISING and one.position.distance_to(_w.player.position) < 14.0 and _hits == 0, "the ground shakes beside you first")
	one._tunnel(0.8)
	_check(_hits == 1 and not one.below and one in _w.creatures(), "then it comes up and hits")
	one._way = Foe.Way.RISING
	one._way_left = 0.5
	one.position = _w.player.position + Vector2(40, 0)
	one._tunnel(0.6)
	_check(_hits == 1, "stepping off the mound is enough")
	one.position = _w.player.position + Vector2(100, 0)
	for y in range(-3, 4):
		_w.set_tile(_here + Vector2i(4, y), _w.T.WALL)
	one._dig = 0.0
	one.think(0.05)
	one._tunnel(0.4)
	steps = 0
	while one._way == Foe.Way.UNDER and steps < 200:
		one._tunnel(0.03)
		steps += 1
	_check(one.position.x > _w.cell_to_world(_here + Vector2i(4, 0)).x and _w.bodies.creature_can_go(one, one.position), "a wall goes deep enough to stop it")
	for y in range(-3, 4):
		_w.set_tile(_here + Vector2i(4, y), _w.T.GRASS)
	_clear()


func _together() -> void:
	print("Together")
	var pack: Array[Enemy] = _w.spawner.spawn_pack(_here + Vector2i(9, 0), Families.of_biome("forest"), Families.ROLES)
	_check(pack.size() == 5 and pack.all(func(one: Enemy) -> bool: return one.pack.size() == 5), "a pack comes together")
	for one in pack:
		one.set_physics_process(false)
	var shooter: Foe = pack[1]
	var guard: Foe = pack[3]
	guard.position = _w.player.position + Vector2(90, 0)
	shooter.position = _w.player.position + Vector2(90, 40)
	_check(shooter._heading(_w.player.position - shooter.position).y < 0.0, "a shooter gets behind the guard")
	guard.position = shooter.position + Vector2(20, 10)
	_check(guard._heading(_w.player.position - guard.position).x < 0.0, "and the guard steps before the shooter")
	pack[0].position = _w.player.position + Vector2(100, -100)
	for one: Enemy in pack.slice(1):
		one.position = _w.player.position + Vector2(200, 0)
	_check(pack[0]._heading(_w.player.position - pack[0].position).length() < 0.6, "a rusher far ahead waits for the others")
	_clear()
	for id: String in Families.ids():   # each of them for a while, for real
		var one := _one(id, Vector2(48, 20))
		if one is Foe:
			one._dig = 0.2
		for i in 160:
			if not is_instance_valid(one) or one.is_dying():
				break
			one._physics_process(0.05)
		_check(_hits > 0 or one.role_name() in ["shooter", "healer"], "%s gets to you (%d)" % [id, _hits])
		for shot in _w.get_children().filter(func(n: Node) -> bool: return n is Projectile):
			shot.free()
		_clear()


func _saving() -> void:
	print("Saving")
	var pack: Array[Enemy] = _w.spawner.spawn_pack(_here + Vector2i(8, 0), Families.of_biome("snow"), ["rusher", "guard"])
	_one("slime", Vector2(-90, 0))
	_one("delve_digger", Vector2(-100, 30))
	_one("delve_guard", Vector2(-100, -30))
	var looks: Array = _w.spawner.enemies().map(func(one: Enemy) -> String: return one.look())
	_w._saver.save()
	var state: Node = root.get_node("GameState")
	_check(pack.size() == 2 and state.enemies.size() == 5 and state.enemies[2].size() == 4, "a slime alone is saved as before")
	_clear()
	_check(state.load_game() == "" and state.enemies.size() == 5, "the save can be read")
	_w._saver.restore_campfires_and_slimes()
	var back: Array = _w.spawner.enemies()
	_check(back.map(func(one: Enemy) -> String: return one.look()) == looks, "everyone is who they were")
	_check(back[0].pack.size() == 2 and back[1] in back[0].pack and back[3].pack.is_empty() and back[4].pack.is_empty(), "and the pack is still a pack")
	_clear()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
