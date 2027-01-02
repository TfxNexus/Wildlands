extends SceneTree
## Cracked rock and cave-ins (2.7, D-125).
##   godot --headless --path . -s tests/cave_in_test.gd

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
	SaveSystem.base = "user://test_cave_in_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_cave_in.cfg"
	Totals.path = "user://test_cave_in_totals.json"
	Drops.instant = true
	_land()
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.spawner.enabled = false
	w.animals.enabled = false
	w.water_life.enabled = false
	w.set_process(false)
	w.cave_ins.set_process(false)
	w.player.set_physics_process(false)
	_fall(-1)
	_fall(-2)
	_never_alone()
	_held()
	_mined()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	quit(mini(failed, 1))


func _type(cell: Vector2i) -> String:
	return TileDefs.get_def(w.get_tile(cell))["name"]


func _land() -> void:
	print("Where the cracks are")
	var odd := {}
	CaveGenerator.rules = SaveSystem.WORLD_GEN
	for number: int in [12345, 7]:
		var map := EndlessGenerator.new(number, SaveSystem.WORLD_GEN)
		var again := EndlessGenerator.new(number, SaveSystem.WORLD_GEN)
		for level: int in [-1, -2]:
			var patches := 0
			var good := true
			var same := true
			for x in range(-5, 5):
				for y in range(-5, 5):
					var area := Cracks.area_of(Levels.on(Vector2i(x, y) * Cracks.AREA, level))
					var patch: Dictionary = map.cracks_of(Levels.on(Vector2i.ZERO, level)).patch_of(area)
					patches += int(not patch.is_empty())
					same = same and patch.hash() == again.cracks_of(Levels.on(Vector2i.ZERO, level)).patch_of(area).hash()
					for cell: Vector2i in patch:
						odd[TileDefs.get_def(map.tile_at(cell))["name"]] = true
						good = good and map.tile_at(cell) == TileDefs.id_of("CRACKED_ROCK")
			_check(patches >= 5 and patches <= 60 and good and same, "seed %d, level %d: %d patches in 100 areas %s" % [number, level, patches, "" if good and same else str([good, same, odd])])
	CaveGenerator.rules = 11
	var old := EndlessGenerator.new(12345, 11)
	var none := true
	for x in range(-60, 60):
		for y in range(-60, 60):
			none = none and old.tile_at(Levels.on(Vector2i(x, y), -1)) != TileDefs.id_of("CRACKED_ROCK")
	_check(none, "none in older worlds")
	CaveGenerator.rules = SaveSystem.WORLD_GEN


## Beside cracked rock on this level: the patch, or [].
func _go(level: int) -> Array:
	w.level = level
	w.player.position = w.cell_to_world(Levels.on(Vector2i(w.world_to_cell(w.player.position).x + 40, 0), level))
	if not w.creative.find_site("cracked rock"):
		return []
	var here: Vector2i = w.world_to_cell(w.player.position)
	for x in range(-2, 3):
		for y in range(-3, 1):
			if w.cave_ins.is_cracked(w.get_tile(here + Vector2i(x, y))):
				return w.cave_ins.patch_at(here + Vector2i(x, y))
	return []


func _wait(seconds: float) -> void:
	for i in int(seconds * 20.0):
		w.cave_ins.advance(0.05)


func _fall(level: int) -> void:
	print("Level %d" % level)
	var patch := _go(level)
	_check(patch.size() >= 3 and w.level == level, "found cracked rock (%d cells)" % patch.size())
	if patch.is_empty():
		return
	var health: float = w.stats.health
	w.stats.invincible = false
	w.inventory.add("steel_pickaxe", 1)
	for i in 9:
		if w.inventory.slots[i] != null and w.inventory.slots[i][0] == "steel_pickaxe":
			w.inventory.select(i)
	w.stats.stamina = 100.0
	w._gathering.strike(patch[0])
	_check(w.cave_ins.is_falling(patch[0]) and _type(patch[0]) == "CRACKED_ROCK", "one hit brings it down, but not at once")
	_wait(0.8)
	_check(_type(patch[0]) == "CRACKED_ROCK" and w.stats.health == health, "there is time to get away")
	var falling: Dictionary = w.cave_ins._falls[0].cells
	var under: Vector2i = falling.keys().filter(func(c: Vector2i) -> bool: return not falling[c] and w.bodies.has_room(w.cell_to_world(c)))[0]
	w.player.position = w.cell_to_world(under)
	seed(1)   # which floor gets rubble is luck
	_wait(0.5)
	_check(patch.all(func(c: Vector2i) -> bool: return _type(c) in ["CAVE_FLOOR", "RUBBLE"]), "it is all down")
	_check(w.stats.health < health and w.stats.last_cause == "cave_in", "and it hurts who stands below (%d)" % (health - w.stats.health))
	_check(_type(under) != "RUBBLE" and w.bodies.has_room(w.player.position), "but you are not buried")
	var heap := Vector2i.MAX
	for x in range(-4, 5):
		for y in range(-4, 5):
			if _type(patch[0] + Vector2i(x, y)) == "RUBBLE":
				heap = patch[0] + Vector2i(x, y)
	_check(heap != Vector2i.MAX and not w.is_open(heap), "rubble lies there")
	if heap != Vector2i.MAX:
		for i in 8:
			w.stats.stamina = 100.0
			w._gathering.strike(heap)
		_check(_type(heap) == "CAVE_FLOOR", "and can be cleared")
	w.stats.health = 100.0


func _never_alone() -> void:
	print("Never by itself")
	var patch := _go(-1)
	_wait(30.0)
	_check(patch.all(func(c: Vector2i) -> bool: return _type(c) == "CRACKED_ROCK"), "it stays up while you leave it alone")
	var far := patch[0] as Vector2i + Vector2i(0, 4)
	w.cave_ins.disturb(far)
	_check(not w.cave_ins.is_falling(patch[0]), "and when you hit rock further away")
	var beside: Vector2i = patch[0] + Vector2i(-1, -1)
	while w.cave_ins.is_cracked(w.get_tile(beside)):
		beside += Vector2i.LEFT
	w.cave_ins.disturb(beside)
	_check(w.cave_ins.is_falling(patch[0]), "but not when you hit the rock beside it")
	# creatures below, a floor you laid, and you on another level
	var trap: Vector2i = patch[0] + Vector2i.DOWN
	while w.cave_ins.is_cracked(w.get_tile(trap)):
		trap += Vector2i.DOWN
	w.set_tile(trap, TileDefs.id_of("FLOOR"))
	w.spawner.restore(w.cell_to_world(trap), 40, false, false, -1)
	var slime: Creature = null
	for one: Creature in w.creatures():
		if w.cell_of(one) == trap:
			slime = one
	w.level = 0
	w.player.position = w.cell_to_world(Levels.flat(trap))
	var health: float = w.stats.health
	_wait(1.4)
	_check(slime != null and slime.hp < 40, "it falls on creatures")
	_check(_type(trap) == "FLOOR", "what you built stays")
	_check(w.stats.health == health, "and you are safe on another level")


func _held() -> void:
	print("Held up")
	var patch := _go(-1)
	var post: Vector2i = patch[0] + Vector2i.DOWN * 2
	w.set_tile(post, TileDefs.id_of("PILLAR"))
	w.cave_ins.disturb(patch[0])
	_check(not w.cave_ins.is_falling(patch[0]), "a pillar holds it")
	w.set_tile(post, TileDefs.id_of("CAVE_FLOOR"))
	w.cave_ins.disturb(patch[0])
	_check(w.cave_ins.is_falling(patch[0]), "until you take it away")
	_wait(1.4)


func _mined() -> void:
	print("Save and showrooms")
	var patch := _go(-1)
	w.cave_ins.disturb(patch[0])
	_check(w._saver.save() and state.load_game() == "", "saving while it falls")
	_check(w.creative.sites().has("cracked rock"), "a button in the creative panel")
