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
	_check(Crafting.craft(recipe, bag) and bag.count("cooked_trout") == 1 and bag.count("trout") == 0, "a cooked trout stays a trout")
	_check(not Crafting.can_craft(recipe, bag), "no cooking without a fish")
	var meat_recipe: Dictionary = Crafting.recipes().filter(func(r: Dictionary) -> bool: return r["id"] == "cooked_meat")[0]
	bag.add("boar_meat", 1)
	bag.add("snake_meat", 1)
	for i in bag.slots.size():
		if bag.slots[i] != null and bag.slots[i][0] == "snake_meat":
			bag.select(i)
	_check(Crafting.craft(meat_recipe, bag) and bag.count("cooked_snake_meat") == 1 and bag.count("boar_meat") == 1, "the meat in your hand is cooked first")
	_check(Crafting.craft(meat_recipe, bag) and bag.count("cooked_boar_meat") == 1, "then the rest")
	bag.add("goat_meat", 4)
	bag.add("mushroom", 3)
	var bait: Dictionary = Crafting.recipes().filter(func(r: Dictionary) -> bool: return r["id"] == "boar_bait")[0]
	_check(Crafting.craft(bait, bag) and bag.count("goat_meat") == 0, "recipes that ask for meat take any kind")

	var icons: Image = load(Icons.PATH).get_image()
	for id: String in Crafting.members("meat") + Crafting.members("fish"):
		var done := ItemDefs.cooked(id)
		var better := ItemDefs.food_value(done) > ItemDefs.food_value(id) and ItemDefs.value(done, "risk") == 0.0
		var raw_icon := icons.get_region(Rect2i(Icons.region(id)))
		var done_icon := icons.get_region(Rect2i(Icons.region(done)))
		var same := true
		for x in 16:
			for y in 16:
				same = same and (raw_icon.get_pixel(x, y).a > 0.5) == (done_icon.get_pixel(x, y).a > 0.5)
		_check(better and same, "%s is safer and better than %s, with the same shape" % [done, id])

	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
