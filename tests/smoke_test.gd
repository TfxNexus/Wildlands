extends SceneTree
## Automated smoke test. Run from the project folder (no window needed):
##   godot --headless --path . -s tests/smoke_test.gd
## Prints one line per check and "RESULT: PASS" or "RESULT: FAIL". Exit code 1 on failure.

var _failures := 0


func _check(name: String, ok: bool) -> void:
	print(("  ok    " if ok else "  FAIL  ") + name)
	if not ok:
		_failures += 1


func _initialize() -> void:
	SaveSystem.path = "user://smoke_test_save.json"  # never touch the real save
	_delete_test_save()
	GameSettings.path = "user://smoke_test_settings.cfg"
	Totals.path = "user://smoke_test_totals.json"
	DirAccess.remove_absolute(Totals.path)
	var w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	var T = w.T

	print("World")
	_check("spawn is walkable", w.is_walkable(w.player.global_position))
	_check("water blocks movement", not w.is_walkable(w.ground.map_to_local(Vector2i(0, 0))))
	var counts := {}
	for c in w._grid.keys():
		counts[w._grid[c]] = int(counts.get(w._grid[c], 0)) + 1
	for t in [T.WATER, T.SAND, T.GRASS, T.FOREST, T.ROCK, T.BUSH, T.SNOW, T.SNOW_FOREST, T.DESERT, T.CACTUS]:
		_check("generated tile type %d exists" % t, counts.get(t, 0) > 0)
	_check("same seed gives same tile at (64,64)", w.get_tile(Vector2i(64, 64)) == int(w._grid[Vector2i(64, 64)]))

	print("Gathering")
	var forest := _find(w, T.FOREST, [T.GRASS, T.FOREST_FLOOR])
	var rock := _find(w, T.ROCK, [T.GRASS, T.SAND, T.STONE_FLOOR, T.FOREST_FLOOR])
	var bush := _find(w, T.BUSH, [T.GRASS, T.SAND])
	_check("found test cells", forest.size() == 2 and rock.size() == 2 and bush.size() == 2)
	_face(w, forest)
	_check("forest blocks movement", not w.is_walkable(w.ground.map_to_local(forest[0])))
	await process_frame
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_E
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	await process_frame
	var wood: int = w.inventory.count("wood")
	_check("E chops forest: 2-4 wood", wood >= 2 and wood <= 4)
	_check("chopped tile becomes walkable forest floor", w.get_tile(forest[0]) == T.FOREST_FLOOR and w.is_walkable(w.ground.map_to_local(forest[0])))
	_check("tree sprite removed", not w._chunks.objects.has(forest[0]))
	_face(w, rock)
	w._gathering.interact()
	_check("rock needs a pickaxe: nothing happens without one", w.get_tile(rock[0]) == T.ROCK and w.inventory.count("stone") == 0)
	w.inventory.add("wood", 6)
	_check("crafted pickaxe", Crafting.craft(_recipe("pickaxe"), w.inventory) and w.inventory.count("pickaxe") == 1)
	w._gathering.interact()
	_check("mining rock with pickaxe: 2-4 stone", w.inventory.count("stone") >= 2 and w.inventory.count("stone") <= 4)
	_check("mined rock becomes walkable stone floor", w.get_tile(rock[0]) == T.STONE_FLOOR and w.is_walkable(w.ground.map_to_local(rock[0])))
	_face(w, bush)
	w._gathering.interact()
	_check("bush gives 2-4 berries", w.inventory.count("berries") >= 2 and w.inventory.count("berries") <= 4)
	_check("picked bush is T.BUSH_PICKED", w.get_tile(bush[0]) == T.BUSH_PICKED)
	var before: Dictionary = w.inventory.all()
	w._gathering.interact()
	_check("picked bush gives nothing more", w.inventory.all() == before)
	w._gathering.update_regrow(float(TileDefs.harvest(T.BUSH)["regrow_seconds"]) + 1.0)
	_check("bush regrows", w.get_tile(bush[0]) == T.BUSH)
	_check("inventory remove can't go negative", not w.inventory.remove("wood", 999))

	print("Crafting")
	_check("recipes loaded from data", Crafting.recipes().size() >= 3 and not _recipe("axe").is_empty() and not _recipe("campfire").is_empty())
	_check("items loaded from data", ItemDefs.order().size() >= 6 and w.hud._slots.size() == ItemDefs.order().size())
	var empty := Inventory.new()
	_check("can't craft without materials", not Crafting.can_craft(_recipe("axe"), empty) and not Crafting.craft(_recipe("axe"), empty))
	_check("failed craft changes nothing", empty.all().is_empty())
	w.inventory.add("wood", 20)
	w.inventory.add("stone", 20)
	_check("second pickaxe is blocked (max 1)", not Crafting.can_craft(_recipe("pickaxe"), w.inventory) and Crafting.is_capped(_recipe("pickaxe"), w.inventory))
	var wood_before: int = w.inventory.count("wood")
	var stone_before: int = w.inventory.count("stone")
	_check("axe craft succeeds", Crafting.craft(_recipe("axe"), w.inventory))
	_check("axe consumed 3 wood + 3 stone and gave 1 axe", w.inventory.count("wood") == wood_before - 3 and w.inventory.count("stone") == stone_before - 3 and w.inventory.count("axe") == 1)
	var forest2 := _find(w, T.FOREST, [T.GRASS, T.FOREST_FLOOR])
	_face(w, forest2)
	var wood_pre: int = w.inventory.count("wood")
	w._gathering.interact()
	var gained: int = w.inventory.count("wood") - wood_pre
	_check("axe chops for 4-6 wood", gained >= 4 and gained <= 6)
	var extra := {"id": "test", "inputs": {"wood": 1}, "output": {"berries": 2}}
	var berries_pre: int = w.inventory.count("berries")
	_check("any recipe dictionary works (no code change needed)", Crafting.craft(extra, w.inventory) and w.inventory.count("berries") == berries_pre + 2)
	_check("craft menu closed at start", not w.craft_menu.is_open and not w.player.locked)
	w.craft_menu.set_open(true)
	_check("menu open locks the player", w.craft_menu.is_open and w.player.locked)
	w.craft_menu.set_open(false)
	_check("menu close unlocks the player", not w.player.locked)

	print("Campfire")
	var water := _find(w, T.WATER, [T.SAND])
	_face(w, water)
	_check("campfire recipe works", Crafting.craft(_recipe("campfire"), w.inventory) and w.inventory.count("campfire") == 1)
	w._actions.place()
	_check("can't place on water", w.get_tile(water[0]) == T.WATER and w.inventory.count("campfire") == 1)
	var spot := _find(w, T.GRASS, [T.GRASS])
	_face(w, spot)
	w._actions.place()
	_check("Q places the campfire", w.get_tile(spot[0]) == T.CAMPFIRE and w.inventory.count("campfire") == 0)
	_check("campfire blocks movement", not w.is_walkable(w.ground.map_to_local(spot[0])))
	_check("campfire has a sprite", w._chunks.objects.has(spot[0]))
	w._actions.place()
	_check("nothing to place with an empty inventory", w.get_tile(spot[0]) == T.CAMPFIRE)

	print("Day/night")
	var clock: DayNight = w.clock
	var flags := {"night": 0, "dawn": 0}
	clock.night_started.connect(func() -> void: flags["night"] += 1)
	clock.dawn_started.connect(func() -> void: flags["dawn"] += 1)
	clock.running = false  # the tests move the clock by hand
	clock.time = 0.5
	clock.advance(0.0)
	_check("noon is not night, full brightness", not clock.is_night() and clock.color.is_equal_approx(Color(1, 1, 1)))
	_check("clock text at noon", clock.clock_text() == "12:00")
	clock.time = DayNight.NIGHT_START - 0.001
	clock.advance(0.01 * DayNight.DAY_SECONDS)
	_check("night_started fires once", clock.is_night() and flags["night"] == 1)
	_check("night music at night", w.audio.current_track == "night")
	clock.time = 0.0
	clock.advance(0.0)
	_check("midnight is darker than noon", clock.color.v < 0.7)
	var day_before := clock.day
	clock.time = DayNight.NIGHT_END - 0.001
	clock.advance(0.01 * DayNight.DAY_SECONDS)
	_check("dawn_started fires and the day counter goes up", not clock.is_night() and flags["dawn"] == 1 and clock.day == day_before + 1)
	_check("day music after dawn", w.audio.current_track == "day")

	print("Enemies")
	var sp: EnemySpawner = w.spawner
	var far := _find_far(w, spot[0], 12.0)  # grass far away from the campfire: [cell, standing cell]
	_check("found a grass cell far from the campfire", far.size() == 2)
	_check("no spawn on water or outside the map", sp.spawn_at(water[0]) == null and sp.spawn_at(Vector2i(-5, -5)) == null)
	var enemy: Enemy = sp.spawn_at(far[0])
	_check("slime spawns on open ground", enemy != null and sp.count() == 1)
	_check("campfire makes a safe zone", w.in_safe_zone(w.ground.map_to_local(spot[1])) and not w.in_safe_zone(w.ground.map_to_local(far[0])))
	_check("slimes can't spawn inside a safe zone", sp.spawn_at(spot[1]) == null)
	w.stats.health = 100.0
	w.player.position = w.ground.map_to_local(spot[1])
	w._on_enemy_touched(10.0)
	_check("no damage inside the safe zone", w.stats.health == 100.0)
	w.player.position = w.ground.map_to_local(far[1])
	w._on_enemy_touched(10.0)
	_check("contact damage outside the safe zone", w.stats.health == 90.0)
	_check("slime dies on the third hit", _hits_to_kill(enemy) == 3)
	var e2: Enemy = sp.spawn_at(far[0])
	w.player.position = e2.position + Vector2(0, -8)
	w.player.facing = Vector2i(0, 1)
	_check("attack hits a slime in front", sp.attack(w.player.global_position, w.player.facing, 1) == 1 and e2.hp == 2)
	w.player.facing = Vector2i(0, -1)
	_check("attack misses behind the player", sp.attack(w.player.global_position, w.player.facing, 1) == 0)
	sp.despawn_all()
	_check("dawn despawns every slime", e2.is_dying())
	w.stats.health = 100.0

	print("Survival")
	var s: SurvivalStats = w.stats
	s.health = 100.0
	s.hunger = 100.0
	s.tick(10.0)
	_check("hunger drains", s.hunger < 100.0 and s.hunger > 90.0)
	s.hunger = 50.0
	s.health = 50.0
	s.tick(5.0)
	_check("no regen when hungry", s.health == 50.0)
	s.hunger = 90.0
	s.tick(5.0)
	_check("regen when well fed", s.health > 50.0)
	s.hunger = 50.0
	var berries: int = w.inventory.count("berries")
	w._actions.eat()
	_check("F eats a berry: hunger up, berry used", s.hunger > 50.0 and w.inventory.count("berries") == berries - 1)
	s.hunger = 100.0
	berries = w.inventory.count("berries")
	w._actions.eat()
	_check("not eating when full", w.inventory.count("berries") == berries)
	s.hunger = 0.0
	s.health = 10.0
	s.tick(1.0)
	_check("starving hurts", s.health < 10.0)

	print("HUD")
	s.health = 100.0
	s.hunger = 100.0
	s.changed.emit()
	_check("10 full hearts at full health", _count_tex(w.hud._hearts, w.hud._icon(Hud.ICON_HEART_FULL)) == 10)
	s.health = 55.0
	s.changed.emit()
	_check("55 hp = 5 full + 1 half heart", _count_tex(w.hud._hearts, w.hud._icon(Hud.ICON_HEART_FULL)) == 5 and _count_tex(w.hud._hearts, w.hud._icon(Hud.ICON_HEART_HALF)) == 1)

	print("Audio")
	var audio: GameAudio = w.audio
	_check("all sound effects load", GameAudio.SFX_NAMES.all(func(n: String) -> bool: return audio._sfx[n] != null))
	_check("both music tracks loop", GameAudio.TRACK_NAMES.all(func(n: String) -> bool: return audio._tracks[n].loop_mode == AudioStreamWAV.LOOP_FORWARD and audio._tracks[n].loop_end > 0))
	w.inventory.add("berries", 1)
	w.stats.hunger = 50.0
	w._actions.eat()
	_check("eating plays its sound", audio.last_sfx == "eat")
	w.stats.hunger = 100.0

	print("World depth")
	var tree := _find(w, T.FOREST, [T.GRASS, T.FOREST_FLOOR])
	_face(w, tree)
	w._gathering.interact()
	w._gathering.update_regrow(float(TileDefs.harvest(T.FOREST)["regrow_seconds"]) + 1.0)
	_check("tree does not regrow on top of the player", w.get_tile(tree[0]) == T.FOREST_FLOOR)
	w.player.position = w.ground.map_to_local(far[1])
	w._gathering.update_regrow(w._gathering.REGROW_RETRY_SECONDS + 1.0)
	_check("tree grows back once you leave", w.get_tile(tree[0]) == T.FOREST)
	var pine := _find(w, T.SNOW_FOREST, [T.SNOW])
	_face(w, pine)
	w._gathering.interact()
	_check("snow tree leaves walkable snow", w.get_tile(pine[0]) == T.SNOW and w.is_walkable(w.ground.map_to_local(pine[0])))
	var cacti := _find(w, T.CACTUS, [T.DESERT])
	_face(w, cacti)
	w._gathering.interact()
	_check("cactus leaves desert", w.get_tile(cacti[0]) == T.DESERT)
	var shore_spot := _find(w, T.WATER, [T.SAND])
	_face(w, shore_spot)
	w._gathering.interact()
	_check("no fishing without a rod", not w.fishing.active)
	w.inventory.add("wood", 4)
	_check("rod can be crafted", Crafting.craft(_recipe("rod"), w.inventory))
	w._gathering.interact()
	_check("casting starts", w.fishing.active)
	_check("a bobber shows while fishing", w.fishing._bobber.visible)
	w.fishing.catch_chance = 1.0
	var fish_before: int = w.inventory.count("fish")
	w.fishing.advance(10.0)
	_check("a catch gives a fish", w.inventory.count("fish") == fish_before + 1)
	_check("the bobber goes away afterwards", not w.fishing._bobber.visible)
	var rabbit: Animal = w.animals.spawn_at(far[0])
	_check("rabbit spawns on open ground", rabbit != null)
	var meat_before: int = w.inventory.count("meat")
	var origin: Vector2 = rabbit.position + Vector2(0, -8)
	w.animals.attack(origin, Vector2i(0, 1), 1)
	w.animals.attack(origin, Vector2i(0, 1), 1)
	_check("hunting a rabbit gives meat", w.inventory.count("meat") == meat_before + 1)

	print("Chunks")
	var chunks: ChunkRenderer = w._chunks
	w.player.position = w.ground.map_to_local(Vector2i(20, 20))
	w.refresh_view()
	var changed := Vector2i(150, 150)
	w.set_tile(changed, T.FOREST)
	_check("far cells are not drawn", not chunks.is_drawn(changed) and not chunks.objects.has(changed))
	w.player.position = w.ground.map_to_local(changed)
	w.refresh_view()
	_check("changes appear when the chunk loads", chunks.objects.has(changed))
	_check("old chunks are freed", not chunks.is_drawn(Vector2i(20, 20)) and w.ground.get_cell_source_id(Vector2i(20, 20)) == -1)
	_check("loaded chunks stay bounded", chunks.loaded_count() <= 35)
	_check("every tile in data matches the enum", T.keys().all(func(n: String) -> bool: return TileDefs.id_of(n) == T[n]))

	_check("harvest data names real tiles and items", T.values().all(func(id: int) -> bool:
		var rule := TileDefs.harvest(id)
		return rule.is_empty() or (TileDefs.id_of(rule["becomes"]) >= 0 and rule["drops"].all(func(d: Dictionary) -> bool: return ItemDefs.order().has(d["item"])))))

	print("Textures")
	_check("project version is 0.13.0", ProjectSettings.get_setting("application/config/version") == "0.13.0")
	var edge_at := Vector2i(150, 150)
	for x in range(-1, 2):
		for y in range(-1, 2):
			w.set_tile(edge_at + Vector2i(x, y), T.SAND)
	var grass_layer: TileMapLayer = chunks._terrain[4]
	_check("plain sand has only its own layer", grass_layer.get_cell_source_id(edge_at) == -1
		and chunks._terrain[0].get_cell_atlas_coords(edge_at).x >= 16)
	w.set_tile(edge_at + Vector2i(0, -1), T.GRASS)
	_check("grass rounds off into the sand", grass_layer.get_cell_atlas_coords(edge_at) == Vector2i(2, 4)
		and grass_layer.get_cell_atlas_coords(edge_at + Vector2i(1, 0)) == Vector2i(1, 4))
	w.set_tile(edge_at + Vector2i(0, -1), T.SAND)
	_check("transition goes when the neighbour changes", grass_layer.get_cell_source_id(edge_at) == -1)
	w.set_tile(edge_at, T.WATER)
	_check("a coast gets foam and a sand rim", w.shore.get_cell_source_id(edge_at) == 0 and chunks._terrain[0].get_cell_source_id(edge_at) == 0)
	w.set_tile(edge_at, T.SAND)

	print("Spacing")
	var roomy := WorldGenerator.generate(12345, 192, 192)
	var packed := WorldGenerator.generate(12345, 192, 192, 1)
	var trees := [T.FOREST, T.SNOW_FOREST]
	var solid := [T.FOREST, T.SNOW_FOREST, T.ROCK, T.CACTUS, T.BUSH]
	var crowded := 0
	for c: Vector2i in roomy:
		if solid.has(roomy[c]):
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
				if solid.has(roomy.get(c + d, T.WATER)):
					crowded += 1
	_check("no two objects touch", crowded == 0)
	var left := roomy.values().filter(func(t: int) -> bool: return trees.has(t)).size()
	var crowd_before := packed.values().filter(func(t: int) -> bool: return trees.has(t)).size()
	var stones := roomy.values().count(T.ROCK)
	print("  trees %d -> %d, rocks %d -> %d" % [crowd_before, left, packed.values().count(T.ROCK), stones])
	_check("still plenty of wood and stone", left > 100 and stones > 30)
	_check("old map rules are still available", packed.values().count(T.FOREST_FLOOR) == 0)
	w.set_tile(edge_at + Vector2i(0, 1), T.FOREST)
	chunks.fade_around(w.ground.map_to_local(edge_at))
	_check("tree in front of the player fades", chunks.objects[edge_at + Vector2i(0, 1)].modulate.a < 1.0)
	chunks.fade_around(w.ground.map_to_local(edge_at + Vector2i(0, -8)))
	_check("tree is solid again after leaving", chunks.objects[edge_at + Vector2i(0, 1)].modulate.a == 1.0)

	var fire_at: Vector2 = w.ground.map_to_local(edge_at)
	chunks.fade_around(w.ground.map_to_local(edge_at + Vector2i(0, -8)), [fire_at] as Array[Vector2])
	_check("tree hiding a campfire or creature fades", chunks.objects[edge_at + Vector2i(0, 1)].modulate.a < 1.0)

	print("Animation and atmosphere")
	var frames: SpriteFrames = w.player._sprite.sprite_frames
	_check("player has idle, walk and swing animations", ["down", "up", "side"].all(func(d: String) -> bool:
		return frames.get_frame_count("walk_" + d) == 6 and frames.has_animation("idle_" + d) and frames.get_frame_count("swing_" + d) == 2))
	w.player.play_swing()
	_check("chopping swings the arm", str(w.player._sprite.animation).begins_with("swing_"))
	var strip := func(path: String) -> int: return (load(path) as Texture2D).get_width()
	_check("sheets are wide enough for every frame", strip.call(Player.SHEET_PATH) >= (Player.STRIKE_COLUMN + 1) * 16
		and strip.call(Enemy.SHEET_PATH) >= (Enemy.HOP_FRAMES.max() + 1) * 16
		and strip.call(Animal.SHEET_PATH) >= (Animal.HOP_FRAMES.max() + 1) * 16)
	var air: AmbientParticles = w.get_children().filter(func(n: Node) -> bool: return n is AmbientParticles)[0]
	var before_air: Dictionary = w._grid.duplicate()  # put back, so the save test stays small
	for case in [["snow", T.SNOW], ["desert", T.DESERT], ["forest", T.FOREST]]:
		for x in range(-AmbientParticles.SAMPLE_REACH.x, AmbientParticles.SAMPLE_REACH.x + 1):
			for y in range(-AmbientParticles.SAMPLE_REACH.y, AmbientParticles.SAMPLE_REACH.y + 1):
				w.set_tile(edge_at + Vector2i(x, y) * AmbientParticles.SAMPLE_STEP, case[1])
		_check("%s is noticed for particles" % case[0], air.shares(edge_at)[case[0]] == 1.0)
	for cell: Vector2i in before_air:
		if w.get_tile(cell) != int(before_air[cell]):
			w.set_tile(cell, int(before_air[cell]))
	_check("campfire glow is stronger at night", CampfireLights.darkness(DayNight.DAY_COLOR) == 0.0 and CampfireLights.darkness(DayNight.NIGHT_COLOR) > 0.95)

	print("Biomes and scenery (M12)")
	var kinds := {}
	for site: Dictionary in w.landmarks.sites:
		kinds[site["type"]] = true
	_check("ruins, wrecks, caves and chests are placed", kinds.has_all(["ruin", "wreck", "cave", "chest"]))
	var chest: Dictionary = w.landmarks.sites.filter(func(x: Dictionary) -> bool: return x["type"] == "chest")[0]
	var at: Vector2i = chest["cell"]
	_check("a chest blocks movement", not w.is_walkable(w.ground.map_to_local(at)))
	_check("every chest can show through trees", w.landmarks.chest_points().size() == w.landmarks.sites.filter(func(x: Dictionary) -> bool: return x["type"] == "chest").size())
	w.stats.health = 100.0
	var held: Dictionary = w.inventory.all()
	_check("opening a chest gives loot", w.landmarks.interact(at) and w.inventory.all() != held)
	held = w.inventory.all()
	w.landmarks.interact(at)
	_check("a chest opens only once", w.inventory.all() == held)
	var thorns := _find(w, T.BRAMBLE, [T.FOREST_FLOOR, T.GRASS, T.FOREST])
	_check("forest has brambles", not thorns.is_empty())
	w.player.position = w.ground.map_to_local(thorns[0])
	w.hazards.advance(0.1)
	_check("thorns slow you, with a moment to step off", w.player.speed_scale < 1.0 and w.stats.health == 100.0)
	w.hazards.advance(0.5)
	_check("then they hurt", w.stats.health < 100.0)
	w.player.position = w.ground.map_to_local(far[1])
	w.hazards.advance(0.1)
	_check("normal speed off the hazard", w.player.speed_scale == 1.0)
	for tile in [T.THIN_ICE, T.QUICKSAND, T.BOG, T.VENT, T.URCHIN, T.PALM, T.SWAMP_TREE, T.HERB, T.MUSHROOM, T.ORE, T.PEAK]:
		_check("generated tile type %d exists" % tile, w._base.values().has(tile))
	w.stats.health = 40.0
	w.inventory.add("herb", 3)
	_check("salve can be crafted", Crafting.craft(_recipe("salve"), w.inventory))
	w._actions.heal()
	_check("H uses the salve", w.stats.health == 75.0 and w.inventory.count("salve") == 0)
	w.inventory.add("ore", 8)
	w.inventory.add("wood", 6)
	_check("iron tools can be crafted", Crafting.craft(_recipe("iron_axe"), w.inventory) and Crafting.craft(_recipe("iron_pickaxe"), w.inventory)
		and ItemDefs.tool_bonus("chop", w.inventory) == 4 and ItemDefs.tool_bonus("mine", w.inventory) == 3)
	var wolf: Animal = w.animals.spawn_at(far[0], "wolf")
	var hides: int = w.inventory.count("hide")
	for i in 3:
		wolf.hurt(1)
	_check("a wolf drops two hides", w.inventory.count("hide") == hides + 2)
	for kind in ["boar", "scorpion", "snake", "goat", "crab"]:
		_check("%s spawns" % kind, w.animals.spawn_at(far[0], kind) != null)
	w.minimap.update()
	_check("the map is revealed around the player", w.minimap.is_explored(w.world_to_cell(w.player.position)))
	_check("far places stay hidden", not w.minimap.is_explored(Vector2i(0, 0)))
	var state = root.get_node("GameState")
	_check("save for M12", w._saver.save())
	var stored: Dictionary = SaveSystem.read()["data"]
	_check("explored map is saved", Marshalls.base64_to_raw(stored["explored"]).decompress(192 * 192) == state.explored)
	_check("opened chest is saved", stored["chests"].size() == 1 and int(stored["chests"][0][0]) == at.x and int(stored["chests"][0][1]) == at.y)
	DirAccess.remove_absolute(SaveSystem.path)
	w.stats.health = 100.0
	for creature in w.animals.animals():
		creature.queue_free()
	await process_frame

	await _test_survival(w, far, spot)

	print("Pause")
	w.pause_menu.set_open(true)
	_check("pause menu freezes the game", paused and w.pause_menu.is_open)
	w.pause_menu.set_open(false)
	_check("resume unfreezes it", not paused)

	print("Save/load")
	# looked up by path: a -s script can't rely on autoload names when it is compiled
	var gs = root.get_node("GameState")
	_check("no save yet is reported, not a crash", gs.load_game() != "" and not gs.pending_load)
	w.player.position = w.ground.map_to_local(far[1])
	w.player.facing = Vector2i(-1, 0)
	clock.day = 3
	clock.time = 0.9
	s.health = 77.5
	s.hunger = 42.25
	s.thirst = 33.0
	s.stamina = 21.0
	s.warmth = 30.0
	s.poison = 4.0
	s.well_fed = 9.0
	root.get_node("GameState").worn = "coat"
	w.inventory.add("coat", 1)
	w.regrow_timers[bush[0]] = 12.5
	var slime: Enemy = sp.spawn_at(far[0])
	slime.hp = 2
	var saved_grid: Dictionary = w._grid.duplicate()
	var saved_items: Dictionary = w.inventory.all()
	_check("save writes a file", w._saver.save() and SaveSystem.has_save())
	var data: Dictionary = SaveSystem.read()["data"]
	_check("save has a version", int(data.get("version", 0)) == SaveSystem.VERSION)
	_check("only changed tiles are stored", data["tiles"].size() > 0 and data["tiles"].size() < 20)
	_check("load succeeds", gs.load_game() == "" and gs.pending_load)
	var w2 = load("res://main.tscn").instantiate()
	root.add_child(w2)
	_check("same seed", w2.world_seed == w.world_seed)
	_check("same map, including changes", w2._grid == saved_grid)
	_check("same inventory", w2.inventory.all() == saved_items)
	_check("same stats", is_equal_approx(w2.stats.health, 77.5) and is_equal_approx(w2.stats.hunger, 42.25))
	_check("same thirst, stamina and warmth", is_equal_approx(w2.stats.thirst, 33.0) and is_equal_approx(w2.stats.stamina, 21.0) and is_equal_approx(w2.stats.warmth, 30.0))
	_check("same effects, clothes and totals", is_equal_approx(w2.stats.poison, 4.0) and is_equal_approx(w2.stats.well_fed, 9.0)
		and gs.worn == "coat" and gs.totals.get("trees", 0.0) > 0.0)
	_check("same position and facing", w2.player.position.is_equal_approx(w.player.position) and w2.player.facing == Vector2i(-1, 0))
	_check("same day and time", w2.clock.day == 3 and is_equal_approx(w2.clock.time, 0.9))
	_check("same explored map and chests", gs.explored.size() == 192 * 192 and gs.opened_chests.size() == 1)
	_check("same bush timer", is_equal_approx(float(w2.regrow_timers.get(bush[0], 0.0)), 12.5))
	_check("campfire light and safe zone are back", w2.lights.cells.has(spot[0]) and w2.in_safe_zone(w2.ground.map_to_local(spot[1])))
	_check("slime is back with its hp", w2.spawner.count() == 1 and w2.spawner.enemies()[0].hp == 2)
	w2.queue_free()
	await process_frame
	_write_test_save("{ this is not json")
	_check("damaged save is reported", gs.load_game() != "" and not gs.pending_load)
	var title = load("res://title.tscn").instantiate()
	root.add_child(title)
	_check("title screen disables Continue for a damaged save", title._continue.disabled)
	title.queue_free()
	_write_test_save("{\"version\": %d}" % SaveSystem.VERSION)
	_check("incomplete save is reported", gs.load_game() != "")
	_write_test_save("{\"version\": 99}")
	_check("other version is reported", gs.load_game() != "")
	gs.new_run()
	gs.world_seed = 12345
	gs.inventory.add("wood", 7)
	gs.save_game()
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.path))
	old["version"] = 2
	old.erase("world_gen")
	_write_test_save(JSON.stringify(old))
	_check("version 2 save is upgraded and loads", gs.load_game() == "" and gs.inventory.count("wood") == 7)
	_check("an old save keeps its old map", gs.world_gen == 1)
	gs.save_game()
	var v3: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.path))
	for key in ["thirst", "stamina", "warmth", "poison", "well_fed", "worn", "totals"]:
		v3.erase(key)
	v3["version"] = 3
	_write_test_save(JSON.stringify(v3))
	_check("version 3 save gets full thirst and stamina", gs.load_game() == "" and gs.stats.thirst == 100.0
		and gs.stats.stamina == 100.0 and gs.stats.warmth == 50.0 and gs.worn == "")
	gs.pending_load = false
	_delete_test_save()
	s.health = 100.0

	print("Settings")
	GameSettings.music = 5
	GameSettings.effects = 0
	GameSettings.apply_audio()
	GameSettings.save()
	GameSettings.music = 10
	GameSettings.effects = 10
	GameSettings._loaded = false
	GameSettings.load_once()
	_check("volume is remembered", GameSettings.music == 5 and GameSettings.effects == 0)
	_check("zero volume mutes effects", AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")))
	DirAccess.remove_absolute(GameSettings.path)

	print("Death")
	s.damage(1000.0)
	await process_frame
	_check("dies at 0 health", s.is_dead and w._dead and w.player.dead)
	_check("death screen shown", w.hud._death.visible)
	var wood_now: int = w.inventory.count("wood")
	_face(w, forest)
	w._gathering.interact()
	_check("no gathering while dead", w.inventory.count("wood") == wood_now)

	print("Winning")
	w.queue_free()
	await process_frame
	var w3 = load("res://main.tscn").instantiate()
	w3.world_seed = 12345
	root.add_child(w3)
	var sea: Array = []
	for c in w3._grid.keys():
		if w3._grid[c] != T.WATER or not w3._actions.reaches_open_sea(c):
			continue
		for d in w3.DIRS4:
			if w3.get_tile(c + d) == T.SAND:
				sea = [c, c + d]
		if sea.size() == 2:
			break
	_check("found a beach", sea.size() == 2)
	var pond := _find(w3, T.GRASS, [T.GRASS])
	for d in w3.DIRS4:
		w3.set_tile(pond[0] + d, T.GRASS)
	w3.set_tile(pond[0], T.WATER)
	_check("an inland pond is not the sea", not w3._actions.reaches_open_sea(pond[0]))
	for part in [["wood", 40], ["rope", 5], ["resin", 6], ["hide", 4]]:
		w3.inventory.add(part[0], part[1])
	_check("raft can be crafted", Crafting.craft(_recipe("raft"), w3.inventory))
	_face(w3, sea)
	w3._actions.place()
	_check("launching the raft wins", w3.won and w3.inventory.count("raft") == 0)
	_check("win screen shows the days", w3.hud._death.visible and w3.hud._end_text.text.contains("Days survived: 1"))
	_check("can't save after winning", not w3._saver.save())

	DirAccess.remove_absolute(Totals.path)
	print("RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(1 if _failures > 0 else 0)


## M13: stamina, thirst, temperature, effects, cooking and the stats screen.
func _test_survival(w, far: Array, spot: Array) -> void:
	print("Survival stats (M13)")
	var T = w.T
	var gs = root.get_node("GameState")
	var s: SurvivalStats = w.stats
	var inv: Inventory = w.inventory
	var reset := func() -> void:
		s.health = 100.0
		s.hunger = 100.0
		s.thirst = 100.0
		s.stamina = 100.0
		s.warmth = 50.0
		s.poison = 0.0
		s.well_fed = 0.0
		s.exhausted = false
		gs.worn = ""
	reset.call()
	s.tick(10.0)
	_check("thirst drains", s.thirst < 100.0)
	var mild := 100.0 - s.thirst
	reset.call()
	s.warmth = 85.0
	s.tick(10.0, 85.0)
	_check("heat makes you thirstier", 100.0 - s.thirst > mild * 1.5)
	reset.call()
	s.thirst = 0.0
	s.tick(2.0)
	_check("no water hurts", s.health < 100.0 and s.last_cause == "thirst")
	reset.call()
	for i in 90:
		s.tick(1.0, 0.0)
	_check("a bitter night freezes you", s.warmth < 10.0 and s.health < 100.0)
	reset.call()
	s.stamina = 100.0
	for i in 60:
		s.tick(0.1, 50.0, true)
	_check("sprinting runs you out of breath", s.stamina == 0.0 and s.exhausted and not s.can_sprint())
	s.tick(0.5)
	s.tick(2.5)
	_check("and you recover after a rest", s.stamina >= 25.0 and s.can_sprint())
	_check("too tired to pay", not s.spend_stamina(500.0))

	reset.call()
	inv.add("axe", 1)
	var forest := _find(w, T.FOREST, [T.GRASS, T.FOREST_FLOOR])
	_face(w, forest)
	s.stamina = 1.0
	w._gathering.interact()
	_check("too tired to chop", w.get_tile(forest[0]) == T.FOREST)
	s.stamina = 100.0
	w._gathering.interact()
	_check("chopping costs stamina, less with an axe", is_equal_approx(s.stamina, 100.0 - 9.0 * 0.6))

	# temperature around the player
	var clock: DayNight = w.clock
	clock.set_clock(1, 0.5)
	var surv = w.survival
	w.player.position = w.ground.map_to_local(far[1])
	var day_air: float = surv.ambient()
	clock.set_clock(1, 0.0)
	var night_air: float = surv.ambient()
	_check("nights are colder than days", night_air < day_air - 8.0)
	w.player.position = w.ground.map_to_local(spot[1])
	_check("a campfire warms you", surv.near_fire() and surv.ambient() > night_air + 10.0)
	w.player.position = w.ground.map_to_local(far[1])
	inv.add("coat", 1)
	inv.add("sun_wrap", 1)
	surv.change_clothes()
	_check("G puts on the coat, and it warms", gs.worn == "coat" and surv.ambient() > night_air + 10.0)
	surv.change_clothes()
	_check("then the sun wrap, and it cools", gs.worn == "sun_wrap" and surv.ambient() < night_air)
	surv.change_clothes()
	_check("then nothing", gs.worn == "")
	var tent: Vector2i = far[1] + Vector2i(1, 0)
	var was: int = w.get_tile(tent)
	_check("not sheltered in the open", not surv.is_sheltered())
	w.set_tile(tent, T.LEANTO)
	_check("a lean-to gives shelter and blocks", surv.is_sheltered() and not w.is_walkable(w.ground.map_to_local(tent))
		and surv.ambient() > night_air)
	w.set_tile(tent, was)
	var ruin: Dictionary = w.landmarks.sites.filter(func(x: Dictionary) -> bool: return x["type"] == "ruin")[0]
	w.player.position = w.ground.map_to_local(ruin["cell"] + Vector2i(0, 1))
	_check("so does a ruin", surv.is_sheltered())
	clock.set_clock(1, 0.5)
	clock.color = DayNight.DAY_COLOR

	# water
	var pond := Vector2i(-1, -1)
	var sea := Vector2i(-1, -1)
	for c: Vector2i in w._grid:
		if w._grid[c] != T.WATER:
			continue
		var open: bool = w._actions.reaches_open_sea(c)
		if open and sea.x < 0 and w.get_tile(c + Vector2i.DOWN) != T.WATER:
			sea = c
		elif not open and pond.x < 0:
			pond = c
		if pond.x >= 0 and sea.x >= 0:
			break
	_check("the island has fresh ponds", pond.x >= 0)
	reset.call()
	s.thirst = 30.0
	inv.remove("water", inv.count("water"))
	inv.remove("waterskin", inv.count("waterskin"))
	inv.remove("rod", inv.count("rod"))
	_check("sea water can't be drunk", surv.use_water(sea) and s.thirst == 30.0)
	_check("drinking at a pond", surv.use_water(pond) and s.thirst == 70.0)
	inv.add("waterskin", 1)
	surv.use_water(pond)
	_check("the waterskin fills", inv.count("water") == 3)
	s.thirst = 20.0
	surv.drink()
	_check("T drinks from the waterskin", s.thirst == 60.0 and inv.count("water") == 2)
	s.thirst = 100.0
	_check("nothing to do at a pond when full", inv.count("water") < 3 and surv.use_water(pond) and inv.count("water") == 3
		and not surv.use_water(pond))

	# food, cooking and effects
	for id in ["berries", "meat", "fish", "mushroom", "coconut", "cooked_meat", "cooked_fish", "stew", "herb"]:
		inv.remove(id, inv.count(id))
	inv.add("meat", 2)
	inv.add("mushroom", 2)
	w.player.position = w.ground.map_to_local(far[1])
	w._actions.craft(_recipe("cooked_meat"))
	_check("no cooking without a fire", inv.count("cooked_meat") == 0 and inv.count("meat") == 2)
	w.player.position = w.ground.map_to_local(spot[1])
	w._actions.craft(_recipe("cooked_meat"))
	_check("cooking by the fire", inv.count("cooked_meat") == 1 and inv.count("meat") == 1)
	w._actions.craft(_recipe("stew"))
	_check("stew takes meat and mushrooms", inv.count("stew") == 1)
	inv.add("berries", 1)
	s.hunger = 90.0
	_check("F picks the small meal when a little hungry", w._actions.best_food() == "berries")
	s.hunger = 20.0
	_check("and the big one when starving", w._actions.best_food() == "stew")
	w._actions.consume("stew")
	_check("stew makes you well fed", s.well_fed > 0.0 and s.hunger == 75.0)
	inv.add("meat", 1)
	_check("cooked food goes before raw", w._actions.best_food() != "meat")
	s.add_poison(5.0)
	var hp := s.health
	s.tick(10.0)
	_check("poison hurts, then wears off", is_equal_approx(s.health, hp - 5.0) and s.poison == 0.0)
	s.add_poison(30.0)
	s.health = 100.0
	inv.add("salve", 1)
	w._actions.heal()
	_check("salve cures poison", s.poison == 0.0 and inv.count("salve") == 0)
	s.add_poison(30.0)
	inv.add("herb", 2)
	w._actions.craft(_recipe("tea"))
	w._actions.consume("tea")
	_check("herb tea cures poison too", s.poison == 0.0)
	reset.call()
	seed(1)
	var sick := 0
	for i in 40:
		s.poison = 0.0
		s.hunger = 0.0
		inv.add("meat", 1)
		w._actions.consume("meat")
		if s.poison > 0.0:
			sick += 1
	_check("raw meat sometimes poisons you (%d of 40)" % sick, sick > 2 and sick < 25)
	inv.add("hide", 5)
	inv.add("fiber", 4)
	inv.add("wood", 12)
	inv.remove("waterskin", 1)
	inv.remove("coat", 1)
	inv.remove("sun_wrap", 1)
	w._actions.craft(_recipe("coat"))
	_check("a crafted coat is put on", gs.worn == "coat")
	w._actions.craft(_recipe("waterskin"))
	w._actions.craft(_recipe("leanto"))
	_check("waterskin and lean-to craft", inv.count("waterskin") == 1 and inv.count("leanto") == 1)
	_check("craft menu has tabs that fit the screen", Crafting.tabs().size() == 3 and Crafting.tabs().all(func(t: String) -> bool:
		return Crafting.recipes().filter(func(r: Dictionary) -> bool: return r["tab"] == t).size() <= 7))
	_check("every recipe names real items", Crafting.recipes().all(func(r: Dictionary) -> bool:
		return (r["inputs"].keys() + r["output"].keys()).all(func(i: String) -> bool: return ItemDefs.has_item(i))))
	_check("scorpions and snakes are venomous", w.animals._defs["snake"].has("poison") and w.animals._defs["scorpion"].has("poison"))

	# totals and the stats screen
	_check("totals are counted", gs.totals.get("cooked", 0.0) >= 3.0 and gs.totals.get("trees", 0.0) >= 1.0)
	Totals.save()
	Totals._loaded_from = ""
	_check("all-time totals survive a restart", Totals.all().get("cooked", 0.0) >= 3.0)
	w.stats_screen.set_open(true)
	_check("stats screen pauses and shows values", paused and w.stats_screen._now.text.contains("Stamina")
		and w.stats_screen._names.text.contains("Deaths"))
	w.stats_screen.set_open(false)
	_check("closing it resumes", not paused)
	# the real keys
	reset.call()
	_key(KEY_SHIFT, true)
	_key(KEY_D, true)
	for i in 8:
		await process_frame
	surv.advance(0.5)
	_check("Shift + move sprints and uses stamina", w.player.sprint_scale > 1.0 and s.stamina < 100.0)
	_key(KEY_D, false)
	_key(KEY_SHIFT, false)
	await process_frame
	surv.advance(0.1)
	_check("letting go stops sprinting", w.player.sprint_scale == 1.0)
	_key(KEY_TAB, true)
	await process_frame
	_key(KEY_TAB, false)
	_check("Tab opens the stats screen", w.stats_screen.is_open)
	_key(KEY_ESCAPE, true)
	await process_frame
	_key(KEY_ESCAPE, false)
	await process_frame
	_check("Esc closes it without opening the pause menu", not w.stats_screen.is_open and not w.pause_menu.is_open and not paused)
	inv.remove("leanto", 1)
	for id in ["coat", "meat", "salve"]:
		inv.remove(id, inv.count(id))
	reset.call()
	await process_frame


func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _write_test_save(text: String) -> void:
	var file := FileAccess.open(SaveSystem.path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _delete_test_save() -> void:
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(SaveSystem.path + suffix):
			DirAccess.remove_absolute(SaveSystem.path + suffix)


## Finds a cell of `type` that has a neighbour from `stand_on`. Returns [cell, standing_cell] or [].
func _find(w, type: int, stand_on: Array) -> Array:
	for c in w._grid.keys():
		if w._grid[c] != type:
			continue
		for d in w.DIRS4:
			if w.get_tile(c + d) in stand_on:
				return [c, c + d]
	return []


## Hits a slime until it dies; returns how many hits that took (max 10).
func _hits_to_kill(e: Enemy) -> int:
	var n := 0
	while not e.is_dying() and n < 10:
		e.hurt(1, Vector2.UP)
		n += 1
	return n


## A grass cell (with a grass neighbour) at least `min_dist` cells from `avoid`. Returns [cell, standing_cell] or [].
func _find_far(w, avoid: Vector2i, min_dist: float) -> Array:
	for c in w._grid.keys():
		if w._grid[c] != w.T.GRASS or Vector2(c - avoid).length() < min_dist:
			continue
		for d in w.DIRS4:
			if w.get_tile(c + d) == w.T.GRASS:
				return [c, c + d]
	return []


func _recipe(id: String) -> Dictionary:
	for r in Crafting.recipes():
		if r["id"] == id:
			return r
	return {}


func _face(w, pair: Array) -> void:
	w.player.position = w.ground.map_to_local(pair[1])
	w.player.facing = pair[0] - pair[1]
	w.refresh_view()


func _count_tex(rects: Array, tex: Texture2D) -> int:
	var n := 0
	for r in rects:
		if r.texture == tex:
			n += 1
	return n
