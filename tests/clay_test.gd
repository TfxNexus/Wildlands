extends SceneTree
## Three clays: where you dig them, bricks in three colours, the jug and the clay salve (2.3).
##   godot --headless --path . -s tests/gems_test.gd

const FIRED := {"clay_block": ["brick_wall", "bricks"], "white_clay_block": ["white_clay_wall", "white_clay_bricks"],
	"blue_clay_block": ["blue_clay_wall", "blue_clay_bricks"]}

var w: Node2D
var inv: Inventory
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Drops.instant = true
	SaveSystem.base = "user://test_clay_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_clay.cfg"
	Totals.path = "user://test_clay_totals.json"
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.spawner.set_process(false)
	w.animals.set_process(false)
	inv = w.inventory

	var here: Vector2i = w.world_to_cell(w.player.position)
	var spot := here + Vector2i.RIGHT

	print("Where they are")
	for case: Array in [["SWAMP", "blue_clay_block"], ["MOUNTAIN", "white_clay_block"], ["SAND", "clay_block"], ["DESERT", "clay_block"]]:
		_check(case[1] in TileDefs.get_def(TileDefs.id_of(case[0]))["soil"], "%s: %s" % case)

	print("Baking")
	w.set_tile(here + Vector2i.LEFT, w.T.FURNACE)
	for clay: String in FIRED:
		_only({clay: 4, "wood": 2})
		_check(Crafting.craft(_recipe("brick_wall"), inv) and inv.count(FIRED[clay][0]) == 2, "%s makes %s" % [clay, FIRED[clay][0]])
		_check(Crafting.craft(_recipe("bricks"), inv) and inv.count(FIRED[clay][1]) == 4, "and %s" % FIRED[clay][1])
		for id: String in FIRED[clay]:
			_check(Icons.has(id) and w.building.PIECES.has(id) and w.building.hits_needed(id) > 0, "%s can be built" % id)
		_check(w.building.hits_needed(FIRED[clay][0]) == w.building.hits_needed("marble_wall"), "as strong as stone")
		_check(w.building.hits_needed(FIRED[clay][1]) == w.building.hits_needed("bricks"), "paving comes up like any other")
		w.set_tile(spot, w.T.GRASS)
		inv.select(inv.slots.find(inv.slots.filter(func(s: Variant) -> bool: return s != null and s[0] == FIRED[clay][0])[0]))
		w.set_tile(spot, TileDefs.id_of(w.building.PIECES[FIRED[clay][0]]))
		_check(not w.is_walkable(spot), "the wall stands in the way")
		w.set_tile(spot, w.T.GRASS)
	_only({"clay_block": 1, "blue_clay_block": 1, "wood": 1})
	_check(not Crafting.craft(_recipe("brick_wall"), inv), "a wall is one colour")

	print("Jug and salve")
	_only({"clay_block": 2, "blue_clay_block": 2, "wood": 1})
	_check(Crafting.craft(_recipe("jug"), inv) and inv.all() == {"jug": 1}, "four of any clay make a jug")
	_only({"white_clay_block": 2, "wood": 1})
	_check(Crafting.craft(_recipe("jug"), inv) and inv.all() == {"jug": 1}, "two are enough if they are white")
	_only({"blue_clay_block": 1, "herb": 1})
	_check(Crafting.craft(_recipe("clay_salve"), inv) and inv.all() == {"salve": 1}, "blue clay stretches the herbs")
	w.set_tile(spot, w.T.WATER)
	for case: Array in [[{"jug": 1}, 6], [{"waterskin": 1}, 3], [{"jug": 1, "waterskin": 1}, 9]]:
		_only(case[0])
		w.stats.thirst = 50.0
		w.survival.use_water(spot)
		_check(inv.count("water") == case[1], "%s holds %d sips" % [case[0].keys(), case[1]])
	w.drops.throw(inv.slots.find(inv.slots.filter(func(s: Variant) -> bool: return s != null and s[0] == "jug")[0]), 1)
	_check(inv.count("jug") == 0 and inv.count("water") == 3, "giving up the jug leaves what the waterskin holds")
	w.set_tile(spot, w.T.GRASS)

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
