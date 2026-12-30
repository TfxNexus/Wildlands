extends SceneTree
## Life between places (2.8, D-131): herds, birds, butterflies, frogs, travellers and fishing boats.
## Run: godot --headless --path . -s tests/life_test.gd

var _failures := 0
var _world
# loaded in _run(): classes that know GameState can't be named here
var _boats
var _small


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	_failures += int(not ok)


func _initialize() -> void:
	_run.call_deferred()


func _live(seconds: float) -> void:
	for i in int(seconds * 20.0):
		for one in _world.small_life.all():
			one.live(0.05)


## A lake in a meadow, big enough for a boat, around a cell far from everything.
func _meadow(middle: Vector2i) -> void:
	for x in range(-34, 35):
		for y in range(-22, 23):
			var lake := x >= 8 and x <= 30 and absi(y) <= 8
			_world._grid[middle + Vector2i(x, y)] = _world.T.WATER if lake else _world.T.GRASS
	_world._depth.clear()


func _run() -> void:
	_boats = load("res://boatman.gd")
	_small = load("res://small_life.gd")
	SaveSystem.base = "user://life_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://life_test.cfg"
	Totals.path = "user://life_test_totals.json"
	load("res://homes.gd").enabled = false
	_world = load("res://main.tscn").instantiate()
	_world.world_seed = 12345
	root.add_child(_world)
	await process_frame
	for node in [_world.spawner, _world.animals, _world.water_life, _world.small_life, _world.wayfarers]:
		node.enabled = false
	_world.clock.running = false
	_world.clock.set_clock(2, 0.4)
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	for i in 700:
		_world.map.update(here)
	_world.set_process(false)
	_meadow(here)
	_world.landmarks._cleared.clear()

	print("Herds")
	var stag: Node2D
	for x in range(-12, -4):
		if stag == null:
			stag = _world.animals.spawn_at(here + Vector2i(x, 8), "stag")
	_world.animals._bring_herd(stag, _world.cell_of(stag))
	var herd: Array = stag.herd
	_check(herd.size() >= 3 and herd.all(func(one: Node2D) -> bool: return one.herd == herd), "a stag comes with deer: %d" % herd.size())
	_check(_world.animals._crowd() == 2, "a herd counts as two")
	herd[1]._startle()
	_check(herd.all(func(one: Node2D) -> bool: return one._scared > 0.0), "when one runs, all run")
	herd[1].hurt(99)
	await process_frame
	stag._startle()
	_check(is_instance_valid(stag), "the rest get on without one that is gone")
	var kinds := {}
	for i in 200:
		kinds[_world.animals.kind_for("grassland")] = true
		kinds[_world.animals.kind_for("forest")] = true
	_check(kinds.size() == 3 and kinds.has("stag") and not kinds.has("deer"), "stags live in meadows and forests: %s" % [kinds.keys()])
	_check(ItemDefs.food_value("cooked_venison") > ItemDefs.food_value("venison"), "venison can be cooked")

	print("Small life")
	var life = _world.small_life
	var rows := {}
	for def: Dictionary in _small.kinds():
		rows[def["row"]] = def["does"]
	_check(rows.size() == _small.kinds().size(), "every kind has a row of its own")
	for biome in ["grassland", "forest", "swamp", "beach", "snow", "mountains", "desert"]:
		_check(not _small.living(biome, false).is_empty(), "something lives in: " + biome)
	_check(_small.living("forest", true).all(func(def: Dictionary) -> bool: return def["does"] == "frog"), "only frogs are up at night")
	var birds: Array = life.bring(_small.kind("sparrow"), here + Vector2i(-8, 0))
	_check(birds.size() >= 1 and birds.all(func(one: Node2D) -> bool: return absf(one.position.x - ViewZoom.centre_of(_world).x) > ViewZoom.half_view().x), "birds come from outside the view")
	_live(14.0)
	_check(birds.all(func(one: Node2D) -> bool: return one.state == "ground" and one.high < 6.0), "and land")
	_check(birds.all(func(one: Node2D) -> bool: return one.position.distance_to(_world.cell_to_world(here + Vector2i(-8, 0))) < 90.0), "where they wanted to")
	life.startle(birds[0], _world.player.position)
	_check(birds.all(func(one: Node2D) -> bool: return one.state == "leave"), "all of them fly up together")
	_live(1.0)
	_check(birds[0].high > 30.0 and birds[0].z_index == 7, "over the trees")
	life.clear()
	await process_frame
	var frogs: Array = life.bring(_small.kind("green frog"), here + Vector2i(7, 0))
	_live(1.0)
	_check(not frogs.is_empty() and frogs[0].state == "ground" and _world.is_open(_world.cell_on(frogs[0].position, 0)), "a frog climbs out of the water")
	frogs[0].leave(_world.player.position)
	_live(0.5)
	_check(frogs[0].state == "splash", "and jumps back in when you come")
	_live(1.0)
	await process_frame
	_check(not is_instance_valid(frogs[0]), "and is gone")
	var flutter: Array = life.bring(_small.kind("yellow butterfly"), here + Vector2i(-6, -6))
	_live(60.0)
	_check(flutter.all(func(one: Node2D) -> bool: return one.position.distance_to(_world.cell_to_world(here + Vector2i(-6, -6))) < 130.0), "butterflies stay about their place")
	_check(life.pass_over() >= _small.FLOCK[0], "a flock passes")
	life.clear()
	await process_frame
	var found := 0
	for i in 60:
		found += int(life.look_for_a_place())
		await process_frame
	var counts := {}
	for one: Node2D in life.all():
		counts[one.def["does"]] = int(counts.get(one.def["does"], 0)) + 1
	_check(found > 0 and counts.has("bird"), "they find a place by themselves: %s" % counts)
	_check(counts.keys().all(func(does: String) -> bool: return counts[does] < ViewZoom.crowd(_small.MOST[does]) + 6), "but not too many")
	_world.level = -1
	life._process(0.1)
	await process_frame
	_check(life.all().is_empty(), "nothing of it underground")
	_world.level = 0

	print("On the road")
	var roads: Dictionary = _world.landmarks.roads.cells
	roads.clear()
	for x in range(-30, 31):
		roads[here + Vector2i(x, 12)] = true
	var trader: Node2D = _world.wayfarers.spawn_near("travelling trader")
	_check(trader != null and trader._path.size() > 20 and _world.people.guests().has(trader), "a trader walks the road: %d tiles" % trader._path.size())
	var mules: Array = _world.get_children().filter(func(n: Node) -> bool: return n.get("master") == trader)
	_check(mules.size() == 1, "with a mule")
	var from: Vector2 = trader.position
	var on_road := true
	for i in 200:
		trader._physics_process(0.05)
		mules[0]._physics_process(0.05)
		on_road = on_road and roads.has(_world.cell_on(trader.position, 0))
	_check(trader.position.distance_to(from) > 100.0 and on_road, "and stays on it")
	var gap: float = mules[0].position.distance_to(trader.position)
	_check(gap > 14.0 and gap < 40.0, "the mule keeps close behind: %.0f px" % gap)
	for i in 2400:
		trader._physics_process(0.05)
	_check(roads.has(_world.cell_on(trader.position, 0)), "at the end of the road they turn round")
	_check(_world.favors.say(trader).contains(trader.called) and _world.favors.request(trader).is_empty(), "they say who they are, and ask for nothing")
	_check(not _world.favors.offers(trader).is_empty(), "and trade")
	trader.queue_free()
	await process_frame
	await process_frame
	_check(not is_instance_valid(mules[0]), "the mule leaves with them")
	_world.people.look_around()
	_check(_world.people.guests().is_empty(), "nobody is left on the list")

	print("On the water")
	var boat: Node2D = _world.wayfarers.spawn_near("fishing boat")
	_check(boat != null and _boats.fits(_world, _world.cell_on(boat.position, 0)), "a boat has room around it")
	var afloat := true
	var start: Vector2 = boat.position
	var far := 0.0
	for i in 3000:
		boat._physics_process(0.05)
		far = maxf(far, boat.position.distance_to(start))
		afloat = afloat and _world.get_tile(_world.cell_on(boat.position, 0)) == _world.T.WATER
	_check(afloat and far > 40.0, "it rows about and never lands: %.0f px" % far)
	_check(boat.part == "work", "and fishes")
	_world.player.boating = true
	_world.player.position = boat.position + Vector2(4, 6)
	for i in 60:
		boat._physics_process(0.05)
	_check((boat.position - _world.player.position).abs().y >= _boats.GIVE_WAY.y - 4.0 or (boat.position - _world.player.position).abs().x >= _boats.GIVE_WAY.x - 4.0, "it makes way for your raft")
	_world.clock.set_clock(2, 0.85)
	boat._physics_process(0.05)
	_check(boat.is_home_time(), "in the evening it goes home")
	_world.player.boating = false

	print("Creative mode")
	var ids: Array = load("res://creative_menu.gd").creatures(_world).map(func(entry: Array) -> String: return entry[0])
	for id: String in ["stag", "deer", "robin", "green frog", "travelling trader", "patrol", "fishing boat"]:
		_check(id in ids and load("res://creative_pictures.gd").creature(id) != null, "is in the panel: " + id)
	_check(_world.creative.clear_kind("fishing boat") == 1, "and can be taken away")

	SaveSystem.delete()
	print("RESULT: " + ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(_failures)
