extends SceneTree
## Chasms, rivers and old bridges in the caves and the Deeps (2.7, D-119).
##   godot --headless --path . -s tests/chasm_test.gd

const AREA := 110

var state: Node
var w: Node2D
var failed := 0
var chasm := TileDefs.id_of("CHASM")
var water := TileDefs.id_of("WATER")


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failed += 1


func _run() -> void:
	state = root.get_node("GameState")
	SaveSystem.base = "user://test_chasm_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_chasm.cfg"
	Totals.path = "user://test_chasm_totals.json"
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
	await _build()
	await _fall()
	await _bottom()
	_sites()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	quit(mini(failed, 1))


func _land() -> void:
	print("Land")
	for number: int in [12345, 7]:
		CaveGenerator.rules = SaveSystem.WORLD_GEN
		for level in [-1, -2]:
			var map := EndlessGenerator.new(number, SaveSystem.WORLD_GEN)
			var tiles := {}
			var spans: Array[Vector2i] = []
			var count := {chasm: 0, water: 0}
			for x in range(-AREA, AREA):
				for y in range(-AREA, AREA):
					var cell := Levels.on(Vector2i(x, y), level)
					var type := map.tile_at(cell)
					tiles[cell] = type
					if count.has(type):
						count[type] += 1
					if TileDefs.get_def(type).has("span"):
						spans.append(cell)
			_check(count[chasm] > 150 and count[water] > 400, "seed %d, level %d: chasms %d, water %d" % [number, level, count[chasm], count[water]])
			var good := 0
			var bad := 0
			var beside := 0
			for cell in spans:
				var def := TileDefs.get_def(tiles[cell])
				var way := Vector2i.RIGHT if def["span"] == "east" else Vector2i.DOWN
				for side in [way, -way]:
					var next: Vector2i = cell + side
					if not tiles.has(next) or TileDefs.get_def(tiles[next]).get("span", "") == def["span"]:
						continue
					if TileDefs.is_walkable(tiles[next]):
						good += 1
					else:
						bad += 1
				if tiles.has(cell + Vector2i(way.y, way.x)) and TileDefs.get_def(tiles[cell + Vector2i(way.y, way.x)]).has("span"):
					beside += 1
			_check(good > 8 and bad == 0, "%d ends of old bridges on open floor, %d not" % [good, bad])
			_check(beside == 0, "none side by side (%d)" % beside)
			var again := EndlessGenerator.new(number, SaveSystem.WORLD_GEN)
			var same := true
			for i in 400:
				var cell: Vector2i = tiles.keys()[(i * 7919) % tiles.size()]
				same = same and again.tile_at(cell) == tiles[cell]
			_check(same, "the same in any order")
		var shafts := 0
		var closed := 0
		var world := EndlessGenerator.new(number, SaveSystem.WORLD_GEN)
		for x in range(-AREA, AREA):
			for y in range(-AREA, AREA):
				var cell := Levels.on(Vector2i(x, y), -1)
				if world.tile_at(cell) != TileDefs.id_of("DEEP_SHAFT"):
					continue
				shafts += 1
				if not [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].any(func(d: Vector2i) -> bool: return TileDefs.is_walkable(world.tile_at(cell + d))):
					closed += 1
		_check(shafts > 3 and closed == 0, "%d shafts can be reached" % shafts)


func _older() -> void:
	print("Older worlds")
	CaveGenerator.rules = 12
	var map := EndlessGenerator.new(12345, 12)
	var found := 0
	for x in range(-AREA, AREA, 2):
		for y in range(-AREA, AREA, 2):
			var def := TileDefs.get_def(map.tile_at(Levels.on(Vector2i(x, y), -1)))
			found += int(def.has("chasm") or def.has("span"))
	_check(found == 0, "their caves stay as they are")


## Floor with a strip of `type` three wide: the cell west of it.
func _strip(level: int, type: int) -> Vector2i:
	var home := Levels.on(Vector2i(40, 40), level)
	for x in range(-7, 8):
		for y in range(-7, 8):
			w.set_tile(home + Vector2i(x, y), type if x in [1, 2, 3] else TileDefs.id_of("CAVE_FLOOR"))
	w.level = level
	w.player.set_boating(false)
	w.player.position = w.cell_to_world(home)
	w.map.update(home)
	w.refresh_view()
	return home


func _build() -> void:
	print("Building one")
	for type: int in [chasm, water]:
		var home := _strip(-1, type)
		await process_frame
		state.inventory.remove("bridge", state.inventory.count("bridge"))
		_check(w.bridges.plan(home + Vector2i.LEFT).why != "", "not over open floor")
		_check(not w.is_open(home + Vector2i.RIGHT), "you can't walk over it")
		state.inventory.add("bridge", 5)
		w.bridges.build(home + Vector2i.RIGHT)
		var name: String = TileDefs.get_def(w.get_tile(home + Vector2i.RIGHT))["name"]
		_check(name == ("CHASM_BRIDGE" if type == chasm else "RIVER_BRIDGE") and state.inventory.count("bridge") == 2, "three pieces: " + name)
		_check([1, 2, 3].all(func(x: int) -> bool: return w.is_open(home + Vector2i(x, 0))), "now you can")
		_check([1, 2, 3].map(func(x: int) -> int: return w.bridges.column_of(home + Vector2i(x, 0))) == [0, 1, 3] \
			or [1, 2, 3].map(func(x: int) -> int: return w.bridges.column_of(home + Vector2i(x, 0))) == [0, 2, 3], "ends and a middle")
		_check(w.building.piece_at(home + Vector2i(2, 0)) == "bridge" and not w.building.can_place("torch", home + Vector2i(2, 0)), "a bridge, and nothing goes on it")
		w.bridges.take_down(home + Vector2i(2, 0))
		_check(w.get_tile(home + Vector2i(1, 0)) == type and w.get_tile(home + Vector2i(3, 0)) == type, "taken down: the gap is back")
	var place := _strip(-1, chasm)
	for x in range(4, 26):
		w.set_tile(place + Vector2i(x, 0), chasm)
	_check(w.bridges.plan(place + Vector2i.RIGHT).why.begins_with("No ground"), "not further than a bridge reaches")
	_check(w.blocks.why_not("dirt_block", place + Vector2i.RIGHT) != "", "and it can't be filled")


func _fall() -> void:
	print("Falling")
	var home := _strip(-1, chasm)
	w.stats.health = 100.0
	w.ledges.push(Vector2i.RIGHT, true, 0.0)
	w.ledges.push(Vector2i.RIGHT, true, 0.4)
	_check(w.level == -1, "a short push only warns you")
	w.ledges.push(Vector2i.RIGHT, false, 0.4)
	w.ledges.push(Vector2i.RIGHT, true, 0.8)
	_check(w.level == -1, "stepping back starts over")
	w.ledges.push(Vector2i.RIGHT, true, 0.0)
	w.ledges.push(Vector2i.RIGHT, true, 1.2)
	await process_frame
	var now: Vector2i = w.world_to_cell(w.player.position)
	_check(w.level == -2 and Levels.is_deep(now) and w.is_open(now), "you land in the Deeps")
	_check(Levels.flat(now).distance_to(Levels.flat(home)) < 25, "close to right below")
	_check(w.stats.health < 95.0 and w.stats.health > 50.0, "and it hurts: %d left" % w.stats.health)


func _bottom() -> void:
	print("In the Deeps")
	_strip(-2, chasm)
	await process_frame
	var health: float = w.stats.health
	w.ledges.push(Vector2i.RIGHT, true, 0.0)
	for i in 5:
		w.ledges.push(Vector2i.RIGHT, true, 0.5)
	_check(w.level == -2 and w.stats.health == health, "nothing below: you stay where you are")


func _sites() -> void:
	print("Creative")
	for what: String in ["chasm", "underground river", "old bridge"]:
		_check(what in w.creative.sites() and w.creative.find_site(what) and w.level == -1, "go to " + what)
