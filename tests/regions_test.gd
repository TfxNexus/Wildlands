extends SceneTree
## The kinds of cave: which one is where, and how they are drawn (2.7, D-117).
##   godot --headless --path . -s tests/regions_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://regions_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://regions_test_settings.cfg"
	Totals.path = "user://regions_test_totals.json"
	var w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	w.spawner.set_process(false)
	w.animals.set_process(false)
	var regions = w.regions
	var kinds: int = regions.NAMES.size()

	print("Which is where")
	var seen := {}
	var below := {}   # kind the land asks for -> {kind of cave: how often}
	for i in 3600:
		var cell := Vector2i(i % 60 - 30, i / 60 - 30) * 25
		var kind: int = regions.at(cell)
		seen[kind] = true
		var biome: String = TileDefs.get_def(w.map.generator._wild(cell)).get("biome", "")
		if CaveKinds.UNDER.has(biome):
			var count: Dictionary = below.get_or_add(CaveKinds.UNDER[biome], {})
			count[kind] = int(count.get(kind, 0)) + 1
	_check(seen.size() == kinds, "all %d kinds are found (%d)" % [kinds, seen.size()])
	for land: int in below:
		var most: int = below[land].values().max()
		_check(below[land].get(land, 0) == most, "%s are what you mostly find below their land %s" % [regions.NAMES[land], below[land]])
	_check(regions.at(Vector2i(-70, 19)) == regions.at(Levels.on(Vector2i(-70, 19), Levels.CAVES)), "asked from above or below, the answer is the same")
	var before: int = regions.at(Vector2i(164, 73))
	_check(load("res://cave_regions.gd").new(w).at(Vector2i(164, 73)) == before, "and the same each time")

	print("The look")
	var ice := Levels.on(Vector2i(-70, 19), Levels.CAVES)
	_check(regions.NAMES[regions.at(ice)] == "Ice caves", "ice caves lie under the snow")
	w.creative.teleport(ice)
	for i in 30:
		await process_frame
	var here: Vector2i = w.world_to_cell(w.player.position)
	var spot := Levels.flat(here)
	_check(regions._image.get_pixel(spot.x & 255, spot.y & 255).r8 == 2, "the shader knows the region")
	var wall := here + Vector2i(1, 0)
	w.set_tile(wall, w.T.CAVE_WALL)
	_check(w._chunks.objects[wall].material == regions.rock_paint, "rock is painted by region")
	w.set_tile(wall, w.T.CAVE_FLOOR)
	var floor_kinds := {}
	for x in range(-20, 21):
		for y in range(-12, 13):
			var cell := here + Vector2i(x, y)
			if w._chunks._open.decor.get_cell_source_id(Levels.flat(cell)) == 5:
				floor_kinds[w._chunks._open.decor.get_cell_atlas_coords(Levels.flat(cell)).y + 1] = regions.at(cell)
	_check(not floor_kinds.is_empty() and floor_kinds.keys().all(func(k: int) -> bool: return floor_kinds[k] == k), "what lies on the floor fits the region")
	_check(regions._on, "the floor is painted in the caves")

	print("Travel")
	for i in kinds:
		_check(w.creative.find_site(regions.NAMES[i].to_lower()) and regions.at(w.world_to_cell(w.player.position)) == i, "creative goes to the " + regions.NAMES[i].to_lower())
	w.creative.teleport(ice)
	await process_frame

	print("Its name")
	w.caves._region_for = 10.0
	w.caves._region = regions.names()[regions.at(here)]
	w.caves._tell_region(here)
	_check(w.caves._named.has(regions.names()[regions.at(here)]), "you are told where you are")

	print("Elsewhere")
	w.creative.teleport(Vector2i(-70, 19))
	for i in 5:
		await process_frame
	_check(not regions._on, "cave floor on the surface stays plain")
	var rock: Vector2i = w.world_to_cell(w.player.position) + Vector2i(2, 0)
	w.set_tile(rock, w.T.CAVE_WALL)
	_check(w._chunks.objects[rock].material != regions.rock_paint, "and so does rock")
	w.creative.teleport(Levels.on(Vector2i(-70, 19), Levels.DEEPS))
	for i in 5:
		await process_frame
	var deep: Vector2i = w.world_to_cell(w.player.position) + Vector2i(2, 0)
	w.set_tile(deep, w.T.CAVE_WALL)
	_check(w._chunks.objects[deep].material != regions.rock_paint, "the Deeps keep their violet rock")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
