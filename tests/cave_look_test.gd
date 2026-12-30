extends SceneTree
## How cave rock joins up, ore in rock, and the pictures of dangerous ground (2.2).
##   godot --headless --path . -s tests/cave_look_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://cave_look_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://cave_look_test_settings.cfg"
	Totals.path = "user://cave_look_test_totals.json"
	root.size = Vector2i(1440, 810)
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await process_frame
	w.spawner.set_process(false)
	w.animals.set_process(false)
	var chunks = w._chunks
	var at: Vector2i = w.world_to_cell(w.player.position) + Vector2i(4, 0)
	var rock: int = w.T.CAVE_WALL
	for x in range(-3, 4):
		for y in range(-3, 4):
			w.set_tile(at + Vector2i(x, y), rock)

	print("Rock")
	_check(chunks.rock_mask(at) == 255, "deep in the rock, every neighbour counts")
	w.set_tile(at + Vector2i(1, 1), w.T.CAVE_FLOOR)
	_check(chunks.rock_mask(at) == 255 - 32, "a gap at a corner is seen")
	_check(chunks.objects[at].region_rect.position == _place(255 - 32, at), "and the rock beside it is redrawn")
	w.set_tile(at + Vector2i(0, 1), w.T.CAVE_FLOOR)
	_check(chunks.rock_mask(at) == 255 - 32 - 4 - 64, "with a side open, its corners no longer matter")
	var texture: Texture2D = chunks.objects[at].texture
	_check(texture.get_size() == Vector2(64 * 24, 32 * 24), "the sheet has room for every neighbour set, in eight versions")
	var under := func(cell: Vector2i) -> bool: return chunks.objects[cell].get_children().any(func(c: Node) -> bool: return c.texture == chunks._foot)
	_check(under.call(at) and not under.call(at + Vector2i(-1, 0)), "a rock face throws its shadow on the floor, buried rock doesn't")
	var sheet := texture.get_image()
	var empty := 0
	var seen := {}
	for mask in 256:
		var real := mask
		for i in 4:
			if mask & chunks.ROCK_BESIDE[i] != chunks.ROCK_BESIDE[i]:
				real &= ~(16 << i)
		if real != mask:
			continue
		seen[mask] = true
		for part in 8:
			if sheet.get_region(Rect2i(Rect2(_place(mask, Vector2i(part % 4, part / 4)), Vector2(24, 24)))).is_invisible():
				empty += 1
	_check(seen.size() == 47 and empty == 0, "all 47 shapes have a picture")

	print("Ore")
	for i in 11:
		var name: String = ["COPPER_ORE", "COAL", "IRON_ORE", "GOLD_ORE", "TIN_ORE", "SILVER_ORE",
			"QUARTZ_VEIN", "AMBER_VEIN", "RUBY_VEIN", "SAPPHIRE_VEIN", "EMERALD_VEIN"][i]
		w.set_tile(at, TileDefs.id_of(name))
		var vein := _vein(chunks, at)
		_check(vein.region_rect.position.x <= 24.0 and vein.region_rect.position.y == i * 24.0, "%s shows in the rock face" % name)
	w.set_tile(at + Vector2i(0, 1), rock)
	_check(_vein(chunks, at).region_rect.position.x >= 48.0, "and differently once it is walled in")
	var lit := func(by: Vector2i) -> bool: return chunks.objects[at + by].get_children().any(func(c: Node) -> bool: return c.texture == chunks._glow)
	_check(lit.call(Vector2i.ZERO) and lit.call(Vector2i(0, -2)), "buried ore lights the rock around it")
	_check(not lit.call(Vector2i(0, -3)), "but not far")
	w.set_tile(at, rock)
	_check(not lit.call(Vector2i(0, -1)), "and mined out, it goes dark again")
	w.set_tile(at, TileDefs.id_of("COAL"))
	_check(chunks.rock_mask(at + Vector2i(0, -1)) == 255, "ore joins up with plain rock")

	print("In front and behind")
	# Godot's y-sort sees two heights as equal within a hundred-thousandth: 5 px down here
	for tile: String in ["CAVE_WALL", "COAL", "STORAGE", "FURNACE", "ANVIL", "CRYSTAL", "LEANTO"]:
		for x in range(-2, 3):
			for y in range(-3, 4):
				w.set_tile(at + Vector2i(x, y), w.T.CAVE_FLOOR)
		w.set_tile(at, TileDefs.id_of(tile))
		var solid: Rect2 = w.bodies.solid_box(at)
		var clear := true
		for way: float in [1.0, -1.0]:
			var spot := solid.get_center() + Vector2(0, 40.0 * way)
			while w.can_move_to(spot - Vector2(0, way)):
				spot.y -= way
			var apart: float = (spot.y - chunks.objects[at].position.y) * way
			clear = clear and apart > absf(spot.y) * 0.00001 + 0.5
		_check(clear, "you are clearly in front of or behind %s" % tile)

	print("Dangerous ground")
	var source: TileSetAtlasSource = chunks._open.decor.tile_set.get_source(1)
	for overlay in 6:
		var ok := true
		for roll in 7:
			ok = ok and source.has_tile(TileArt.hazard_picture(overlay, roll))
		_check(ok, "hazard %d has all its pictures" % overlay)
	_check(source.get_tile_animation_frames_count(TileArt.hazard_picture(TileArt.VENT_COLUMN, 0)) == 4, "vents steam")

	w.free()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


## Where the picture for a neighbour set is on the sheet.
func _place(mask: int, cell: Vector2i) -> Vector2:
	return Vector2(mask % 16 + 16 * posmod(cell.x, 4), mask / 16 + 16 * posmod(cell.y, 2)) * 24.0


## The ore in the rock at `cell`.
func _vein(chunks: RefCounted, cell: Vector2i) -> Sprite2D:
	var veins: Texture2D = chunks._sheet("veins")["texture"]
	return chunks.objects[cell].get_children().filter(func(c: Node) -> bool: return c.texture == veins).back()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
