extends SceneTree
## The anvil and gold armour (1.9).
##   godot --headless --path . -s tests/forge_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://forge_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://forge_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://forge_test_totals.json"
	var w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame

	var recipe: Dictionary = Crafting.recipes().filter(func(r: Dictionary) -> bool: return r["id"] == "gold_chestplate")[0]
	w.inventory.add("gold_ingot", 5)
	w.inventory.add("hide", 2)
	w._actions.craft(recipe)
	_check(w.inventory.count("gold_chestplate") == 0, "no forging without an anvil")
	w.set_tile(w.world_to_cell(w.player.position) + Vector2i.RIGHT, TileDefs.id_of("ANVIL"))
	w._actions.craft(recipe)
	_check(w.inventory.count("gold_chestplate") == 1, "forged beside an anvil")
	for id: String in ["gold_helmet", "gold_boots"]:
		w.inventory.add(id, 1)
		w.survival.wear(id)
	_check(w.survival.defense() == 12, "the gold set gives 12 defence")
	_check(Crafting.recipes().all(func(r: Dictionary) -> bool:
		var id := Crafting.output_id(r)
		return not (id.begins_with("iron_") or id.begins_with("gold_") or id.begins_with("copper_")) \
			or id.ends_with("_ingot") or r.get("near", "") == "anvil"), "all metal gear needs the anvil")
	_check(Crafting.tabs().all(func(t: String) -> bool:
		return Crafting.recipes().filter(func(r: Dictionary) -> bool: return r["tab"] == t).size() <= 9), "tabs fit")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
