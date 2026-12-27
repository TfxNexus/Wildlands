extends SceneTree
## Kinds of fish (2.0).
##   godot --headless --path . -s tests/fish_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var catches = load("res://catches.gd")
	var names := func(water: String, biome: String, deep: bool) -> Array:
		return catches.options(water, biome, deep).map(func(e: Dictionary) -> String: return e["item"])
	_check(names.call("pond", "swamp", false) == ["fish", "catfish"], "swamp ponds have catfish")
	_check(names.call("pond", "snow", false) == ["fish", "trout"], "cold ponds have trout")
	_check(not "tuna" in names.call("sea", "", false) and "tuna" in names.call("sea", "", true), "tuna need deep water")
	_check(names.call("cave", "cave", false) == ["cave_fish"], "caves have their own fish")
	var plain := 0
	var lucky := 0
	for i in 100:
		plain += int(catches.pick("sea", "", true, false, (i + 0.5) / 100.0) == "tuna")
		lucky += int(catches.pick("sea", "", true, true, (i + 0.5) / 100.0) == "tuna")
	_check(lucky > plain, "a better rod finds more rare fish")

	var bag := Inventory.new()
	bag.add("trout", 1)
	var recipe: Dictionary = Crafting.recipes().filter(func(r: Dictionary) -> bool: return r["id"] == "cooked_fish")[0]
	_check(Crafting.craft(recipe, bag) and bag.count("cooked_fish") == 1 and bag.count("trout") == 0, "any fish can be cooked")
	_check(not Crafting.can_craft(recipe, bag), "but not without one")

	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
