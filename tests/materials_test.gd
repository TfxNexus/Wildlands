extends SceneTree
## Kinds of wood and stone (2.3): where they come from, recipes, and what is built of them.
##   godot --headless --path . -s tests/materials_test.gd

const WOODS: Array[String] = ["birch", "pine", "palm", "mangrove", "charred"]
const STONES: Array[String] = ["granite", "limestone", "sandstone", "slate", "basalt", "marble"]

var _failed := 0
var w
var here: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Drops.instant = true
	SaveSystem.base = "user://materials_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://materials_test_settings.cfg"
	Totals.path = "user://materials_test_totals.json"
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	w.spawner.despawn_all()
	w.animals.set_process(false)
	for a: Node in w.animals.animals():
		a.free()
	here = w.world_to_cell(w.player.position)
	var inv: Inventory = w.inventory
	for x in range(-6, 7):
		for y in range(-6, 7):
			w._base[here + Vector2i(x, y)] = w.T.GRASS
			w.set_tile(here + Vector2i(x, y), w.T.GRASS)

	print("Trees")
	for pair: Array in [["FOREST", ["wood", "birch_log"]], ["SNOW_FOREST", ["pine_log"]], ["PALM", ["palm_log"]],
			["SWAMP_TREE", ["mangrove_log", "charred_log"]]]:
		var seen := {}
		for i in 40:
			var cell := here + Vector2i(i % 8 - 4, i / 8 - 2)
			var rule: Dictionary = TileDefs.harvest(TileDefs.id_of(pair[0]))
			for drop: Dictionary in Materials.sort_drops(rule["drops"], w, cell, w._chunks.look_of(cell)):
				if drop.has("kinds"):
					seen[drop["item"]] = true
		var found := seen.keys()
		found.sort()
		var expected: Array = pair[1].duplicate()
		expected.sort()
		_check(found == expected, "%s gives %s" % [pair[0], ", ".join(found)])
	var tree := here + Vector2i(1, 0)
	w.set_tile(tree, w.T.SNOW_FOREST)
	for i in 5:
		w.stats.stamina = 100.0
		w._gathering.strike(tree)
	_check(inv.count("pine_log") >= 2 and inv.count("wood") == 0, "felling a snowy tree gives pine")
	w.set_tile(tree, w.T.GRASS)

	for i in 12:  # what the stump gives is what the tree gave
		var cell := here + Vector2i(i % 6 - 3, 3 + i / 6)
		w.set_tile(cell, w.T.STUMP)
		var gives: String = TileDefs.get_def(w.T.FOREST)["harvest"]["drops"][0]["kinds"][w._chunks.look_of(cell) % 4]
		var had: int = inv.count(gives)
		_hold("shovel")
		_strike(cell, 3)
		if inv.count(gives) != had + 1:
			_check(false, "a stump gives the wood of its tree")
	inv.remove("birch_log", inv.count("birch_log"))
	inv.remove("wood", inv.count("wood"))
	inv.select(8)
	var rock := here + Vector2i(2, 0)
	w.set_tile(rock, w.T.ROCK)
	_check(int(w._chunks.objects[rock].region_rect.position.y) == 32 * Materials.ROCKS.find(Materials.stone_at(w, rock)), "a rock shows its stone")
	w.set_tile(rock, w.T.GRASS)

	print("Stone")
	var kinds := {}
	for i in 400:
		var cell := Vector2i(i * 37 % 1200 - 600, i * 91 % 1200 - 600)
		var kind := Materials.stone_at(w, cell)
		kinds[kind] = int(kinds.get(kind, 0)) + 1
	print("  found ", kinds)
	_check(kinds.size() == 6, "every stone can be found on the surface")
	_check(int(kinds["marble_chunk"]) < 60, "marble is rare")
	var below := {}
	for i in 200:
		below[Materials.stone_at(w, Vector2i(i * 53 % 800, i * 29 % 800 + CaveGenerator.DEPTH))] = true
	_check(below.has("marble_chunk") and below.has("basalt_chunk") and below.size() >= 4, "and in caves")

	print("Recipes")
	inv.remove("pine_log", inv.count("pine_log"))
	inv.add("birch_log", 3)
	inv.add("palm_log", 3)
	var pickaxe := _recipe("pickaxe")
	_check(Crafting.craft(pickaxe, inv) and inv.count("birch_log") + inv.count("palm_log") == 0, "a pickaxe takes any wood, mixed")
	inv.add("birch_log", 2)
	inv.add("palm_log", 2)
	_check(not Crafting.can_craft(_recipe("wall"), inv), "a wall needs enough of one kind")
	inv.add("birch_log", 4)
	inv.add("palm_log", 4)
	Crafting.picked.clear()
	var first := Crafting.output_id(_recipe("wall"), inv)
	Crafting.pick_next(_recipe("wall"), inv)
	var second := Crafting.output_id(_recipe("wall"), inv)
	_check([first, second] == ["birch_wall", "palm_wall"] or [first, second] == ["palm_wall", "birch_wall"], "you can pick the kind (%s, %s)" % [first, second])
	_check(Crafting.craft(_recipe("wall"), inv) and inv.count(second) == 2 and inv.count("%s_log" % second.get_slice("_", 0)) == 3, "and get that wall")
	Crafting.picked.clear()
	inv.add("wood", 3)
	_check(Crafting.output_id(_recipe("stone_wall"), inv) == "granite_wall", "a stone wall without stone shows granite")
	inv.add("marble_chunk", 4)
	_check(Crafting.craft(_recipe("stone_wall"), inv) and inv.count("marble_wall") == 2, "marble makes marble walls")

	print("What each wood is best at")
	_only({"palm_log": 20, "rope": 5, "resin": 6, "hide": 4})
	_check(Crafting.craft(_recipe("raft"), inv) and inv.count("palm_log") == 0 and inv.count("raft") == 1, "20 palm logs are enough for a raft")
	_only({"palm_log": 19, "rope": 5, "resin": 6, "hide": 4})
	_check(not Crafting.can_craft(_recipe("raft"), inv), "19 are not")
	inv.add("birch_log", 21)
	_check(Crafting.craft(_recipe("raft"), inv) and Crafting.have("wood", inv) == 0, "but any 40 logs are")
	for case: Array in [["bed", {"wood": 4, "hide": 2}, "bed", 1], ["storage", {"wood": 5, "stone": 2}, "storage", 1],
			["arrow", {"birch_log": 1, "stone": 1, "fiber": 1}, "arrow", 8], ["arrow", {"palm_log": 1, "stone": 1, "fiber": 1}, "arrow", 5],
			["torch", {"pine_log": 1, "coal": 1}, "torch", 5], ["gel_torch", {"pine_log": 1, "gel": 1}, "torch", 5],
			["torch", {"charred_log": 2}, "torch", 3], ["boardwalk", {"mangrove_log": 1}, "boardwalk", 4], ["boardwalk", {"wood": 1}, "boardwalk", 2],
			["iron_ingot", {"ore": 2, "charred_log": 1}, "iron_ingot", 1], ["gold_ingot", {"gold_ore": 2, "charred_log": 1}, "gold_ingot", 1]]:
		_only(case[1])
		var made := Crafting.craft(_recipe(case[0]), inv)
		_check(made and inv.count(case[2]) == case[3] and inv.all().size() == 1, "%s from %s" % [case[0], case[1]])
	for case: Array in [["torch", {"charred_log": 1}], ["bed", {"birch_log": 4, "hide": 2}], ["iron_ingot", {"ore": 2, "pine_log": 1}], ["gold_ingot", {"gold_ore": 2, "wood": 1}]]:
		_only(case[1])
		_check(not Crafting.can_craft(_recipe(case[0]), inv), "no %s from only %s" % [case[0], case[1]])
	_only({"wood": 9, "pine_log": 1, "gel": 1})
	_check(Crafting.craft(_recipe("gel_torch"), inv) and inv.count("wood") == 9, "the best wood is used first")
	for wood in ["wood"] + WOODS.map(func(name: String) -> String: return name + "_log"):
		_check(Crafting.recipes().any(func(r: Dictionary) -> bool: return r.get("best", {}).get("item", "") == wood), "%s is best at something" % ItemDefs.display_name(wood))
	_only({})
	w.craft_menu.set_open(true)
	var tallest := 0.0
	for tab in Crafting.tabs().size():
		w.craft_menu.show_tab(tab)
		for i in w.craft_menu._recipes.size():
			w.craft_menu._selected = i
			w.craft_menu._refresh()
			await process_frame
			await process_frame
			tallest = maxf(tallest, (w.craft_menu._list.get_parent().get_parent() as Control).get_combined_minimum_size().y)
	w.craft_menu.set_open(false)
	_check(tallest <= 266.0, "the crafting menu fits the smallest view (%d of 270 pixels)" % tallest)

	print("Tools")
	var rock_rule := TileDefs.harvest(w.T.ROCK)
	_hold("pickaxe")
	_check(w._gathering.hits_needed(rock_rule, "sandstone_chunk") < w._gathering.hits_needed(rock_rule, "stone")
		and w._gathering.hits_needed(rock_rule, "stone") < w._gathering.hits_needed(rock_rule, "basalt_chunk"), "sandstone, granite, basalt: harder each time")
	Materials.stone_at(w, tree)
	for case: Array in [["marble_chunk", "pickaxe", false], ["marble_chunk", "copper_pickaxe", true], ["basalt_chunk", "pickaxe", true]]:
		Materials._known[tree] = case[0]
		w.set_tile(tree, w.T.ROCK)
		w.effects.clear(tree)
		_hold(case[1])
		_check((w.controls.aim.judge(tree).state == "ok") == case[2], "the marker knows: %s with %s" % [case[0], case[1]])
		_strike(tree, 6)
		_check((w.get_tile(tree) == w.T.STONE_FLOOR) == case[2], "and so do the hits")
	Materials._known[tree] = "marble_chunk"
	w.set_tile(tree, w.T.ORE)
	_hold("pickaxe")
	_check(w.controls.aim.judge(tree).state == "ok", "ore in marble takes any pickaxe")
	w.set_tile(tree, w.T.STONE_FLOOR)
	w.digging.let_go()
	w.digging.pause()
	_strike(tree, 5)
	_check(w.get_tile(tree) == w.T.STONE_FLOOR, "a held button leaves the ground under the rock")
	w.digging.let_go()
	for case: Array in [["STONE_FLOOR", "stone_block"], ["MOUNTAIN", "rock_block"], ["ICE", "ice_block"]]:
		w.set_tile(tree, TileDefs.id_of(case[0]))
		w.effects.clear(tree)
		_hold("shovel")
		_check(w.controls.aim.judge(tree).tool == "pickaxe", "%s asks for a pickaxe" % case[0])
		_strike(tree, 3)
		_check(w.get_tile(tree) == TileDefs.id_of(case[0]), "a shovel can't dig it")
		_hold("pickaxe")
		var had: int = inv.count(case[1])
		_strike(tree, 5)
		_check(w.get_tile(tree) == w.T.DIG_1 and inv.count(case[1]) == had + 1, "a pickaxe digs one layer and gives %s" % case[1])
		w.digging.let_go()
		_check(w.controls.aim.judge(tree).tool == "shovel", "then the soft ground asks for a shovel")
		_hold("shovel")
		_strike(tree, 1)
		_check(w.get_tile(tree) == w.T.DIG_2, "which digs on")
	w.set_tile(tree, w.T.GRASS)
	_hold("pickaxe")
	_check(w.controls.aim.judge(tree).state == "", "a pickaxe leaves grass alone")
	_hold("axe")
	var by_axe: Array = [w.building.hits_needed("birch_wall"), w.building.hits_needed("slate_wall")]
	_hold("pickaxe")
	var by_pick: Array = [w.building.hits_needed("birch_wall"), w.building.hits_needed("slate_wall")]
	_check(by_axe[0] < by_pick[0] and by_pick[1] < by_axe[1], "an axe for wooden walls, a pickaxe for stone ones")
	inv.select(8)

	print("Building")
	var pieces: Array[String] = []
	for wood in WOODS:
		pieces.append_array([wood + "_wall", wood + "_door", wood + "_floor"])
	for stone in STONES:
		pieces.append(stone + "_wall")
	for id in pieces:
		_check(ItemDefs.has_item(id) and w.building.PIECES.has(id) and Icons.region(id) != Icons.region("no such thing"), "%s: item, piece and icon" % id)
		inv.add(id, 1)
		w.controls.mouse_aim = false
		w.player.facing = Vector2i.RIGHT
		root.get_node("GameState").build_choice = id
		w.building.place()
		_check(w.building.piece_at(tree) == id, "it can be placed")
		for i in 8:
			if w.building.piece_at(tree) == id:
				w.building.strike(tree)
		_check(w.get_tile(tree) == w.T.GRASS and inv.count(id) >= 1, "and taken back")
	_check(w.building.hits_needed("marble_wall") > w.building.hits_needed("birch_wall"), "stone is stronger")
	for x in range(-1, 2):
		for y in range(-4, -1):
			w.set_tile(here + Vector2i(x, y), TileDefs.id_of("SLATE_WALL" if x == 0 else "PINE_WALL"))
	var middle := here + Vector2i(0, -3)
	w.set_tile(middle, TileDefs.id_of("BIRCH_FLOOR"))
	w.set_tile(middle + Vector2i(0, 1), TileDefs.id_of("CHARRED_DOOR"))
	_check(w.building.is_enclosed(middle), "mixed walls and any door make a room")
	_check(w._chunks._decor.get_cell_atlas_coords(middle).y / 4 == 1, "with a birch floor")
	_check(not w.bodies.creature_can_go(_someone(middle), w.ground.map_to_local(middle + Vector2i(0, 1))), "that slimes can't enter")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _only(items: Dictionary) -> void:
	for id: String in w.inventory.all():
		w.inventory.remove(id, w.inventory.count(id))
	for id: String in items:
		w.inventory.add(id, items[id])


func _hold(id: String) -> void:
	if inv_of(id) < 0:
		if w.inventory.count(id) == 0:
			w.inventory.add(id, 1)
		for i in Inventory.SIZE:
			if w.inventory.slots[i] != null and w.inventory.slots[i][0] == id:
				w.inventory.move(i, 0)
				break
	w.inventory.select(inv_of(id))
	_check(w.inventory.held() == id, "holding " + id)


func inv_of(id: String) -> int:
	for i in Inventory.HOTBAR:
		if w.inventory.slots[i] != null and w.inventory.slots[i][0] == id:
			return i
	return -1


func _strike(cell: Vector2i, times: int) -> void:
	for i in times:
		w.stats.stamina = 100.0
		w._gathering.strike(cell)


func _someone(cell: Vector2i) -> Node2D:
	var slime = w.spawner._add(w.ground.map_to_local(cell), false)
	slime.set_physics_process(false)
	return slime


func _recipe(id: String) -> Dictionary:
	for r in Crafting.recipes():
		if r["id"] == id:
			return r
	return {}


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
