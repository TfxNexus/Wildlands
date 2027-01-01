extends SceneTree
## Fibres and hides: where they come from, cloth, and clothes that differ by what they are made of (2.3).
##   godot --headless --path . -s tests/gems_test.gd

const FIBRES := {"fiber": "plant", "cotton": "cotton", "wool": "wool", "silk": "silk"}
const HIDES := {"hide": "plain", "thick_hide": "thick", "scale_hide": "scale"}

var w: Node2D
var inv: Inventory
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Drops.instant = true
	SaveSystem.base = "user://test_cloth_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_cloth.cfg"
	Totals.path = "user://test_cloth_totals.json"
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.spawner.set_process(false)
	w.animals.set_process(false)
	inv = w.inventory

	print("Where they come from")
	var plants := 0
	var grass := 0
	for x in range(-300, 300):
		for y in range(-100, 100):
			var tile: int = w.map.generator.tile_at(Vector2i(x, y))
			plants += int(tile == w.T.COTTON)
			grass += int(tile == w.T.GRASS)
	_check(plants > 20 and plants < grass * 0.02, "cotton grows in the grass (%d in %d)" % [plants, grass])
	var cell: Vector2i = w.world_to_cell(w.player.position) + Vector2i.RIGHT
	w.set_tile(cell, w.T.COTTON)
	_only({})
	for i in 6:
		w.stats.stamina = 100.0
		w._gathering.strike(cell)
	_check(inv.count("cotton") >= 2 and w.get_tile(cell) == w.T.GRASS, "picked by hand")
	var tables: Dictionary = ItemDefs.load_json("res://data/drops.json")["tables"]
	for case: Array in [["goat", "wool"], ["spider", "silk"], ["boar", "thick_hide"], ["great_boar", "thick_hide"], ["snake", "scale_hide"], ["turtle", "scale_hide"]]:
		_check(tables[case[0]].any(func(d: Dictionary) -> bool: return d["item"] == case[1] and d["chance"] == 1.0), "%s: %s" % case)

	print("Making clothes")
	for raw: String in FIBRES:
		_only({raw: 9})
		_check(Crafting.craft(_recipe("cloth"), inv, 3) and inv.all() == {FIBRES[raw] + "_cloth": 3}, "%s is woven" % raw)
		_check(Crafting.craft(_recipe("tunic"), inv) and inv.all() == {FIBRES[raw] + "_tunic": 1}, "and sewn")
	for raw: String in HIDES:
		_only({raw: 5, "cotton": 2})
		_check(Crafting.craft(_recipe("vest"), inv) and inv.all() == {HIDES[raw] + "_vest": 1}, "a vest of %s, with any fibre" % raw)
	_only({"cotton": 2, "wool": 1})
	_check(not Crafting.craft(_recipe("cloth"), inv) and Crafting.craft(_recipe("rope"), inv), "cloth takes one kind, rope takes any mix")
	_only({"wood": 4, "wool_cloth": 2})
	_check(Crafting.craft(_recipe("bed"), inv), "a bed can have cloth instead of hide")

	print("What they do")
	var wardrobe := {}
	for id in ItemDefs.order():
		if id.ends_with("_tunic") or id.ends_with("_vest"):
			wardrobe[id] = 1
			_check(Icons.has(id) and CharacterArt.shows(id), "%s has a picture and a worn look" % id)
	_check(wardrobe.size() == 7, "seven pieces")
	wardrobe["emerald_ring"] = 1
	_only(wardrobe)
	w.clock.plain = Color.BLACK
	var cold: float = w.survival.ambient()
	w.survival.wear("wool_tunic")
	_check(is_equal_approx(w.survival.ambient(), cold + 30.0), "wool is the warmest")
	w.survival.wear("cotton_tunic")
	_check(cold < 50.0 and is_equal_approx(w.survival.ambient(), lerpf(cold, 50.0, 0.4)), "cotton softens the cold")
	w.survival.unequip("body")
	w.clock.plain = Color.WHITE
	w.survival._biome = "desert"
	var rules: Dictionary = Balance.section("temperature")["biomes"]
	var before: Dictionary = rules.duplicate()
	for biome: String in before:
		rules[biome] = before["desert"]
	var hot: float = w.survival.ambient()
	w.survival.wear("cotton_tunic")
	_check(hot > 50.0 and is_equal_approx(w.survival.ambient(), lerpf(hot, 50.0, 0.4)), "and the heat")
	for biome: String in before:
		rules[biome] = before[biome]
	var tired := []
	for id: String in ["cotton_tunic", "silk_tunic"]:
		w.survival.wear(id)
		w.survival.advance(0.01)
		w.stats.stamina = 100.0
		w.stats.tick(1.0, 50.0, true)
		tired.append(100.0 - w.stats.stamina)
	_check(is_equal_approx(tired[1], tired[0] * 0.7), "sprinting in silk tires you less (%s)" % [tired])
	w.survival.wear("scale_vest")
	w.survival.advance(0.01)
	w.stats.cure()
	w.stats.add_poison(10.0)
	_check(is_equal_approx(w.stats.poison, 5.0), "scales halve poison")
	w.stats.cure()
	w.survival.wear("emerald_ring")
	w.survival.advance(0.01)
	w.stats.add_poison(10.0)
	_check(w.stats.poison == 0.0, "with an emerald ring too, nothing is left of it")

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
