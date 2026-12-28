extends SceneTree
## The camp set: every piece has its picture, a fire stays solid, planks go on from tile to tile.
## Run: godot --headless --path . -s tests/stations_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(what: String, ok: bool) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		_failed += 1


func _run() -> void:
	GameSettings.path = "user://stations_settings.cfg"
	Totals.path = "user://stations_totals.json"
	SaveSystem.base = "user://stations_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	root.get_node("GameState").setup_seed = 4242
	var world: Node2D = load("res://main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var sheet: Dictionary = TileArt.object_sheet("stations")
	var image: Image = sheet["texture"].get_image()
	for piece: String in ["BED", "STORAGE", "FURNACE", "ANVIL", "CAMPFIRE", "CAVE_CHEST", "CAVE_CHEST_OPEN"]:
		var art: Dictionary = TileDefs.get_def(TileDefs.id_of(piece))["object"]
		var drawn: bool = art["sheet"] == "stations"
		for frame in int(art.get("frames", 1)):
			var cell := Rect2i((int(art["col"]) + frame) * 48, 0, 48, 48)
			drawn = drawn and cell.end.x <= image.get_width() and image.get_region(cell).get_used_rect().end.y >= 46
		_check("%s has its pictures, standing on the ground" % piece, drawn)
	var here: Vector2i = world.world_to_cell(world.player.position)
	var fire := here + Vector2i(4, 0)
	for x in range(-1, 8):
		for y in range(-4, 5):
			world.set_tile(here + Vector2i(x, y), world.T.GRASS)
	world.set_tile(fire, world.T.CAMPFIRE)
	world._chunks.fade_around(world.player.position, [world.ground.map_to_local(fire)] as Array[Vector2])
	_check("a campfire doesn't fade because of itself", world._chunks.objects[fire].modulate.a == 1.0)
	world.set_tile(here + Vector2i(1, 2), world.T.FLOOR)
	world.set_tile(here + Vector2i(2, 2), world.T.FLOOR)
	var decor: TileMapLayer = world._chunks._decor
	var left := decor.get_cell_atlas_coords(here + Vector2i(1, 2))
	var right := decor.get_cell_atlas_coords(here + Vector2i(2, 2))
	_check("planks go on into the next tile", right.x == (left.x + 1) % 4 and right.y == left.y)
	SaveSystem.delete()
	print("RESULT: ", "PASS" if _failed == 0 else "FAIL (%d)" % _failed)
	quit(_failed)
