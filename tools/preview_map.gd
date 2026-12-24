extends SceneTree
## Saves a picture of the endless map, one pixel per tile. The white box is today's island size.
## godot --headless --path . -s tools/preview_map.gd -- 12345 preview.png


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var world_seed := int(args[0]) if args.size() > 0 else 12345
	var path: String = args[1] if args.size() > 1 else "preview.png"
	const HALF := 20  # chunks each way from the start
	const SIDE := HALF * 2 * EndlessGenerator.CHUNK
	var gen := EndlessGenerator.new(world_seed)
	var image := Image.create(SIDE, SIDE, false, Image.FORMAT_RGB8)
	var colours := {}
	for cx in range(-HALF, HALF):
		for cy in range(-HALF, HALF):
			var cells := gen.generate_chunk(Vector2i(cx, cy))
			for cell: Vector2i in cells:
				var id: int = cells[cell]
				if not colours.has(id):
					colours[id] = Color(str(TileDefs.get_def(id).get("map", "ff00ff")))
				image.set_pixelv(cell + Vector2i(SIDE, SIDE) / 2, colours[id])
	for i in range(-96, 97):
		for p: Vector2i in [Vector2i(i, -96), Vector2i(i, 96), Vector2i(-96, i), Vector2i(96, i)]:
			image.set_pixelv(p + Vector2i(SIDE, SIDE) / 2, Color.WHITE)
	image.save_png(path)
	quit()
