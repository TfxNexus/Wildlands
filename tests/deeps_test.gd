extends SceneTree
## The Deeps, level -2: shafts, halls, the mine shaft you build, map and saves (2.7, D-116).
##   godot --headless --path . -s tests/deeps_test.gd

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
	SaveSystem.base = "user://test_deeps_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_deeps.cfg"
	Totals.path = "user://test_deeps_totals.json"
	Drops.instant = true
	_levels()
	_land()
	await _start()
	await _shaft()
	_look()
	await _regions()
	await _plants()
	_ground_rules()
	await _own_shaft()
	_map()
	await _saved()
	_older_world()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	quit(mini(failed, 1))


func _levels() -> void:
	print("Levels")
	for cell: Vector2i in [Vector2i(3, -4000), Vector2i(-9000, 5000), Vector2i.ZERO]:
		var deep := Levels.on(cell, -2)
		_check(Levels.of(deep) == -2 and Levels.is_deep(deep) and Levels.is_cave(deep) and Levels.flat(deep) == cell
			and Levels.from_row(Levels.to_row(deep)) == deep and not Levels.is_deep(Levels.on(cell, -1)), "%s in the Deeps" % cell)


func _land() -> void:
	print("Halls and shafts")
	CaveGenerator.rules = SaveSystem.WORLD_GEN
	for number in SEEDS:
		var map := EndlessGenerator.new(number, SaveSystem.WORLD_GEN)
		var corner := Levels.on(Vector2i(-60, -60), -2)
		var open := {}
		var glow := 0
		var ore := 0
		var above := 0
		for x in 120:
			for y in 120:
				var cell := corner + Vector2i(x, y)
				var def := TileDefs.get_def(map.tile_at(cell))
				if def["walkable"]:
					open[cell] = true
				glow += int(def.has("glow"))
				ore += int(def.has("vein"))
				above += int(TileDefs.is_walkable(map.tile_at(Levels.on(cell, -1))))
		var share := open.size() / 14400.0
		_check(share > 0.4 and share < 0.75 and open.size() > above * 1.2, "seed %d: %d%% open, the caves %d%%" % [number, share * 100, above / 144.0])
		_check(glow > 60 and glow < 250 and ore > 250, "%d groups of glowcaps, %d ore" % [glow, ore])
		_check(_largest(open) > open.size() * 0.75, "you can walk through most of it (%d of %d)" % [_largest(open), open.size()])
		var shafts := 0
		var good := true
		for x in range(-3, 3):
			for y in range(-3, 3):
				var region := DeepGenerator.region_of(Levels.on(Vector2i.ZERO, -1)) + Vector2i(x, y)
				var shaft: Variant = map.shaft_in(region)
				if shaft == null:
					continue
				shafts += 1
				var ladder := Levels.on(shaft, -2)
				good = good and TileDefs.get_def(map.tile_at(shaft))["name"] == "DEEP_SHAFT" and TileDefs.get_def(map.tile_at(ladder))["name"] == "CAVE_EXIT"
				for step: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
					good = good and TileDefs.is_walkable(map.tile_at(shaft + step)) and TileDefs.is_walkable(map.tile_at(ladder + step))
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
	_check(w.creative.find_site("deep shaft") and w.level == -1, "creative mode finds one")
	var shaft: Vector2i = _here() + Vector2i.UP
	_check(w.get_tile(shaft) == TileDefs.id_of("DEEP_SHAFT") and w.controls.aim.is_usable(shaft), "it is right behind you")
	_check(not w.can_move_to(w.cell_to_world(shaft)), "you can't walk over it")
	var before: int = w.difficulty_level()
	_check(w.caves.interact(shaft) and w.level == -2, "right click takes you down")
	await process_frame
	_check(_here() == Levels.on(shaft, -2) + Vector2i.DOWN, "you stand by the ladder")
	_check(w.difficulty_level() == before + 3, "more dangerous down here")
	_check(w.clock.underground and w.clock.color == w.deep_regions.light(w.world_to_cell(w.player.position)) and w.clock.color.get_luminance() < DayNight.CAVE_COLOR.get_luminance(), "darker than the caves")
	_check(w.spawner.underground and w.caves._shafts.is_empty(), "creatures at any hour, no daylight")
	var made: Node2D = w.spawner.spawn_at(_here() + Vector2i(0, 1))
	_check(made != null and made.level == -2, "a slime down here is on your level")
	if made != null:
		made.queue_free()


func _look() -> void:
	print("Look")
	var rock: Texture2D = TileArt.object_sheet("deep_rock")["texture"]
	var walls: Array = w._chunks.objects.keys().filter(func(c: Vector2i) -> bool: return TileDefs.get_def(w.get_tile(c)).get("rock", false))
	_check(walls.size() > 20 and walls.all(func(c: Vector2i) -> bool: return w._chunks.objects[c].texture == rock), "%d walls in the rock of the Deeps" % walls.size())
	_check(w._chunks._terrain(_here()) == TileArt.DEEP, "and its own floor")
	var stones := {}
	for x in 60:
		stones[Materials.stone_at(w, _here() + Vector2i(x * 7, 0))] = true
	_check(stones.has("basalt_chunk") and not stones.has("stone"), "stone: %s" % [stones.keys()])


func _regions() -> void:
	print("Regions")
	var map := EndlessGenerator.new(12345, SaveSystem.WORLD_GEN)
	var shares := [0, 0, 0, 0]
	var found := [{}, {}, {}, {}]
	for x in 180:
		for y in 180:
			var cell := Levels.on(Vector2i(x * 4 - 360, y * 4 - 360), -2)
			shares[map.deep_region(cell)] += 1
	for x in 200:
		for y in 200:
			var cell := Levels.on(Vector2i(x - 100, y - 100), -2)
			var place := CaveGenerator.place_at(12345, cell)
			if place.is_empty():
				var name: String = TileDefs.get_def(map.tile_at(cell))["name"]
				var kinds: Dictionary = found[map.deep_region(cell)]
				kinds[name] = int(kinds.get(name, 0)) + 1
	_check(shares.min() > 32400 * 0.08, "all four take their share: %s" % [shares])
	_check(found[0].has("GREAT_GLOWCAP") and found[0].has("GLOWCAP") and not found[0].has("CRYSTAL"), "glowcap forest")
	_check(found[1].has("CRYSTAL_SPIRE") and found[1].has("CRYSTAL") and not found[1].has("GLOWCAP"), "crystal fields")
	_check(found[2].get("WATER", 0) > found[2].get("CAVE_FLOOR", 0) * 0.4, "sunless sea")
	_check(found[3].has("CITY_LAMP") and found[3].has("OLD_PILLAR") and not found[3].has("WATER"), "buried city")
	for name: String in CaveRegions.DEEP_NAMES:
		_check(w.creative.find_site(name.to_lower()) and w.level == -2 and w.deep_regions.names()[w.deep_regions.at(_here())] == name, "creative goes to the " + name.to_lower())
	for i in 40:
		await process_frame
	var wall := _here() + Vector2i.RIGHT
	w.set_tile(wall, w.T.CAVE_WALL)
	_check(w._chunks.objects[wall].material == w.deep_regions.rock_paint and w.deep_regions.rock_paint != w.regions.rock_paint, "the rock is painted by region")
	w.set_tile(wall, w.T.CAVE_FLOOR)
	for tool in ["steel_axe", "steel_pickaxe"]:
		w.inventory.add(tool, 1)
	for thing: String in ["GREAT_GLOWCAP", "CRYSTAL_SPIRE", "CRYSTAL", "OLD_PILLAR", "CITY_LAMP"]:
		var id := TileDefs.id_of(thing)
		var item: String = TileDefs.get_def(id)["harvest"]["drops"][0]["item"]
		if item == "stone":   # the kind that is found here
			item = Materials.stone_at(w, wall)
		w.set_tile(wall, id)
		var shines: bool = w._chunks.objects[wall].get_children().any(func(n: Node) -> bool: return n is PointLight2D)
		_check(shines == TileDefs.get_def(id).has("glow") and not w.is_open(wall), "%s stands there%s" % [thing, ", lit" if shines else ""])
		for slot in 9:
			if w.inventory.held() != ("steel_axe" if thing == "GREAT_GLOWCAP" else "steel_pickaxe"):
				w.inventory.select(slot)
		var had: int = w.inventory.count(item)
		for i in 40:
			if w.get_tile(wall) == id:
				_hit(wall)
		_check(w.get_tile(wall) == w.T.CAVE_FLOOR and w.inventory.count(item) > had, "and gives %s" % item)


func _plants() -> void:
	print("Glowcaps")
	_check(w.creative.find_site("glowcap forest"), "a forest of them")
	for i in 40:
		await process_frame
	var at := Levels.on(Vector2i(1 << 20, 0), 0)
	for cell: Vector2i in w._chunks.objects:
		if w.get_tile(cell) == TileDefs.id_of("GLOWCAP") and (at.x == 1 << 20 or (cell - _here()).length() < (at - _here()).length()):
			at = cell
	_check(at.x != 1 << 20, "there is one in view")
	if at.x == 1 << 20:
		return
	var picture: Sprite2D = w._chunks.objects[at]
	_check(picture.get_children().any(func(n: Node) -> bool: return n is PointLight2D), "it shines")
	w.player.position = w.cell_to_world(at + Vector2i.DOWN)
	var had: int = w.inventory.count("glowcap")
	_hit(at)
	for i in 8:
		if w.get_tile(at) == TileDefs.id_of("GLOWCAP"):
			_hit(at)
	_check(w.get_tile(at) == w.T.CAVE_FLOOR and w.inventory.count("glowcap") > had, "you can pick it by hand")


func _hit(cell: Vector2i) -> void:
	w.player.facing = cell - _here()
	w.controls.mouse_aim = false
	w.stats.stamina = 100.0
	w._gathering.interact()


func _ground_rules() -> void:
	print("What goes down here")
	var free := _here() + Vector2i.RIGHT
	w.set_tile(free, w.T.CAVE_FLOOR)
	_check(w.building.why_not("mine_shaft", free) == "", "a shaft can go on to the Core")
	_check("mine shaft" in w.storeys.stairs_problem(free, "staircase").to_lower(), "no house stairs either")
	_check(w.building.can_place("campfire", free) and w.building.can_place("wall", free), "a camp and walls are fine")
	w.inventory.add("campfire", 1)
	w.building.put("campfire", free)
	_check(w.get_tile(free) == w.T.CAMPFIRE and w.lights.cells.has(free) and w.lights.cells[free].visible, "a campfire burns")
	_check(w.get_tile(Levels.on(free, -1)) != w.T.CAMPFIRE and w.get_tile(Levels.flat(free)) != w.T.CAMPFIRE, "only on this level")


func _own_shaft() -> void:
	print("Your own shaft")
	var deep := _here()
	w.creative.change_level(true)
	_check(w.level == -3, "the Core is below")
	w.creative.change_level(false)
	_check(w.level == -2, "one level up")
	deep = _here()
	w.creative.change_level(false)
	_check(w.level == -1, "one level up")
	var here := _here()
	_check(w.building.why_not("mine_shaft", Levels.flat(here) + Vector2i(1, 0)).begins_with("Only in the caves"), "not on the surface")
	var spot := here + Vector2i.LEFT
	w.set_tile(spot, w.T.CAVE_FLOOR)
	w.set_tile(spot + Vector2i.DOWN, w.T.CAVE_FLOOR)
	var below := Levels.on(spot, -2)
	w.set_tile(below, w.T.WALL)
	_check(w.building.why_not("mine_shaft", spot) == "Something is in the way below", "not onto what you built")
	w.set_tile(below, w.T.CAVE_WALL)
	w.inventory.add("mine_shaft", 1)
	w.building.put("mine_shaft", spot)
	_check(w.get_tile(spot) == TileDefs.id_of("MINE_SHAFT") and w.inventory.count("mine_shaft") == 0, "built")
	_check(w.caves.interact(spot) and w.level == -2 and w.get_tile(below) == w.T.CAVE_EXIT, "it leads down, even into solid rock")
	_check(_here() == below + Vector2i.DOWN, "there is room to stand")
	_check(w.caves.interact(below) and w.level == -1 and _here() == spot + Vector2i.DOWN, "and back up to the shaft")
	w.building._take_back(spot, "mine_shaft")
	_check(w.get_tile(spot) == w.T.CAVE_FLOOR and w.inventory.count("mine_shaft") == 1, "you get it back")
	_check(w.get_tile(below) == w.T.CAVE_FLOOR, "and the ladder below is gone")
	w.building.put("mine_shaft", spot)
	w.caves.interact(spot)
	await process_frame
	_check(w.level == -2 and deep != Vector2i.ZERO, "down again")


func _map() -> void:
	print("Map")
	var map: Node = w.minimap
	map.update()
	_check(map.is_explored(_here()) and not map.is_explored(Levels.on(_here() + Vector2i(0, 30), 0)), "the Deeps are drawn as you go")
	_points(map)


func _points(map: Node) -> void:
	var marks: Script = load("res://waypoints.gd")
	var points: Array = [0, -1, -2].map(func(l: int) -> Vector2i: return Levels.on(_here(), l))
	for cell: Vector2i in points:
		marks.add(cell, "p%d" % Levels.of(cell), "danger", 0)
	for cell: Vector2i in points:
		var seen: Array = marks.shown_with(cell).map(func(p: Dictionary) -> String: return p["name"])
		_check(seen.has("p%d" % Levels.of(cell)) and seen.size() == 1, "waypoints of level %d only" % Levels.of(cell))
	map.set_full(true)
	var names: Array[String] = []
	for i in 4:
		names.append(map.screen._layer.text)
		map.screen._layer.pressed.emit()
	_check(names == ["Map: Deeps", "Map: Core", "Map: Surface", "Map: Caves"], "the button goes through all four %s" % [names])
	map.set_full(false)


func _saved() -> void:
	print("Saved")
	var here := _here()
	var fire: Array = w.lights.cells.keys().filter(func(c: Vector2i) -> bool: return Levels.is_deep(c))
	state.bed = here
	_check(w._saver.save(), "saved")
	w.queue_free()
	await process_frame
	await process_frame
	_check(state.load_game() == "", "loaded")
	state.pending_load = true
	await _start()
	_check(w.level == -2 and _here() == here, "you wake up on the same spot (level %d, %s, was %s)" % [w.level, _here(), here])
	_check(state.bed == here, "a bed in the Deeps")
	_check(fire.size() == 1 and w.get_tile(fire[0]) == w.T.CAMPFIRE, "with your campfire")
	_check(state.waypoints.any(func(p: Dictionary) -> bool: return Levels.is_deep(p["cell"])), "and the waypoint")


func _older_world() -> void:
	print("Older worlds")
	CaveGenerator.rules = 11
	var map := EndlessGenerator.new(12345, 11)
	var none := true
	for x in range(-3, 3):
		for y in range(-3, 3):
			none = none and map.shaft_in(DeepGenerator.region_of(Levels.on(Vector2i.ZERO, -1)) + Vector2i(x, y)) == null
	_check(none, "their caves stay as they were")
	var open := 0
	for x in 40:
		open += int(TileDefs.is_walkable(map.tile_at(Levels.on(Vector2i(x * 3, 0), -2))))
	_check(open > 8, "and the Deeps are there for a shaft you build")
