extends SceneTree
## The Core, level -3: its land, the shafts, magma, heat, the ancient forge, metals and saves (3.5, D-165).
##   godot --headless --path . -s tests/core_test.gd

const SEEDS: Array[int] = [12345, 7, 99]

var state: Node
var w: Node2D
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failed += 1


func _start() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.spawner.enabled = false
	w.animals.enabled = false
	w.water_life.enabled = false


func _run() -> void:
	state = root.get_node("GameState")
	SaveSystem.base = "user://test_core_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_core.cfg"
	Totals.path = "user://test_core_totals.json"
	Drops.instant = true
	_levels()
	_land()
	await _start()
	await _shaft()
	await _regions()
	_places()
	await _magma()
	_heat()
	await _forge()
	_tools()
	await _own_ways()
	await _saved()
	_older_world()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	quit(mini(failed, 1))


func _named(type: int) -> String:
	return TileDefs.get_def(type)["name"]


func _levels() -> void:
	print("Levels")
	for cell: Vector2i in [Vector2i(3, -4000), Vector2i(-9000, 5000), Vector2i.ZERO]:
		var core := Levels.on(cell, -3)
		_check(Levels.of(core) == -3 and Levels.is_core(core) and Levels.is_deep(core) and Levels.is_cave(core) and Levels.flat(core) == cell
			and Levels.from_row(Levels.to_row(core)) == core and not Levels.is_core(Levels.on(cell, -2)), "%s in the Core" % cell)
	_check(CaveRegions.level_of("Silent foundry") == -3 and CaveRegions.level_of("Buried city") == -2 and CaveRegions.first_row(-3) == 10, "regions know their level")


func _land() -> void:
	print("Land")
	CaveGenerator.rules = SaveSystem.WORLD_GEN
	for number in SEEDS:
		var map := EndlessGenerator.new(number, SaveSystem.WORLD_GEN)
		var open := {}
		var seen := {}
		var lights := 0
		for x in 150:
			for y in 150:
				var cell := Levels.on(Vector2i(x - 75, y - 75), -3)
				var def := TileDefs.get_def(map.tile_at(cell))
				seen[def["name"]] = int(seen.get(def["name"], 0)) + 1
				if def["walkable"] and not def.has("deadly"):
					open[cell] = true
				lights += int(def.has("glow"))
		var share := open.size() / 22500.0
		_check(share > 0.3 and share < 0.75, "seed %d: %d%% to walk on, %d%% magma" % [number, share * 100, seen.get("MAGMA", 0) / 225.0])
		_check(_largest(open) > open.size() * 0.75, "most of it without touching magma (%d of %d)" % [_largest(open), open.size()])
		_check(lights > 60 and seen.get("ADAMANT_ORE", 0) > 15 and seen.get("NIGHT_ORE", 0) > 10 and not seen.has("WATER") and not seen.has("CHASM"),
			"%d lights, %d adamant, %d nightsteel, no water" % [lights, seen.get("ADAMANT_ORE", 0), seen.get("NIGHT_ORE", 0)])
		var shafts := 0
		var good := true
		for x in range(-3, 3):
			for y in range(-3, 3):
				var shaft: Variant = map.core_shaft_in(CoreGenerator.shaft_region(Levels.on(Vector2i.ZERO, -2)) + Vector2i(x, y))
				if shaft == null:
					continue
				shafts += 1
				var ladder := Levels.on(shaft, -3)
				good = good and _named(map.tile_at(shaft)) == "CORE_SHAFT" and _named(map.tile_at(ladder)) == "CAVE_EXIT"
				for step: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
					good = good and TileDefs.is_walkable(map.tile_at(shaft + step)) and _named(map.tile_at(ladder + step)) == "CAVE_FLOOR"
		_check(shafts >= 8 and good, "%d shafts in 36 areas, with free floor round both ends" % shafts)


func _largest(open: Dictionary) -> int:
	var seen := {}
	var best := 0
	for from: Vector2i in open:
		if seen.has(from):
			continue
		var queue: Array[Vector2i] = [from]
		seen[from] = true
		var next := 0
		while next < queue.size():
			for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if open.has(queue[next] + way) and not seen.has(queue[next] + way):
					seen[queue[next] + way] = true
					queue.append(queue[next] + way)
			next += 1
		best = maxi(best, queue.size())
	return best


func _here() -> Vector2i:
	return w.world_to_cell(w.player.position)


func _shaft() -> void:
	print("Down a natural shaft")
	_check(w.creative.find_site("core shaft") and w.level == -2, "creative mode finds one in the Deeps")
	var shaft: Vector2i = _here() + Vector2i.UP
	_check(_named(w.get_tile(shaft)) == "CORE_SHAFT" and w.controls.aim.is_usable(shaft), "it is right behind you")
	w.discoveries._look_below(_here(), [] as Array[Vector2i])
	_check(state.found.has(shaft) and state.found[shaft]["type"] == "core shaft", "and goes into the journal")
	var before: int = w.difficulty_level()
	_check(w.caves.interact(shaft) and w.level == -3, "right click takes you down")
	await process_frame
	_check(_here() == Levels.on(shaft, -3) + Vector2i.DOWN, "you stand by the ladder")
	_check(w.difficulty_level() == before + 4, "more dangerous than the Deeps")
	_check(w.clock.color == w.core_regions.light(_here()), "lit by the Core itself")
	var rock: Texture2D = TileArt.object_sheet("core_rock")["texture"]
	var walls: Array = w._chunks.objects.keys().filter(func(c: Vector2i) -> bool: return TileDefs.get_def(w.get_tile(c)).get("rock", false))
	_check(walls.size() > 20 and walls.all(func(c: Vector2i) -> bool: return w._chunks.objects[c].texture == rock), "%d walls in the rock of the Core" % walls.size())
	_check(w._chunks._terrain(_here()) == TileArt.CORE, "and its own floor")
	_check(w.caves.interact(Levels.on(shaft, -3)) and w.level == -2 and _here() == shaft + Vector2i.DOWN, "the ladder leads back to the Deeps")
	w.caves.interact(shaft)
	w.minimap.update()
	_check(w.minimap.is_explored(_here()), "the map knows the Core")


func _regions() -> void:
	print("Regions")
	for name: String in CaveRegions.CORE_NAMES:
		_check(w.creative.find_site(name.to_lower()) and w.level == -3 and w.animals.region_at(_here()) == name, "creative goes to the " + name.to_lower())
		var kinds := {}
		for i in 80:
			kinds[w.animals.kind_for("cave", name)] = true
		_check(kinds.size() == 3, "with creatures of their own: %s" % ", ".join(kinds.keys()))
		for i in 20:
			await process_frame
		var at := _here() + Vector2i.RIGHT
		w.set_tile(at, TileDefs.id_of(["CINDER_MELON", "GLASS_THORN", "WIRE_VINE"][CaveRegions.CORE_NAMES.find(name)]))
		_check(w._chunks.objects.has(at) and not w.is_open(at), "and a plant")
		w.set_tile(at, w.T.CAVE_FLOOR)


func _places() -> void:
	print("Places")
	for id: String in ["heart of fire", "last camp", "black gate", "ring of glass", "ancient forge", "assembly hall"]:
		_check(w.creative.find_site(id) and w.level == -3, "%s is somewhere" % id)
		var place: Array = w.caves.whole_place_at(_here())
		_check(not place.is_empty() and place[0] == id, "and you stand in it")
		_check(w.caves._loot_of(_here()) == CavePlaces.def_of(id)["chest"] and not DropTables.roll(CavePlaces.def_of(id)["chest"]).is_empty(), "with a chest worth opening")


func _magma() -> void:
	print("Magma")
	w.creative.find_site("magma fields")
	await process_frame
	var at := _here() + Vector2i.RIGHT
	for step in 3:
		w.set_tile(at + Vector2i(step, 0), TileDefs.id_of("MAGMA"))
	_check(w.is_open(at) and not w.can_spawn_at(at), "you could walk into it, creatures don't appear there")
	w.player.position = w.cell_to_world(at + Vector2i.DOWN * 3)
	var beast: Creature = w.animals.spawn_at(at + Vector2i.LEFT, "ember_hound", false, true)
	_check(beast != null, "an ember hound beside it")
	_check(beast != null and not w.bodies.creature_can_go(beast, w.cell_to_world(at)), "nor do they walk in")
	if beast != null:
		beast.queue_free()
	var picture: Sprite2D = w._chunks.objects[at + Vector2i.RIGHT]
	_check(picture.region_rect.position.x / 16.0 == 10.0 and picture.material is ShaderMaterial, "its picture joins its neighbours")
	w.stats.health = 100.0
	w.player.position = w.cell_to_world(at)
	w.hazards.advance(0.1)
	w.hazards.advance(0.5)
	var bare: float = 100.0 - w.stats.health
	_check(bare >= 10.0 and w.player.speed_scale < 0.6, "it burns (%.1f) and holds you" % bare)
	w.inventory.add("adamant_boots", 1)
	w.survival.wear("adamant_boots")
	w.stats.health = 100.0
	w.hazards._on = -1
	w.hazards.advance(0.1)
	w.hazards.advance(0.5)
	_check(100.0 - w.stats.health < bare * 0.85, "adamant boots help (%.1f)" % (100.0 - w.stats.health))
	w.player.position = w.cell_to_world(at + Vector2i.LEFT)
	w.inventory.add("waterskin", 1)
	w.inventory.add("water", 1)
	w.caves.cool(at)
	_check(w.get_tile(at) == w.T.CAVE_FLOOR and w.inventory.count("obsidian") == 1 and w.inventory.count("water") == 0, "a sip of water makes it black glass")
	w.caves.cool(at + Vector2i.RIGHT)
	_check(_named(w.get_tile(at + Vector2i.RIGHT)) == "MAGMA", "no water, no glass")
	w.creative.teleport(at + Vector2i.RIGHT)
	_check(_named(w.get_tile(_here())) != "MAGMA", "no ladder or teleport ends in magma")


func _heat() -> void:
	print("Heat")
	state.equipment.clear()
	w.creative.find_site("magma fields")
	var hot: float = w.survival.ambient()
	_check(hot > 125.0, "magma fields: %.0f, far too hot" % hot)
	w.creative.find_site("silent foundry")
	_check(w.survival.ambient() > Balance.num("temperature", "overheating_above") and w.survival.ambient() < hot, "the foundry is the mildest: %.0f" % w.survival.ambient())
	for id: String in ["adamant_helmet", "adamant_chestplate", "adamant_boots"]:
		w.inventory.add(id, 1)
		w.survival.wear(id)
	w.creative.find_site("magma fields")
	_check(w.survival.ambient() < Balance.num("temperature", "overheating_above"), "all adamant: %.0f" % w.survival.ambient())
	w.creative.find_site("glowcap forest")
	_check(w.survival.ambient() < 60.0, "the Deeps stay cool")


func _recipe(id: String) -> Dictionary:
	for recipe: Dictionary in Crafting.recipes():
		if recipe["id"] == id:
			return recipe
	return {}


func _forge() -> void:
	print("The ancient forge")
	w.creative.find_site("ancient forge")
	for i in 30:
		await process_frame
	var at := Vector2i.MAX
	for cell: Vector2i in w._chunks.objects:
		if _named(w.get_tile(cell)) == "CORE_FORGE" and Vector2(cell - _here()).length() < 20.0:
			at = cell
	_check(at != Vector2i.MAX and w.controls.aim.is_usable(at), "there it stands")
	w.creative.teleport(at + Vector2i.DOWN)
	w.caves.interact(at)
	_check(_named(w.get_tile(at)) == "CORE_FORGE" and not w.survival.near_core_forge(), "cold without a machine heart")
	_check(_recipe("machine_heart")["near"] == "anvil", "which you find, or make")
	w.inventory.add("machine_heart", 1)
	_check(w.caves.interact(at) and _named(w.get_tile(at)) == "CORE_FORGE_LIT" and w.inventory.count("machine_heart") == 0, "one wakes it up")
	_check(w.survival.near_core_forge() and w.craft_menu.is_near("core_forge") and not w.survival.near_furnace(), "the craft menu knows it")
	w.inventory.add("adamant_ore", 3)
	w.inventory.add("coal", 4)
	w._actions.craft(_recipe("adamant_ingot"))
	_check(w.inventory.count("adamant_ingot") == 1 and w.inventory.count("adamant_ore") == 0, "it melts adamant")
	w.inventory.add("nightsteel_ore", 3)
	w.inventory.add("obsidian", 1)
	w.creative.teleport(at + Vector2i(0, 9))
	w._actions.craft(_recipe("nightsteel_ingot"))
	_check(w.inventory.count("nightsteel_ingot") == 0, "nothing far away from it")


func _tools() -> void:
	print("Metals")
	for id: String in w.inventory.all():
		w.inventory.remove(id, w.inventory.count(id))
	var wall := _here() + Vector2i.RIGHT
	for case: Array in [["ADAMANT_ORE", "gold_ore", "iron_pickaxe", "steel_pickaxe", "adamant_ore"], ["NIGHT_ORE", "", "steel_pickaxe", "adamant_pickaxe", "nightsteel_ore"],
			["OBSIDIAN_SPIRE", "", "iron_pickaxe", "steel_pickaxe", "obsidian"]]:
		var had: int = w.inventory.count(case[4])
		for i in 2:
			w.set_tile(wall, TileDefs.id_of(case[0]))
			for tool: String in ["iron_pickaxe", "steel_pickaxe", "adamant_pickaxe"]:
				w.inventory.remove(tool, w.inventory.count(tool))
			w.inventory.add(case[2 + i], 1)
			for slot in 9:
				if w.inventory.held() != case[2 + i]:
					w.inventory.select(slot)
			for n in 30:
				if _named(w.get_tile(wall)) == case[0]:
					w.player.facing = Vector2i.RIGHT
					w.controls.mouse_aim = false
					w.stats.stamina = 100.0
					w._gathering.strike(wall)
			_check((_named(w.get_tile(wall)) == case[0]) == (i == 0), "%s %s with the %s" % [case[0], "stays" if i == 0 else "breaks", case[2 + i]])
		_check(w.inventory.count(case[4]) > had, "and gives %s" % case[4])
	_check(ItemDefs.value("nightsteel_sword", "damage") > ItemDefs.value("steel_sword", "damage") and ItemDefs.defense("adamant_chestplate") > ItemDefs.defense("steel_chestplate"), "better than steel")


func _own_ways() -> void:
	print("Your own ways")
	w.creative.find_site("glowcap forest")
	await process_frame
	var spot := _here() + Vector2i.LEFT
	w.set_tile(spot, w.T.CAVE_FLOOR)
	_check(w.building.why_not("mine_shaft", spot) == "", "a mine shaft can go down from the Deeps")
	w.inventory.add("mine_shaft", 1)
	w.building.put("mine_shaft", spot)
	_check(w.caves.interact(spot) and w.level == -3, "and it leads to the Core")
	var low := _here() + Vector2i.RIGHT
	w.set_tile(low, w.T.CAVE_FLOOR)
	_check(w.building.why_not("mine_shaft", low) == "The rock is too hard here", "which is the end")
	w.creative.change_level(true)
	_check(w.level == -3, "nothing below")
	_check(w.lifts.problem(Levels.on(low, -2)) == "" and w.lifts.problem(low) != "", "a lift comes as far as the shaft")
	w.creative.teleport(spot + Vector2i.DOWN)
	w.caves.fall(_here())
	_check(w.level == -3, "a chasm of the Deeps drops you here")


func _saved() -> void:
	print("Saved")
	w.stats.health = 100.0
	w.creative.find_site("ancient forge")
	await process_frame
	var here := _here()
	w.set_tile(here + Vector2i.RIGHT, TileDefs.id_of("CORE_LAMP"))
	_check(w._saver.save(), "saved")
	w.queue_free()
	await process_frame
	await process_frame
	_check(state.load_game() == "", "loaded")
	state.pending_load = true
	await _start()
	_check(w.level == -3 and _here() == here and _named(w.get_tile(here + Vector2i.RIGHT)) == "CORE_LAMP", "you wake up on the same spot")


func _older_world() -> void:
	print("Older worlds")
	CaveGenerator.rules = 19
	var map := EndlessGenerator.new(12345, 19)
	var none := true
	for x in range(-3, 3):
		for y in range(-3, 3):
			none = none and map.core_shaft_in(CoreGenerator.shaft_region(Levels.on(Vector2i.ZERO, -2)) + Vector2i(x, y)) == null
	_check(none, "their Deeps stay as they were")
	CaveGenerator.rules = 11
	map = EndlessGenerator.new(12345, 11)
	var forge: Dictionary = map.places_of(Levels.on(Vector2i.ZERO, -3)).nearest("ancient forge", Levels.on(Vector2i.ZERO, -3), 20)
	_check(not forge.is_empty(), "and the Core with its forges is there for a shaft you build")
