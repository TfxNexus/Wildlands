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
