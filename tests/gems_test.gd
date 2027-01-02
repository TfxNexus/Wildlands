extends SceneTree
## Gems: where they are, cutting them, and what each ring does (2.3).
##   godot --headless --path . -s tests/gems_test.gd

const GEMS: Array[String] = ["quartz", "amber", "ruby", "sapphire", "emerald"]

var w: Node2D
var inv: Inventory
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Drops.instant = true
	SaveSystem.base = "user://test_gems_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_gems.cfg"
	Totals.path = "user://test_gems_totals.json"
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
	var amounts := GEMS.map(func(gem: String) -> int: return found.get(TileDefs.id_of(gem.to_upper() + "_VEIN"), 0))
	print("     %s: %s, gold %d" % [GEMS, amounts, found.get(w.T.GOLD_ORE, 0)])
	_check(amounts.all(func(n: int) -> bool: return n > 0 and n < 150), "every gem is there, and rare")
	var cell: Vector2i = w.world_to_cell(w.player.position) + Vector2i.RIGHT
	for case: Array in [["pickaxe", "amber", true], ["pickaxe", "ruby", false], ["copper_pickaxe", "ruby", true]]:
		w.set_tile(cell, TileDefs.id_of(case[1].to_upper() + "_VEIN"))
		w.effects.clear(cell)
		_only({case[0]: 1})
		for i in 6:
			w.stats.stamina = 100.0
			w._gathering.strike(cell)
		_check((inv.count(case[1] + "_rough") > 0) == case[2], "%s with a %s" % [case[1], case[0]])

	print("Cutting and rings")
	var cut := _recipe("gem")
	var ring := _recipe("ring")
	for gem in GEMS:
		_only({gem + "_rough": 2, "gold_ingot": 1})
		_check(Crafting.craft(cut, inv) and inv.count(gem + "_gem") == 1, "%s is cut" % gem)
		_check(Crafting.craft(ring, inv) and inv.all() == {gem + "_ring": 1}, "and set in a ring")
		_check([gem + "_rough", gem + "_gem", gem + "_ring"].all(func(id: String) -> bool: return Icons.has(id)), "with pictures")
	_only({"crystal": 2, "silver_ingot": 1})
	_check(Crafting.craft(cut, inv) and Crafting.craft(ring, inv) and inv.all() == {"quartz_ring": 1}, "crystals are cut like quartz, and silver will do")
	_only({"ruby_gem": 1, "emerald_gem": 1, "gold_ingot": 2})
	var made := {}
	for i in 2:
		made[Crafting.output_id(ring, inv)] = true
		Crafting.step_kind(ring, "cut_gem", inv)
	_check(made.has("ruby_ring") and made.has("emerald_ring"), "you choose the stone")
	w.craft_menu.set_open(true)
	w.craft_menu.choose(ring)
	w.craft_menu.look_up("sapphire_gem")
	_check(w.craft_menu._chosen["id"] == "gem" and Crafting.output_id(cut, inv) == "sapphire_gem", "a click on a sapphire shows how to cut one")
	w.craft_menu.show_tab(0)
	w.craft_menu._search.text = "ruby"
	w.craft_menu._on_typed("ruby")
	_check(w.craft_menu._cards.size() == 4, "a search for ruby finds the cut, the ring, the ember staff and the machine heart")
	w.craft_menu.set_open(false)
	Crafting.picked.clear()
	_check(", ".join(ItemStats.lines("ruby_gem")).contains("Ruby ring"), "a ruby says what it is for")

	print("What they do")
	var rings := {}
	for gem in GEMS:
		rings[gem + "_ring"] = 1
	rings["wood"] = 1
	_only(rings)
	inv.select(8)
	var plain: int = w.attack_damage()
	w.survival.wear("ruby_ring")
	_check(w.attack_damage() == plain + 2, "ruby: 2 more damage")
	w.survival.wear("sapphire_ring")
	w.survival.wear("emerald_ring")
	_check(not w.survival.is_upgrade("amber_ring"), "a new ring doesn't push out the ones you chose")
	var water := []
	for id: String in ["ruby_ring", "sapphire_ring"]:
		root.get_node("GameState").equipment.clear()
		w.survival.wear(id)
		w.stats.thirst = 50.0
		w.stats.warmth = 50.0
		w.survival.advance(10.0)
		water.append(50.0 - w.stats.thirst)
	_check(is_equal_approx(water[1], water[0] * 0.6), "sapphire: thirst goes down slower (%s)" % [water])
	w.survival.wear("emerald_ring")
	w.survival.advance(0.01)
	w.stats.cure()
	w.stats.add_poison(9.0)
	_check(w.stats.poison < 3.2, "emerald: 9 seconds of poison become %.1f" % w.stats.poison)
	w.stats.cure()
	w.clock.plain = Color.BLACK
	var cold: float = w.survival.ambient()
	w.survival.wear("amber_ring")
	var warm: float = w.survival.ambient()
	_check(cold < 50.0 and is_equal_approx(warm, (cold + 50.0) / 2.0), "amber: %d degrees feel like %d" % [cold, warm])
	w.lights.update(0.1, Color.BLACK)
	var small: float = w.lights.player_light.texture_scale
	w.survival.wear("quartz_ring")
	w.lights.update(0.1, Color.BLACK)
	_check(w.lights.player_light.texture_scale > small * 1.5 and w.survival.worn_in("quartz_ring") != "", "quartz: it glows")
	w.survival.unequip(w.survival.worn_in("quartz_ring"))
	_check(w.survival.worn_value("light") == 0.0, "off again")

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
