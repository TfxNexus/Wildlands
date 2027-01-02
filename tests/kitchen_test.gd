extends SceneTree
## Pot, oven, thirty-four meals and what they do, drying, and food that goes bad (2.9, D-136).
## Run: godot --headless --path . -s tests/kitchen_test.gd

var _failures := 0
var _world
var _state: Node
var _kitchen


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	_failures += int(not ok)


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _hold(id: String, amount: int = 1) -> void:
	var bag: Dictionary = _world.inventory.all()
	for other: String in bag:
		_world.inventory.remove(other, bag[other])
	_world.inventory.select(0)
	if id != "":
		_world.inventory.add(id, amount)


func _count(id: String) -> int:
	return _world.inventory.count(id)


func _recipe(id: String) -> Dictionary:
	return Crafting.recipes().filter(func(r: Dictionary) -> bool: return r["id"] == id)[0]


func _run() -> void:
	_state = root.get_node("GameState")
	SaveSystem.base = "user://kitchen_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://kitchen_test.cfg"
	Totals.path = "user://kitchen_test_totals.json"
	GameSettings.load_once()
	load("res://drops.gd").instant = true
	root.size = Vector2i(1440, 810)

	print("Data")
	var meals := Crafting.recipes().filter(func(r: Dictionary) -> bool: return r["tab"] == "Meals" and r["shelf"] != "Keeps")
	_check(meals.size() == 34, "thirty-four meals (%d)" % meals.size())
	var bad := []
	var used := {}
	for recipe: Dictionary in meals:
		var id: String = recipe["id"]
		used[ItemDefs.field(id, "boon")] = true
		if not SurvivalStats.BOONS.has(ItemDefs.field(id, "boon")) or ItemDefs.value(id, "boon_for") <= 0.0 or ItemDefs.food_value(id) <= 0.0:
			bad.append(id)
		var seen := []
		for part: String in recipe["inputs"]:
			for each: String in Crafting.takes(recipe, part):
				if not ItemDefs.has_item(each) or each in seen:   # one thing for two ingredients would count twice
					bad.append("%s: %s" % [id, each])
				seen.append(each)
	_check(bad.is_empty(), "each does something, from things that exist %s" % [bad])
	_check(used.size() == SurvivalStats.BOONS.size(), "every effect has a meal")
	_check(SurvivalStats.BOONS.keys().all(func(kind: String) -> bool: return Balance.num("boons", kind) > 0.0), "and a number")
	for id in ItemDefs.order():
		var dry := ItemDefs.dries_to(id)
		if dry != "" and (not dry in load("res://kitchen.gd").DRIED or ItemDefs.value(dry, "keeps") > 0.0):
			bad.append(id)
	_check(bad.is_empty(), "what dries keeps for good %s" % [bad])

	_world = load("res://main.tscn").instantiate()
	_world.world_seed = 12345
	root.add_child(_world)
	await _frames(5)
	_world.spawner.enabled = false
	_world.animals.enabled = false
	_world.clock.running = false
	_world.clock.set_clock(2, 0.4)
	_world.controls.mouse_aim = false
	_world.set_process(false)
	_world.survival.set_process(false)
	_kitchen = _world.kitchen
	var stats: SurvivalStats = _world.stats
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	for x in range(-12, 13):
		for y in range(-9, 10):
			_world.set_place(here + Vector2i(x, y), [_world.T.GRASS, -1, -1])
	await _frames(3)

	print("Cooking")
	_hold("tomato", 3)
	_world.inventory.add("herb", 1)
	_world.inventory.add("water", 1)
	_world._actions.craft(_recipe("tomato_soup"))
	_check(_count("tomato_soup") == 0 and _count("tomato") == 3, "no soup without a pot")
	_check(_kitchen.make_kitchen(here), "a kitchen fits around you")
	var pot: Vector2i = here + Vector2i(-2, -2)
	var oven: Vector2i = here + Vector2i(0, -2)
	var rack: Vector2i = here + Vector2i(2, -2)
	_check(_world.survival.near_pot() and _world.survival.near_oven() and _world.survival.can_cook(), "you stand by both, and can cook over their fire")
	_check(_world.controls.aim.is_usable(pot) and _world.controls.aim.is_usable(oven) and _world.controls.aim.is_usable(rack), "all three can be used")
	_check(_kitchen.use(pot) and _world.craft_menu.is_open, "a right click opens what you can cook")
	var menu = _world.craft_menu
	_check(not menu._cards.is_empty() and menu._cards.all(func(card: Dictionary) -> bool: return card["recipe"].get("near", "") == "pot"), "only what a pot makes (%d)" % menu._cards.size())
	menu.set_open(false)
	_kitchen.use(oven)
	_check(menu._cards.size() > 8 and menu._cards.all(func(card: Dictionary) -> bool: return card["recipe"]["near"] == "oven"), "and what the oven bakes (%d)" % menu._cards.size())
	menu.set_place(0)
	menu.show_names(false)
	menu.show_tab(menu._tabs.find("Meals"))
	await _frames(2)
	_check(menu._cards.size() == 36 and menu._list.get_combined_minimum_size().y <= menu._scroll.custom_minimum_size.y, "the tab shows them all without scrolling (%d, %s)" % [menu._cards.size(), menu._list.get_combined_minimum_size()])
	menu.show_names(true)
	menu.show_tab(0)
	menu._search.text = "pie"
	menu._on_typed("pie")
	_check(menu._cards.any(func(card: Dictionary) -> bool: return card["recipe"]["id"] == "meat_pie"), "a search on All finds meals")
	menu.set_open(false)
	_world._actions.craft(_recipe("tomato_soup"))
	_check(_count("tomato_soup") == 1 and _count("tomato") == 0, "now it cooks")
	_world.player.position = _world.cell_to_world(here + Vector2i(0, 6))
	_check(not _world.survival.near_pot() and not _world.survival.near_oven(), "not from far away")
	_world.player.position = _world.cell_to_world(here)

	print("What meals do")
	stats.hunger = 20.0
	_world._actions.consume("tomato_soup")
	_check(stats.boon == "cool" and stats.boon_left == 240.0 and stats.hunger == 58.0, "tomato soup cools (%s, %s)" % [stats.boon, stats.hunger])
	var plain: int = _world.attack_damage()
	stats.give_boon("strong", 60.0)
	_check(stats.boon == "strong" and _world.attack_damage() == plain + 2, "another meal takes its place: strong")
	stats.give_boon("strong", 20.0)
	_check(stats.boon_left == 60.0, "a smaller one of the same never cuts it short")
	stats.stamina = 50.0
	stats.give_boon("tireless", 60.0)
	stats.spend_stamina(10.0)
	_check(is_equal_approx(stats.stamina, 43.5), "tireless: work costs less (%s)" % stats.stamina)
	var lost := []
	for kind: String in ["", "filling", "quenched"]:
		stats.boon = kind
		stats.boon_left = 60.0
		stats.hunger = 80.0
		stats.thirst = 80.0
		stats.water_saved = stats.boon_value("quenched")
		stats.tick(10.0)
		lost.append([80.0 - stats.hunger, 80.0 - stats.thirst])
	_check(is_equal_approx(lost[1][0], lost[0][0] / 2.0) and is_equal_approx(lost[2][1], lost[0][1] / 2.0), "satisfied and quenched: half as fast")
	var healed := []
	for kind: String in ["", "healing"]:
		stats.boon = kind
		stats.boon_left = 60.0
		stats.well_fed = 0.0
		stats.health = 40.0
		stats.tick(5.0)
		healed.append(stats.health - 40.0)
	_check(healed[1] > healed[0] * 1.5, "mending heals faster")
	stats.boon_left = 3.0
	_check(stats.effects().any(func(line: String) -> bool: return line.begins_with("Mending")), "you see it on the screen")
	stats.tick(4.0)
	_check(stats.boon == "" and stats.boon_left == 0.0, "and it wears off")
	var hits: int = _world._gathering.hits_needed({"sound": "chop"})
	stats.give_boon("digger", 60.0)
	_check(_world._gathering.hits_needed({"sound": "chop"}) == hits - 1, "a hard worker needs a hit less")
	stats.give_boon("tough", 60.0)
	_hold("roast_dinner")
	_world.inventory.add("berries", 1)
	stats.hunger = 30.0
	_check(_world._actions.best_food() == "berries", "the eat key leaves good meals for you to choose")

	print("Drying")
	_hold("venison", 6)
	_check(_kitchen.use(rack) and _count("venison") == 2 and _state.racks[rack]["count"] == 4, "four pieces hang")
	_check(_kitchen.column(rack) == 4, "you see them")
	_kitchen.advance(90.0)
	_kitchen.use(rack)
	_check(_count("jerky") == 0 and _count("venison") == 2, "half dry is not done")
	_hold("trout", 1)
	_kitchen.use(rack)
	_check(_count("trout") == 1, "fish can't hang between meat")
	_kitchen.advance(91.0)
	_check(_kitchen.column(rack) == 8, "they look dry")
	_kitchen.use(rack)
	_check(_count("jerky") == 4 and _state.racks.is_empty(), "you take four strips")
	_hold("apple", 1)
	_kitchen.use(rack)
	_kitchen.advance(90.0)
	_world.inventory.add("fig", 1)
	_kitchen.use(rack)
	_check(_state.racks[rack]["count"] == 2 and is_equal_approx(_state.racks[rack]["done"], 0.25), "what you add is still wet")

	print("Going bad")
	_hold("trout", 30)
	_world.inventory.add("jerky", 30)
	_world.inventory.add("jam", 30)
	var gone: int = _kitchen.spoil()
	_check(gone == 10 and _count("trout") == 20 and _count("spoiled_food") == 10, "a third of the fish in a day (%d)" % gone)
	_check(_count("jerky") == 30 and _count("jam") == 30, "what is dried or in a jar keeps")
	var chest: Array = ChestSlots.empty()
	ChestSlots.add(chest, "trout", 30, 0)
	_state.storage[here + Vector2i(5, 5)] = chest
	_hold("")
	_check(_kitchen.spoil() == 5 and ChestSlots.totals(chest) == {"trout": 25, "spoiled_food": 5}, "half as fast in a chest")
	_state.storage.erase(here + Vector2i(5, 5))
	_check(not GameSettings.food_spoils, "off by default")
	_hold("trout", 30)
	_world._on_dawn_started()
	_check(_count("trout") == 30, "then nothing goes bad")
	GameSettings.food_spoils = true
	_world._on_dawn_started()
	_check(_count("trout") == 20, "switched on it does, at dawn")
	GameSettings.food_spoils = false
	_hold("spoiled_food", 3)
	_world.inventory.add("fiber", 2)
	_world._actions.craft(_recipe("rot_compost"))
	_check(_count("compost") == 2, "and still makes compost")

	print("A kitchen")
	for x in range(-4, 6):
		for y in range(-4, 4):
			if x in [-4, 5] or y in [-4, 3]:
				_world.set_tile(here + Vector2i(x, y), _world.T.WALL)
	_check(_world.rooms.here("kitchen"), "a pot and a table make one")
	_world.player.position = _world.cell_to_world(here + Vector2i(4, 2))
	_check(_world.survival.near_pot(), "and you can cook anywhere in it")
	_hold("pizza")
	stats.boon = ""
	_world._actions.consume("pizza")
	_check(stats.boon == "swift" and stats.boon_left == 360.0, "where a meal also works longer (%s)" % stats.boon_left)

	print("Saving")
	_world._saver.save()
	var said: String = _state.load_game()
	_check(said == "", "the save loads: %s" % said)
	_check(_state.stats.boon == "swift" and is_equal_approx(_state.stats.boon_left, 360.0), "what the meal does is in it")
	_check(_state.racks.size() == 1 and _state.racks[rack]["item"] == "dried_fruit" and _state.racks[rack]["count"] == 2, "and the rack")
	_world.data.places = _state.places
	_world.inventory = _state.inventory
	_hold("")
	_state.racks[rack]["done"] = 1.0
	_world.set_place(rack, [_world.T.GRASS, -1, -1])
	_check(_state.racks.is_empty() and _count("dried_fruit") == 2, "a rack you take down gives back what is dry")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)
