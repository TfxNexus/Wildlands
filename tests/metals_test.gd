extends SceneTree
## Tin, bronze, steel and silver: where they are, what they take and what they do (2.3).
##   godot --headless --path . -s tests/metals_test.gd

const NEW: Array[String] = ["bronze_pickaxe", "bronze_axe", "bronze_sword", "bronze_helmet", "bronze_chestplate", "bronze_boots",
	"steel_pickaxe", "steel_axe", "steel_sword", "steel_helmet", "steel_chestplate", "steel_boots", "silver_sword"]

var w: Node2D
var inv: Inventory
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Drops.instant = true
	SaveSystem.base = "user://test_metals_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_metals.cfg"
	Totals.path = "user://test_metals_totals.json"
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.spawner.set_process(false)
	w.animals.set_process(false)
	inv = w.inventory

	print("In the rock")
	var caves := CaveGenerator.new(12345)
	var found := {}
	for x in range(-150, 150):
		for y in range(-150, 150):
			var tile := caves.tile_at(Vector2i(x, y + Levels.DEPTH))
			found[tile] = found.get(tile, 0) + 1
	print("     copper %d, tin %d, iron %d, silver %d, gold %d" % [found.get(w.T.COPPER_ORE, 0), found.get(w.T.TIN_ORE, 0),
		found.get(w.T.IRON_ORE, 0), found.get(w.T.SILVER_ORE, 0), found.get(w.T.GOLD_ORE, 0)])
	_check(found.get(w.T.TIN_ORE, 0) > found.get(w.T.SILVER_ORE, 0) and found.get(w.T.SILVER_ORE, 0) > found.get(w.T.GOLD_ORE, 0), "tin is common, silver rarer, gold the rarest")
	var cell: Vector2i = w.world_to_cell(w.player.position) + Vector2i.RIGHT
	for case: Array in [["pickaxe", "TIN_ORE", true], ["pickaxe", "SILVER_ORE", false], ["copper_pickaxe", "SILVER_ORE", true],
			["bronze_pickaxe", "IRON_ORE", true], ["bronze_pickaxe", "GOLD_ORE", false], ["steel_pickaxe", "GOLD_ORE", true]]:
		w.set_tile(cell, TileDefs.id_of(case[1]))
		w.effects.clear(cell)
		_only({case[0]: 1})
		_check((w.controls.aim.judge(cell).state == "ok") == case[2], "the marker knows: %s with %s" % [case[1], case[0]])
		for i in 6:
			w.stats.stamina = 100.0
			w._gathering.strike(cell)
		_check((w.get_tile(cell) != TileDefs.id_of(case[1])) == case[2], "and so do the hits")

	print("Melting")
	for case: Array in [[{"tin_ore": 2, "wood": 1}, "tin_ingot", 1], [{"silver_ore": 2, "coal": 1}, "silver_ingot", 1],
			[{"copper_ingot": 2, "tin_ingot": 1}, "bronze_ingot", 3], [{"iron_ingot": 1, "coal": 2}, "steel_ingot", 1],
			[{"iron_ingot": 1, "charred_log": 2}, "steel_ingot", 1]]:
		_only(case[0])
		_check(_recipe(case[1])["near"] == "furnace" and Crafting.craft(_recipe(case[1]), inv) and inv.all() == {case[1]: case[2]}, "%s from %s" % [case[1], case[0]])

	print("Gear")
	var looks: Dictionary = ItemDefs.load_json("res://data/characters.json")
	for id in NEW:
		_check(Icons.has(id) and _recipe(id)["near"] == "anvil" and (looks["tools"].has(id) or looks["worn"].has(id)), "%s has a picture, a recipe and a look" % id)
	for kind: String in ["pickaxe", "axe", "sword"]:
		var steps := ["copper", "bronze", "iron", "steel"].map(func(m: String) -> int: return ItemDefs.damage("%s_%s" % [m, kind]))
		_check(steps[0] <= steps[1] and steps[1] <= steps[2] and steps[2] < steps[3], "each %s is as good or better than the last %s" % [kind, steps])
	for metal: Array in [["bronze", 8], ["iron", 10], ["gold", 12], ["steel", 14]]:
		var total := 0
		for part: String in ["helmet", "chestplate", "boots"]:
			total += ItemDefs.defense("%s_%s" % [metal[0], part])
		_check(total == metal[1], "a set of %s gives %d defence" % [metal[0], total])

	print("Silver")
	var slime: Enemy = Enemy.new()
	slime.setup(w)
	slime.position = w.player.position + Vector2(60, 0)
	w.add_child(slime)
	for case: Array in [["silver_sword", 15], ["iron_sword", 9]]:
		_only({case[0]: 1})
		slime.hp = 40
		Creature.hit_all([slime], w.player.position, slime.global_position, 8.0, ItemDefs.damage(case[0]))
		_check(40 - slime.hp == case[1], "%s takes %d off a slime" % [case[0], 40 - slime.hp])
	slime.night = false
	_only({"silver_sword": 1})
	slime.hp = 40
	Creature.hit_all([slime], w.player.position, slime.global_position, 8.0, 8)
	_check(slime.hp == 32, "and 8 off anything else")
	var night := []
	for def: Dictionary in ItemDefs.load_json("res://data/creatures.json"):
		if def.get("night", false):
			night.append(def["id"])
	_check(night == ["bat", "spider", "wisp", "grave_hound", "shade"], "so do bats, spiders, the dead of the city and shades")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _recipe(id: String) -> Dictionary:
	return Crafting.recipes().filter(func(r: Dictionary) -> bool: return r["id"] == id)[0]


## Only these in the bag, the first in the hand.
func _only(items: Dictionary) -> void:
	for id: String in inv.all().keys():
		inv.remove(id, inv.count(id))
	inv.select(0)
	for id: String in items:
		inv.add(id, items[id])


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
