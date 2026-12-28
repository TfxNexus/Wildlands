extends SceneTree
## Water creatures (2.0): shoals, turtles, jellyfish and sharks.
##   godot --headless --path . -s tests/water_life_test.gd

const FISH := ["fish", "trout", "catfish", "sardine", "tuna", "cave_fish"]

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Drops.instant = true  # loot goes straight to the bag; drops_test.gd covers the ground
	SaveSystem.base = "user://water_life_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://water_life_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://water_life_test_totals.json"

	print("Which creatures live where")
	var ids := func(water: String, depth: int) -> Array:
		return WaterLife.options(water, depth).map(func(e: Dictionary) -> String: return e["id"])
	_check(ids.call("pond", 1) == ["shoal"], "ponds only have shoals")
	_check("turtle" in ids.call("sea", 1) and not "shark" in ids.call("sea", 1), "turtles near the coast, no sharks")
	_check("shark" in ids.call("sea", 99) and "jellyfish" in ids.call("sea", 99), "sharks and jellyfish out at sea")
	_check(WaterLife.pick(WaterLife.options("sea", 99), 0.0) == "shoal", "picks by weight")
	_check(WaterLife.pick([]) == "", "nothing to pick in no water")

	var w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	w.spawner.despawn_all()
	w.animals.set_process(false)
	for a: Node in w.animals.animals():
		a.queue_free()
	var life: WaterLife = w.water_life

	# a lake east of the player, 30 tiles wide; the player stands on its west shore
	var here: Vector2i = w.world_to_cell(w.player.position)
	for y in range(-16, 17):
		w.set_tile(here + Vector2i(0, y), TileDefs.id_of("GRASS"))
		for x in range(1, 31):
			w.set_tile(here + Vector2i(x, y), w.T.WATER)
	w._depth.clear()  # measured again for the painted lake
	var middle: Vector2i = here + Vector2i(16, 0)
	_check(w.water_depth(middle) == 99, "the middle of the lake is deep")

	print("Appearing")
	for c in life.all():
		c.free()
	for i in 20:
		life._timer = WaterLife.SPAWN_INTERVAL
		life._process(0.0)
		if not life.all().is_empty():
			break
	_check(not life.all().is_empty(), "creatures appear in nearby water")
	_check(life.all().all(func(c: WaterCreature) -> bool: return w.get_tile(w.world_to_cell(c.position)) == w.T.WATER),
		"only in the water")
	life.set_process(false)
	for c in life.all():
		c.free()

	print("Spawning")
	_check(life.spawn_at(here, "shark") == null, "nothing spawns on land")
	_check(life.spawn_at(here + Vector2i(1, 0), "shark") == null, "sharks keep out of the shallows")
	var shark: WaterCreature = life.spawn_at(middle, "shark")
	_check(shark != null, "a shark spawns in deep water")
	shark.set_physics_process(false)
	_check(w.creatures().has(shark), "a shark can be hit")
	var shoal: WaterCreature = life.spawn_at(here + Vector2i(5, 8), "shoal")
	_check(shoal != null and not w.creatures().has(shoal), "a shoal can't be hit")
	shoal.set_physics_process(false)

	print("Shark")
	w.player.position = w.ground.map_to_local(middle + Vector2i(3, 0))
	w.player.set_boating(true)
	w.stats.health = 100.0
	w.player._invulnerable = 0.0
	for i in 80:
		shark.advance(0.05)
		if w.stats.health < 100.0:
			break
	_check(w.stats.health < 100.0, "a shark hunts the raft and bites")
	_check(shark._retreat > 0.0, "and swims off after a bite")

	w.player.set_boating(false)
	w.player.position = w.ground.map_to_local(here)
	w.player._invulnerable = 0.0
	w.stats.health = 100.0
	shark.position = w.ground.map_to_local(here + Vector2i(4, 0))
	shark._retreat = 0.0
	for i in 80:
		shark.advance(0.05)
	_check(w.stats.health == 100.0, "on land you are safe from it")
	_check(shark.can_swim(shark.position), "it never leaves deep enough water")

	w.player.set_boating(true)
	w.player.position = w.ground.map_to_local(middle)
	shark.position = w.player.position + Vector2(12, 0)
	w.player.facing = Vector2i(1, 0)
	var hits: int = w._on_player_attacked()
	_check(hits >= 1 and shark.hp < shark.max_hp, "a swing from the raft hits it")
	var meat: int = w.inventory.count("shark_meat")
	shark.hurt(999, Vector2.RIGHT)
	_check(w.inventory.count("shark_meat") >= meat + 3, "a shark gives meat")

	print("Jellyfish and turtle")
	var jelly: WaterCreature = life.spawn_at(middle + Vector2i(0, 6), "jellyfish")
	jelly.set_physics_process(false)
	w.player.position = jelly.position + Vector2(6, 0)
	w.player._invulnerable = 0.0
	w.stats.health = 100.0
	w.stats.poison = 0.0
	jelly.advance(0.05)
	_check(w.stats.health == 100.0 and jelly.is_attacking(), "a jellyfish gathers itself first")
	jelly.advance(0.45)
	_check(w.stats.health < 100.0 and w.stats.poison > 0.0, "a jellyfish stings and poisons the raft")

	var turtle: WaterCreature = life.spawn_at(middle + Vector2i(-6, -8), "turtle")
	turtle.set_physics_process(false)
	w.player.position = turtle.position + Vector2(-20, 0)
	var gap := turtle.position.distance_to(w.player.position)
	for i in 20:
		turtle.advance(0.05)
	_check(turtle.position.distance_to(w.player.position) > gap, "a turtle swims away")
	_check(turtle.damage == 0.0, "turtles never hurt you")

	print("Fishing a shoal")
	w.player.set_boating(false)
	w.player.position = w.ground.map_to_local(here)
	var count := func() -> int:
		var n := 0
		for id: String in FISH:
			n += w.inventory.count(id)
		return n
	var before: int = count.call()
	w.fishing.start(here + Vector2i(5, 8), w.player.position)
	w.fishing.cancel()
	w._gathering.on_fishing_finished(false)
	_check(count.call() == before + 2, "a cast at a shoal always bites, two fish")
	_check(shoal.is_dying(), "the shoal scatters")
	w._gathering.on_fishing_finished(false)
	_check(count.call() == before + 2, "with no shoal, a miss is still a miss")

	print("Creative")
	w.player.position = w.ground.map_to_local(here)
	var many := life.all().size()
	_check(w.creative.spawn("turtle") and life.all().size() == many + 1, "Spawn > Turtle puts one in the water")
	_check(w.creative.spawn("shark"), "Spawn > Shark finds deep enough water")
	w.creative.clear_enemies()
	_check(life.all().all(func(c: WaterCreature) -> bool: return c.is_dying()), "Remove all creatures clears the water")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
