extends SceneTree
## Every region of the caves and the Deeps has its own plant, ore and light (2.7, D-120).
##   godot --headless --path . -s tests/region_life_test.gd

const AREA := 150

var state: Node
var w: Node2D
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failed += 1


func _run() -> void:
	state = root.get_node("GameState")
	SaveSystem.base = "user://test_life_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_life.cfg"
	Totals.path = "user://test_life_totals.json"
	Drops.instant = true
	_land()
	_older()
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.spawner.enabled = false
	w.animals.enabled = false
	w.water_life.enabled = false
	w.survival.set_process(false)
	_things()
	await _pick()
	await _light()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	quit(mini(failed, 1))


func _land() -> void:
	print("Plants and ore")
	CaveGenerator.rules = SaveSystem.WORLD_GEN
	var all := CaveGenerator.PLANTS + DeepGenerator.PLANTS
	for level in [-1, -2]:
		var names: Array[String] = CaveRegions.NAMES if level == -1 else CaveRegions.DEEP_NAMES
		var plants: Array[String] = CaveGenerator.PLANTS if level == -1 else DeepGenerator.PLANTS
		var rich: Array[String] = CaveGenerator.RICH if level == -1 else DeepGenerator.RICH
		var own := {}       # region -> its plants
		var strange := 0
		var walled := 0
		var size := {}
		var ore := {}       # [region, tile name] -> tiles
		for number: int in [12345, 7]:
			var map := EndlessGenerator.new(number, SaveSystem.WORLD_GEN)
			for x in range(-AREA, AREA, 1):
				for y in range(-AREA / 2, AREA / 2, 1):
					var cell := Levels.on(Vector2i(x * 2, y * 2), level) + Vector2i(posmod(y, 2), posmod(x, 2))   # a quarter of it all
					var name: String = TileDefs.get_def(map.tile_at(cell))["name"]
					var region := map.cave_kind(cell) if level == -1 else map.deep_region(cell)
					size[region] = size.get(region, 0) + 1
					if name in all and map.places_of(cell).at(cell).is_empty():   # not what stands in a garden
						if name == plants[region]:
							own[region] = own.get(region, 0) + 1
						else:
							strange += 1
						for step: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
							var beside := TileDefs.get_def(map.tile_at(cell + step))
							walled += int(beside.get("rock", false) or beside.has("chasm") or beside["name"] == "WATER" or beside["name"] in all)
					elif name in rich:
						ore[[region, name]] = ore.get([region, name], 0) + 1
		_check(strange == 0 and walled == 0, "level %d: every plant is where it belongs, with room to pass (%d, %d)" % [level, strange, walled])
		for region in names.size():
			if size.get(region, 0) < 1500:
				print("       (too little of %s here to judge)" % names[region])
				continue
			var share := func(at: int, tile: String) -> float: return ore.get([at, tile], 0) / float(size.get(at, 1))
			var elsewhere := 0.0
			for other in names.size():
				if rich[other] != rich[region]:
					elsewhere = maxf(elsewhere, share.call(other, rich[region])) if size.get(other, 0) > 4000 else elsewhere
			if plants[region] != "":
				_check(own.get(region, 0) > size[region] / 1200.0, "%s: %d × %s" % [names[region], own.get(region, 0), plants[region]])
			_check(share.call(region, rich[region]) > elsewhere * 1.1, "%s: %.1f%% %s, elsewhere at most %.1f%%" % [
				names[region], share.call(region, rich[region]) * 100.0, rich[region], elsewhere * 100.0])


func _older() -> void:
	print("Older worlds")
	CaveGenerator.rules = 12
	var map := EndlessGenerator.new(12345, 12)
	var bare := CaveGenerator.new(12345)   # knows nothing of kinds
	var same := true
	for x in range(-80, 80, 2):
		for y in range(-80, 80, 2):
			var cell := Levels.on(Vector2i(x, y), -1)
			same = same and map.tile_at(cell) == bare.tile_at(cell)
	_check(same, "their caves stay as they are")


func _things() -> void:
	print("Things")
	for plant in CaveGenerator.PLANTS + DeepGenerator.PLANTS:
		if plant == "":
			continue
		var type := TileDefs.id_of(plant)
		var drop: String = TileDefs.harvest(type)["drops"][0]["item"]
		_check(type >= 322 and ItemDefs.display_name(drop) != "" and Icons.has(drop), "%s gives %s" % [plant, drop])


func _pick() -> void:
	print("Picking one")
	_check(w.creative.find_site("fungus bogs") and w.level == -1, "in a fungus bog")
	var here: Vector2i = w.world_to_cell(w.player.position)
	var cell := here + Vector2i.RIGHT
	w.set_tile(cell, TileDefs.id_of("PUFFBALL"))
	await process_frame
	w._gathering.strike(cell)
	_check(state.inventory.count("puffball") > 0 and w.get_tile(cell) == TileDefs.id_of("CAVE_FLOOR"), "a puffball, and bare floor")
	_check(w.regrow_timers.has(cell), "it will grow back")
	w.stats.poison = 9.0
	w._actions.consume("puffball")
	_check(w.stats.poison == 0.0, "it cures poison")


func _light() -> void:
	print("Light")
	var seen := {}
	for name: String in CaveRegions.NAMES + CaveRegions.DEEP_NAMES:
		if not w.creative.find_site(name.to_lower()):
			continue
		for i in 3:
			await process_frame
		var here: Vector2i = w.world_to_cell(w.player.position)
		w.caves._lit_level = 9   # as if you came down a shaft
		w.caves.update()
		var light: Color = w.regions_of(here).light(here)
		seen[light] = true
		_check(w.clock.color.is_equal_approx(light) and light.get_luminance() > 0.4 and light.get_luminance() < 0.6, "%s: %s" % [name, light.to_html(false)])
	_check(seen.size() >= 9, "each has its own")
	var from: Color = w.clock.glow
	w.clock.set_underground(true, Color.WHITE, 0.01)
	_check(absf(w.clock.glow.r - from.r) < 0.011, "it changes slowly on foot")
