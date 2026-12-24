extends SceneTree
## godot --headless --path . -s tests/endless_test.gd

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
	var chunks: Array[Vector2i] = []
	for x in range(-3, 3):
		for y in range(-3, 3):
			chunks.append(Vector2i(x, y))
	for world_seed in [1, 12345, 987654]:
		var forward := EndlessGenerator.new(world_seed)
		var backward := EndlessGenerator.new(world_seed)
		var first := {}
		for c in chunks:
			first.merge(forward.generate_chunk(c))
		var same := true
		for i in range(chunks.size() - 1, -1, -1):
			var again := backward.generate_chunk(chunks[i])
			for cell: Vector2i in again:
				same = same and again[cell] == first[cell]
		_check(same, "seed %d: load order does not change the map" % world_seed)
		_check(first == _whole_pass(world_seed, -48, 48),
			"seed %d: matches smoothing and spacing done on the whole area at once" % world_seed)

	var far := EndlessGenerator.new(12345)
	var start := Time.get_ticks_msec()
	for i in 20:
		far.generate_chunk(Vector2i(100000 + i, -100000))
	var per_chunk := (Time.get_ticks_msec() - start) / 20.0
	print("      %.1f ms per new chunk, 100,000 chunks from the start" % per_chunk)
	_check(EndlessGenerator.new(1).generate_chunk(Vector2i(5, 5))
		!= EndlessGenerator.new(2).generate_chunk(Vector2i(5, 5)), "seeds differ")
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(1 if _failed else 0)


## The old whole-map way, on a padded area, using the game's own WorldGenerator passes.
func _whole_pass(world_seed: int, from: int, to: int) -> Dictionary:
	var gen := EndlessGenerator.new(world_seed)
	const PAD := 48  # far enough that the padded edge cannot affect the middle
	var grid := {}
	for x in range(from - PAD, to + PAD):
		for y in range(from - PAD, to + PAD):
			grid[Vector2i(x, y)] = gen._raw_tile(Vector2i(x, y))
	WorldGenerator._smooth_coast(grid)
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WorldGenerator.CLIMATE))
	WorldGenerator._space_out(grid, world_seed, rules["spacing"])
	var middle := {}
	for x in range(from, to):
		for y in range(from, to):
			middle[Vector2i(x, y)] = grid[Vector2i(x, y)]
	return middle
