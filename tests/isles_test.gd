extends SceneTree
## Island chains with creatures of their own, and the kraken (3.1, D-150).
##   godot --headless --path . -s tests/isles_test.gd

var _failed := 0
var _world: Node2D
var _state: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://isles_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://isles_test_settings.cfg"
	Totals.path = "user://isles_test_totals.json"
	_chains()
	_state = root.get_node("GameState")
	_world = load("res://main.tscn").instantiate()
	_world.world_seed = 12345
	root.add_child(_world)
	await process_frame
	await process_frame
	for part: Node in [_world.spawner, _world.animals, _world.water_life, _world.survival]:
		part.set_process(false)
	_places()
	_creatures()
	_kraken_comes()
	_kraken_fights()
	_kraken_leaves()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "%d FAILED" % _failed))
	SaveSystem.delete()
	quit(_failed)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _chains() -> void:
	print("Chains")
	var kinds := {}
	var inside := true
	var apart := true
	var clear := true
	for number in [12345, 1, 2, 3]:
		var made := IslandChains.new(number, IslandChains.GEN)
		for x in range(-4, 4):
			for y in range(-4, 4):
				var chain := made.chain_in(Vector2i(x, y))
				if chain.is_empty():
					continue
				kinds[chain["kind"]] = kinds.get(chain["kind"], 0) + 1
				inside = inside and Rect2i(Vector2i(x, y) * IslandChains.REGION, Vector2i.ONE * IslandChains.REGION).encloses(chain["box"])
				clear = clear and Vector2(chain["middle"]).length() >= IslandChains.SPAWN_CLEAR
				for i in chain["isles"].size():
					for j in i:
						apart = apart and (chain["isles"][i][0] as Vector2).distance_to(chain["isles"][j][0]) > chain["isles"][i][1] + chain["isles"][j][1]
	_check(kinds.size() == 3 and kinds.values().min() > 20, "all three kinds are about as common (%s)" % kinds)
	_check(inside, "none reaches into another region")
	_check(apart, "islands don't touch")
	_check(clear, "none at the start")
	_check(IslandChains.new(1, IslandChains.GEN - 1).nearest(Vector2i.ZERO) == null, "older worlds have none")
	var a := EndlessGenerator.new(12345, IslandChains.GEN)
	var b := EndlessGenerator.new(12345, IslandChains.GEN)
	var middle: Vector2i = a.chains.nearest(Vector2i.ZERO)
	b.tile_at(middle + Vector2i(40, 40))   # another order
	var same := true
	for i in 200:
		var cell := middle + Vector2i(i % 20, i / 20) * 4 - Vector2i(40, 20)
		same = same and a.tile_at(cell) == b.tile_at(cell)
	_check(same, "the same seed gives the same chain")
	var far := Vector2i(30, 20)
	var old := EndlessGenerator.new(12345, IslandChains.GEN - 1)
	_check(range(60).all(func(i: int) -> bool: return old.tile_at(far + Vector2i(i, 0)) == a.tile_at(far + Vector2i(i, 0))), "the rest of the land stays as it was")


func _places() -> void:
	print("Places")
	for kind in IslandChains.NAMES:
		_check(kind in _world.creative.sites() and _world.creative.find_site(kind), "creative mode goes to the %s" % kind)
		var here: Vector2i = _world.world_to_cell(_world.player.position)
		_check(_world.isles.kind_at(here) == kind and _world.heights.at(here) == 0, "you stand on one, and it is flat")
		_world.isles.look()
		var spot: Vector2i = _world.isles.nearest(here, kind)
		_check(_state.found.has(spot) and _state.found[spot]["type"] == kind and _state.found[spot]["been"], "it is on the map")
		_check(not _world.discoveries.info(kind).is_empty() and _world.discoveries.picture(kind) != null, "with a page and an icon")
		var chain: Dictionary = _world.isles.chains().near(here)
		var land := 0
		for isle: Array in chain["isles"]:
			land += int(not _world.map.generator.is_water(Vector2i((isle[0] as Vector2).round())))
		_check(land == chain["isles"].size(), "every island is there")
	_check(_world.creative.find_biome("volcano"), "the volcano is a land of its own")
	var rock := TileDefs.harvest(TileDefs.id_of("LAVA_ROCK"))
	_check(rock["becomes"] == "BLACK_SAND" and rock["tool"] == "mine", "lava rock can be mined")


func _creatures() -> void:
	print("Creatures")
	for case: Array in [["frost isles", ["penguin", "seal"]], ["palm isles", ["tortoise", "coconut_crab"]], ["fire isles", ["iguana", "fire_crab"]]]:
		var seen := {}
		for i in 60:
			seen[_world.animals.kind_for("beach", "", case[0])] = true
		_check(seen.size() == 2 and seen.has_all(case[1]), "%s: %s" % [case[0], case[1]])
		for id: String in case[1]:
			_check(not DropTables.roll(id).is_empty(), "%s leaves something" % id)
	var elsewhere := {}
	for i in 60:
		elsewhere[_world.animals.kind_for("beach")] = true
	_check(elsewhere.keys() == ["crab"], "and none of them anywhere else")
	_world.creative.find_site("frost isles")
	var first: Animal = _world.creative._spawn_one("penguin")
	_world.animals._bring_herd(first, _world.cell_of(first))
	_check(first.herd.size() > 2, "penguins come in groups")
	for one: Animal in _world.animals.animals():
		one.free()


func _kraken_comes() -> void:
	print("Calling the kraken")
	_check(_world.bosses.ids().has("kraken") and not _world.bosses.summon("kraken"), "not on land")
	_check(ItemDefs.summons("kraken_bait") == "kraken" and Crafting.recipes().any(func(r: Dictionary) -> bool: return r["output"].has("kraken_bait")), "you can make its bait")
	_check(_world.creative.call_boss("kraken") and _world.bosses.alive(), "creative mode calls it far out at sea")
	_world.bosses.dismiss()
	_world.inventory.add("kraken_bait", 1)
	_world.controls.mouse_aim = false
	_state.inventory.selected = _slot("kraken_bait")
	_world.controls.secondary()
	_check(_world.bosses.alive() and _world.bosses.boss.def["id"] == "kraken", "a right click with the bait calls it from a boat")
	_check(_world.inventory.count("kraken_bait") == 1, "and keeps the bait for now")
	_check(not _world.bosses.summon("great_boar"), "one boss at a time")


func _slot(id: String) -> int:
	for i in 9:
		if _state.inventory.slots[i] != null and _state.inventory.slots[i][0] == id:
			return i
	return 0


func _pass(boss: Node2D, seconds: float, until: Callable = Callable()) -> void:
	for i in int(seconds / 0.05):
		if not is_instance_valid(boss) or until.is_valid() and until.call():
			return
		boss._physics_process(0.05)
		for arm: Variant in boss.arms:
			if is_instance_valid(arm):
				arm._physics_process(0.05)


func _kraken_fights() -> void:
	print("The fight")
	var boss: Node2D = _world.bosses.boss
	boss.set_physics_process(false)
	_world.boats.make("sailing_boat", _world.player.position, Vector2i.RIGHT)
	_world.boats.board(_state.boats.back())
	var boat: Dictionary = _world.boats.mine()
	_check(not boat.is_empty() and boss.targets().is_empty(), "at first there is nothing to hit")
	_pass(boss, 4.0, func() -> bool: return not boss.arms.is_empty())
	var arm: Node2D = boss.arms[0]
	arm.set_physics_process(false)
	_check(not arm.is_up() and not arm._sprite.visible and boat["health"] == 110.0, "foam warns you first")
	_pass(boss, 3.0, func() -> bool: return boat["health"] < 110.0)
	_check(boat["health"] < 110.0 and _world.stats.health == 100.0, "then an arm hits the boat, not you")
	_check(arm.is_up() and arm in _world.creatures(), "and can be hit by arrows")
	var before: int = boss.hp
	var way: Vector2i = Vector2i((arm.position - _world.player.position).normalized().round())
	_check(_world._on_player_attacked(way) > 0 and boss.hp < before, "or a swing, which hurts the kraken")
	# one that you sail away from
	_pass(boss, 6.0, func() -> bool: return boss.arms.size() > 0 and not boss.arms.back().is_up() and boss.arms.back()._clock < 0.2)
	var late: Node2D = boss.arms.back()
	late.position += Vector2(90, 0)
	var health: float = boat["health"]
	late._slam()
	_check(boat["health"] == health, "an arm misses a boat that sailed on")
	_pass(boss, 14.0, func() -> bool: return boss.is_up())
	_check(boss.is_up() and boss in boss.targets(), "after a few arms the head comes up")
	var far: Vector2 = boss.position - _world.player.position
	_check(far.length() > 60.0 and far.length() < 120.0 and far.y < 40.0, "a little way off, looking at you")
	var shots := _shots()
	_pass(boss, 2.5)
	_check(_shots() > shots, "it spits ink")
	_state.equipment["ring"] = "kraken_ring"
	health = boat["health"]
	_world.boats.takes(10.0)
	_check(is_equal_approx(health - boat["health"], 6.0), "its eye on your finger protects the boat")
	_state.equipment.erase("ring")
	boss.wound(boss.hp - boss.max_hp / 2, boss.position)
	_check(boss._halved, "half way it gets angry")
	_pass(boss, 14.0, func() -> bool: return boss.arms.size() >= 2 and boss.arms.back()._clock < 0.2 and boss.arms[-2]._clock < 0.2)
	_check(boss.arms.size() >= 2, "and the arms come in pairs")
	boss.wound(9999, _world.player.position)
	_check(boss.is_dying() and not _world.bosses.alive() and _world.inventory.count("kraken_bait") == 0, "it can be beaten, and the bait is gone")
	var loot := DropTables.roll("kraken").map(func(d: Dictionary) -> String: return d["item"])
	_check("kraken_ring" in loot and "kraken_trophy" in loot and "pearl" in loot, "its treasure is sure")


func _shots() -> int:
	return _world.get_children().filter(func(one: Node) -> bool: return str(one.get("look")) == "glob" and one.colour == Color("5a3a78")).size()


func _kraken_leaves() -> void:
	print("Leaving")
	_check(_world.bosses.summon("kraken"), "it can be called again")
	var boss: Node2D = _world.bosses.boss
	boss.set_physics_process(false)
	var sea: Vector2 = _world.player.position
	_pass(boss, 4.0, func() -> bool: return not boss.arms.is_empty())
	_world.creative.find_site("palm isles")
	_pass(boss, 5.0)
	_check(boss.gone, "it lets you go once you are ashore")
	_world.bosses._process(0.1)
	_check(not _world.bosses.alive(), "and is gone, without a reward")
	_world.player.position = sea
