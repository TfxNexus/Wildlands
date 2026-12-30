extends SceneTree
## Fields: hoe, watering, seeds, growth and harvest (2.9, D-133).
## Run: godot --headless --path . -s tests/farm_test.gd

var _failures := 0
var _world
var _state: Node
# loaded in _run(): classes that know GameState can't be named here
var _farms


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	_failures += int(not ok)


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _hold(id: String) -> void:
	if _world.inventory.count(id) == 0:
		_world.inventory.add(id, 1)
	for i in _world.inventory.slots.size():
		var stack: Variant = _world.inventory.slots[i]
		if stack != null and stack[0] == id:
			if i >= 9:   # into the hotbar
				_world.inventory.slots[i] = _world.inventory.slots[0]
				_world.inventory.slots[0] = stack
				i = 0
			_world.inventory.select(i)
			return


func _tile(named: String) -> int:
	return TileDefs.id_of(named)


func _run() -> void:
	_farms = load("res://farm.gd")
	_state = root.get_node("GameState")
	SaveSystem.base = "user://farm_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://farm_test.cfg"
	Totals.path = "user://farm_test_totals.json"
	GameSettings.load_once()
	root.size = Vector2i(1440, 810)

	print("Crops")
	var bad := []
	for crop: Dictionary in _farms.crops().values():
		for id: String in [crop["id"], crop["seed"]] + crop["gives"].map(func(g: Dictionary) -> String: return g["item"]):
			if not ItemDefs.has_item(id):
				bad.append(id)
		if not crop.has("again") and not crop["gives"].any(func(g: Dictionary) -> bool: return g["item"] == crop["seed"] and int(g["min"]) >= 1):
			bad.append(crop["id"] + " loses its seeds")
	_check(bad.is_empty(), "every crop has its items and gives seeds back %s" % [bad])
	var all: Array = _farms.crops().values()
	var trees := all.filter(func(c: Dictionary) -> bool: return c.has("tree"))
	var flowers := all.filter(func(c: Dictionary) -> bool: return c.has("flower"))
	_check(trees.size() == 6 and flowers.size() == 6 and all.size() == 24, "twelve crops, six fruit trees, six flowers")
	_check(load("res://assets/art/crops.png").get_size() == Vector2(320, 32 * 18) and load("res://assets/art/orchard.png").get_size() == Vector2(640, 64 * 6), "each has its ten pictures")
	bad = all.filter(func(c: Dictionary) -> bool: return ItemDefs.info(c["seed"]) != _farms.liking(c["id"]) or not c["soil"] in _farms.SOILS or c["lands"].size() != 2)
	_check(bad.is_empty(), "the seeds say where they grow best %s" % [bad.map(func(c: Dictionary) -> String: return c["id"])])
	for land: String in ["grassland", "forest", "beach", "desert", "snow", "swamp", "mountains"]:
		_check(all.filter(func(c: Dictionary) -> bool: return land in c["lands"]).size() >= 4, "%s suits at least four plants" % land)

	load("res://homes.gd").enabled = false
	_world = load("res://main.tscn").instantiate()
	_world.world_seed = 12345
	root.add_child(_world)
	await _frames(5)
	_world.spawner.enabled = false
	_world.animals.enabled = false
	_world.clock.running = false
	_world.set_process(false)   # time only passes when the test says so
	Drops.instant = true
	var farm = _world.farm
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	for x in range(-3, 4):
		for y in range(-3, 4):
			_world.set_place(here + Vector2i(x, y), [_tile("GRASS"), WorldData.NOTHING, WorldData.NOTHING])
	var cell := here + Vector2i(1, 0)

	print("Hoe")
	_hold("hoe")
	_check(farm.judge(cell, "till") == "ok" and _world.controls.aim.judge(cell).state == "ok", "a hoe works on grass")
	_check(HandEffects_motion("hoe") == "mine", "it is swung from above")
	_world._gathering.strike(cell)
	_check(farm.is_field(cell) and _world.ground_type(cell) == _tile("GRASS"), "grass becomes tilled soil, with the grass still below")
	_check(_world.is_walkable(_world.cell_to_world(cell)), "you can walk on it")
	_world._gathering.strike(cell)
	_check(farm.is_field(cell), "a second swing changes nothing")
	_world.set_tile(here + Vector2i(2, 0), _tile("DIRT"))
	_check(farm.why_not(here + Vector2i(2, 0)) == "", "dirt works too")
	_world.set_tile(here + Vector2i(2, 0), _tile("SAND"))
	_check(farm.why_not(here + Vector2i(2, 0)) == "" and farm.soil_at(here + Vector2i(2, 0)) == "sand", "and sand")
	_world.set_tile(here + Vector2i(2, 0), _tile("SNOW"))
	_check(farm.why_not(here + Vector2i(2, 0)).contains("dirt"), "snow asks for dirt")
	var bush := here + Vector2i(-2, 0)
	_world.set_tile(bush, _tile("BUSH"))
	_world._gathering.strike(bush)
	_check(_world.get_tile(bush) == _tile("BUSH_PICKED"), "a hoe in hand still picks berries")
	_world.stats.stamina = 0.0
	_world._gathering.strike(here + Vector2i(0, 2))
	_check(not farm.is_field(here + Vector2i(0, 2)), "too tired to till")
	_world.stats.stamina = 100.0
	var found := {}
	for i in 400:
		var seed_id: String = _farms.wild_seed("desert")
		found[seed_id] = int(found.get(seed_id, 0)) + 1
	_check(found.size() >= 12 and int(found.get("melon_seeds", 0)) > int(found.get("pumpkin_seeds", 0)), "seeds turn up in the ground, mostly those of the land")

	print("Seeds and water")
	_hold("wheat_seeds")
	_world.inventory.add("wheat_seeds", 4)
	var had: int = _world.inventory.count("wheat_seeds")
	_check(not farm.plant("wheat_seeds", here + Vector2i(0, 1)), "seeds don't go on grass")
	_check(farm.use(cell) and farm.crop_at(cell) == "wheat" and _world.inventory.count("wheat_seeds") == had - 1, "right click plants one seed")
	_check(not farm.plant("wheat_seeds", cell) and _world.inventory.count("wheat_seeds") == had - 1, "not two on one tile")
	_check(_world._chunks.objects.has(cell), "you see it")
	farm.advance(1000.0)
	_check(farm.stage(cell) == 0 and farm.crop_at(cell) == "wheat", "without water it waits and does not die")
	_hold("watering_can")
	_state.can = 0
	_check(not farm.water(cell), "an empty can does nothing")
	var pond := here + Vector2i(0, -2)
	_world.set_tile(pond, _tile("WATER"))
	farm.use(pond)
	_check(_state.can == 12, "a pond fills it")
	farm.use(cell)
	_check(farm.is_wet(cell) and _state.can == 11, "it wets the soil, one of twelve")
	farm.use(cell)
	_check(_state.can == 11, "wet soil takes no more")
	var dry_picture: Vector2i = _world._chunks._cover_at(cell)
	_check(dry_picture.y >= 32, "wet soil has its own picture")

	print("Growing")
	_state.farm[cell]["likes"] = 0   # the plain speed first
	farm.advance(130.0)
	_check(farm.stage(cell) == 1, "a sprout after a quarter of its time")
	farm.advance(1000.0)
	_check(is_equal_approx(_state.farm[cell]["grown"], 300.0) and not farm.is_wet(cell), "one watering is worth 300 seconds, however long the wait")
	_check(farm.status(cell).contains("Needs water"), "it says that it needs water")
	farm.use(cell)
	farm.advance(200.0)
	_check(farm.is_ripe(cell), "ripe after 480 wet seconds")
	_check(farm.judge(cell, "") == "ok", "bare hands can harvest it")

	print("Harvest")
	_world.inventory.remove("wheat_seeds", 99)
	_world.inventory.remove("watering_can", 1)
	_world._gathering.strike(cell)
	_check(_world.inventory.count("wheat") >= 2 and _world.inventory.count("wheat_seeds") >= 1, "wheat and new seeds")
	_check(farm.is_field(cell) and farm.crop_at(cell) == "" and not _world._chunks.objects.has(cell), "the soil stays, empty")

	print("Taking care of the land")
	farm.plant("wheat_seeds", cell)
	_check(_world.building.why_not("wood_wall" if ItemDefs.has_item("wood_wall") else "wall", cell) == "Something grows here", "nothing is built on a crop")
	_hold("shovel")
	_world._gathering.strike(cell)
	_check(_world.get_tile(cell) == _tile("GRASS") and not _state.farm.has(cell), "a shovel levels it: grass again")
	_check(_world.inventory.count("wheat_seeds") >= 1, "the seed comes back")
	farm.till(cell)
	farm.advance(300.0)
	_check(farm.is_field(cell), "an empty field stays for a while")
	farm.advance(300.0)
	_check(_world.get_tile(cell) == _tile("GRASS"), "then the grass takes it back")

	print("Held button")
	_hold("carrot_seeds")
	farm.till(cell)
	_check(farm.fits(cell) and not farm.fits(here + Vector2i(0, 1)), "seeds only go on by themselves where they fit")
	farm.plant("carrot_seeds", cell)
	_check(not farm.fits(cell), "and not where something grows")

	print("With the buttons")
	var next := cell + Vector2i.DOWN
	_world.controls.mouse_aim = false
	_world.player.position = _world.cell_to_world(next + Vector2i.LEFT)
	_world.player.facing = Vector2i.RIGHT
	_hold("hoe")
	_world.controls.attack()
	_check(farm.is_field(next), "left click with a hoe tills what is in front of you")
	_hold("potato_seeds")
	_check(_world.controls.secondary() and farm.crop_at(next) == "potato", "right click with seeds plants them")
	_state.can = 3
	_hold("watering_can")
	_check(_world.controls.secondary() and farm.is_wet(next) and _state.can == 2, "right click with the can waters them")
	farm.ripen(next, 1)
	_hold("shovel")
	_world.controls.attack()
	_check(_world.inventory.count("potato") >= 3 and farm.is_field(next), "a swing at a ripe crop harvests it, also with a shovel")
	farm.clear(next)
	farm.till(cell)
	farm.plant("carrot_seeds", cell)

	print("Asleep and far away")
	_state.can = 12
	_hold("watering_can")
	farm.water(cell)
	_world.clock.set_clock(1, 0.9)
	_world.sleeping.pass_night() if "sleeping" in _world else _world.survival.sleeping.pass_night()
	_check(_state.farm[cell]["grown"] > 70.0, "it grows while you sleep (%.0f)" % _state.farm[cell]["grown"])
	var far := here + Vector2i(900, 0)
	_state.farm[far] = _farms.new_field()
	_state.farm[far]["crop"] = "potato"
	_state.farm[far]["wet"] = 200.0
	var tiles: int = _world.data.tiles.size()
	farm.advance(100.0)
	_check(_state.farm[far]["grown"] == 100.0 and _world.data.tiles.size() == tiles, "a field far away grows without loading the map there")
	_state.farm.erase(far)

	print("Soil, land and flowers")
	var spot := here + Vector2i(-2, 2)
	_world.set_place(spot, [_tile("GRASS"), WorldData.NOTHING, WorldData.NOTHING])
	farm.till(spot)
	_check(farm.soil_at(spot) == "loam" and farm.likes("wheat", spot) == 2 and farm.likes("carrot", spot) == 1 and farm.likes("rice", spot) == 0, "wheat loves grassland, carrots like it, rice does not")
	farm.plant("wheat_seeds", spot)
	_check(is_equal_approx(farm.speed(spot), 1.5), "loving a place is half as fast again")
	var beside := spot + Vector2i(1, 0)
	_world.set_place(beside, [_tile("SAND"), WorldData.NOTHING, WorldData.NOTHING])
	farm.till(beside)
	_check(_world._chunks._cover_at(beside).y == 9 * 4 + posmod(beside.x, 2) + 2 * posmod(beside.y, 2), "tilled sand has its own picture")
	_world.inventory.add("poppy_seeds", 1)
	farm.plant("poppy_seeds", beside)
	_state.farm[beside]["grown"] = 360.0
	_check(is_equal_approx(farm.speed(spot), 1.65), "a flower beside it helps")
	farm.harvest(beside)
	_check(farm.crop_at(beside) == "poppy" and farm.stage(beside) == 3 and _world.inventory.count("poppy") >= 2, "a picked flower stays and blooms again")

	print("Fruit trees")
	var root_at := here + Vector2i(2, -2)
	_world.set_place(root_at, [_tile("GRASS"), WorldData.NOTHING, WorldData.NOTHING])
	_world.player.position = _world.cell_to_world(here)
	_hold("apple_sapling")
	_check(farm.fits(root_at) and farm.use(root_at) and farm.is_tree(root_at) and _world.inventory.count("apple_sapling") == 0, "a sapling goes on open ground")
	_check(not _world.is_walkable(_world.cell_to_world(root_at)) and _world.bodies.solid_box(root_at).has_area(), "you can't walk through it")
	_check(farm.tree_problem(root_at + Vector2i.LEFT) != "", "the next one needs room")
	_check(_world.building.why_not("wall", root_at) == "Something grows here", "nothing is built on it")
	farm.advance(500.0)
	_check(_state.farm[root_at]["grown"] == 0.0, "it needs water while it is small")
	_hold("watering_can")
	_state.can = 12
	_check(farm.water(root_at), "the can waters it")
	_state.farm[root_at]["wet"] = 0.0
	_state.farm[root_at]["grown"] = 960.0
	_check(farm.stage(root_at) == 3 and not farm.water(root_at), "with blossom it finds its own water")
	farm.advance(480.0)
	_check(farm.is_ripe(root_at), "and bears without it")
	_world.inventory.select(8)
	_world._gathering.strike(root_at)
	_check(_world.inventory.count("apple") >= 3 and farm.stage(root_at) == 3, "apples, and blossom again")
	_hold("iron_axe")
	for i in 6:
		_world._gathering.strike(root_at)
	_check(_world.get_tile(root_at) == _tile("GRASS") and not _state.farm.has(root_at) and _world.inventory.count("apple_sapling") == 1, "an axe fells it and the sapling comes back")
	_world.inventory.add("fig_sapling", 1)
	farm.plant("fig_sapling", root_at)
	_state.farm[root_at]["grown"] = 700.0
	_state.can = 11

	print("Saving")
	var before: Dictionary = _state.farm.duplicate(true)
	var rows: Array = JSON.parse_string(JSON.stringify(_farms.to_rows(_state.farm)))
	_check(_farms.from_rows(rows, _state.places) == before, "fields come back as they were")
	_check(_farms.from_rows(rows, {}).is_empty(), "a crop without its soil is left out")
	_check(_farms.from_rows([], _state.places).size() == before.size(), "soil without an entry gets one")
	_state.save_game()
	var read: Dictionary = SaveSystem.read()
	_check(read["error"] == "", "the save is valid")
	_check(_state.load_game() == "" and _state.farm == before and _state.can == 11, "and loads, with the water in the can")

	print("Creative")
	farm.ripen(here, 5)
	_check(farm.is_ripe(cell), "crops near you can be made ripe")
	_check(load("res://creative_menu.gd").kind_of("hoe") == "Tools", "the hoe is with the tools")
	_world.set_tile(here + Vector2i(3, 3), _tile("ORCHARD"))
	_check(farm.is_ripe(here + Vector2i(3, 3)), "a tree from the panel is an apple tree with fruit")

	print("Food")
	for id: String in ["bread", "baked_potato", "pumpkin_soup", "carrot", "roasted_corn", "rice_bowl", "apple", "melon"]:
		_check(ItemDefs.food_value(id) > 0.0, "%s feeds you" % ItemDefs.display_name(id))
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(_failures)


func HandEffects_motion(id: String) -> String:
	return load("res://hand_effects.gd").motion_for(id)
