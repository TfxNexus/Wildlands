extends SceneTree
## godot --headless --path . -s tests/tunnel_test.gd
## Tunnels in hills (2.5, D-097): digging in, walking in and out, what opens, and what follows.

var _failed := 0
var w: Node2D
var h: Heights
var state: Node


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://tunnel_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://tunnel_test.cfg"
	Totals.path = "user://tunnel_test_totals.json"
	state = root.get_node("GameState")
	state.setup_creative = true
	_names()
	await _open()
	for way: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
		await _dig_in(way)
	await _inside()
	_refused()
	_panel()
	await _saved()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "%d FAILED" % _failed))
	quit(0 if _failed == 0 else 1)


func _open() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	for one: Node in [w.animals, w.spawner, w.water_life]:
		one.set_process(false)
	w.creative.clear_enemies()
	h = w.heights


func _names() -> void:
	print("Levels")
	var cell := Vector2i(-7, 40)
	for level in range(-1, 4):
		var there := Levels.on(cell, level)
		_check(Levels.of(there) == level and Levels.flat(there) == cell and Levels.from_row(Levels.to_row(there)) == there, "level %d there and back" % level)
	_check(Levels.is_inside(Levels.on(cell, 2)) and not Levels.is_inside(cell) and not Levels.is_inside(Levels.on(cell, -1)), "only 1 to 3 are inside")
	_check(not Levels.is_inside(state.NO_BED), "no bed is nowhere")


## Open ground in front of a side, where you go `way` to get in. No tunnel yet, room for one.
func _side(way: Vector2i) -> Vector2i:
	var home: Vector2i = w.map.spawn
	for reach in 90:
		for x in range(-reach, reach + 1):
			for y: int in (range(-reach, reach + 1) if absi(x) == reach else [-reach, reach]):
				var low := home + Vector2i(x, y)
				if h.at(low + way) != h.at(low) + 1 or not w.is_open(low) or not w.is_open(low - way) or h.slope_on(low) != null:
					continue
				var free := true
				for along in range(1, 7):
					var cell := Levels.on(low + way * along, h.at(low) + 1)
					for near: Vector2i in [Vector2i.ZERO, way, Vector2i(way.y, way.x), -Vector2i(way.y, way.x)]:
						free = free and w.inside.why_not(cell + near) == "" and not w.inside.is_dug(cell + near)
					free = free and h.real(cell) == cell and w.inside.daylight(cell).size() == int(along == 1)
				for near: Vector2i in [Vector2i(way.y, way.x), -Vector2i(way.y, way.x)]:
					free = free and h.slope_on(low + near) == null and h.slope_on(low + way + near) == null
				if free:
					return low
	return Vector2i.MAX


func _hold(id: String) -> void:
	state.inventory.add(id, 1)
	for i in 9:
		state.inventory.select(i)
		if state.inventory.held() == id:
			return


func _stand(cell: Vector2i) -> void:
	w.level = Levels.of(h.real(cell))
	w.player.position = w.cell_to_world(cell)
	w.player.behind = null


## Walks in small steps, as the player does. Returns how far it got.
func _walk(way: Vector2i, px: int) -> float:
	var from: Vector2 = w.player.position
	for i in px * 2:
		var to: Vector2 = w.bodies.carry(w.player.position, Vector2(way) * 0.5, w.player.behind)
		if w.can_move_to(to):
			w.player.step_to(to)
	return from.distance_to(w.player.position)


func _dig_in(way: Vector2i) -> void:
	print("Going ", way)
	var low := _side(way)
	if low == Vector2i.MAX:
		_check(false, "a side to dig into")
		return
	var level := h.at(low) + 1
	var first := Levels.on(low + way, level)
	_stand(low)
	await process_frame
	_check(_walk(way, 12) < 10.0 and w.level == 0, "the rock stops you")
	_stand(low)
	w.controls.mouse_aim = false
	w.player.facing = way
	state.inventory.select(8)
	_check(w.controls.aim.plain_cell() == low + way, "with an empty hand you point at the hill")
	_hold("iron_pickaxe")
	w.controls.aim.pointer = null
	var target: RefCounted = w.controls.aim.hit()
	_check(target.cell == first and target.state == "ok", "with a pickaxe at the rock in it")
	_check(w.controls.aim.judge(first + way).state == "", "but not at the rock behind it")
	var before := w.get_tile(low + way) as int
	for i in 12:
		if not w.inside.is_dug(first):
			w.stats.stamina = 100.0
			w._gathering.strike(first)
	_check(w.inside.is_dug(first) and w.get_tile(first) == w.T.CAVE_FLOOR, "a few hits open it")
	_check(w.get_tile(low + way) == before and not w.data.places.has(low + way), "the ground on top is untouched")
	var loot: Array = w.drops.all().filter(func(d: Node2D) -> bool: return d.position.distance_to(w.cell_to_world(first)) < 40.0)
	_check(not loot.is_empty() and loot.all(func(d: Node2D) -> bool: return d.visible), "its stone lies there to see")
	_check(w.inside._mouths.has(first), "the mouth is drawn")
	for along in range(2, 5):
		w.set_tile(Levels.on(low + way * along, level), w.T.CAVE_FLOOR)
	_check(w.level == 0, "you are still outside")
	_stand(low)
	_walk(way, 48)
	_check(w.level == level and h.real(w.world_to_cell(w.player.position)) == Levels.on(low + way * 4, level) or w.player.position.distance_to(w.cell_to_world(low)) > 40.0, "you just walk in")
	_check(is_equal_approx(w.bodies.player_height(), float(h.at(low))), "on the height of the ground outside")
	await process_frame
	_check(w.inside.hides(low + way * 3) and w.inside._open.size() >= 4, "the hill opens above you")
	_check(not w.inside.hides(low + way * 3 + Vector2i(way.y, way.x) * 4), "but only around the tunnel")
	_check(w.inside._veil.visible, "and the land outside goes dim")
	_check(_walk(way, 40) < 28.0, "the rock at the end stops you")
	var side := Vector2i(way.y, way.x).abs()
	_check(_walk(side, 20) < 14.0 and w.level == level, "and at the sides")
	w.player.position = w.cell_to_world(low + way * 4)
	_walk(-way, 72)
	_check(w.level == 0 and h.at(w.world_to_cell(w.player.position)) == level - 1, "and out again")
	_stand(low + way * 3)
	_check(w.level == 0 and w.world_to_cell(w.player.position) == low + way * 3, "on top you stand on the top")
	if h.at(low + way * 3) == level and not h.is_face(low + way * 3):
		_walk(-way, 60)
		_check(w.level == 0, "and never drop into the tunnel")
	_stand(low)
	for i in 30:
		w.inside.update(0.05)
	_check(w.inside._cover.is_empty(), "the hill closes behind you")


func _inside() -> void:
	print("Living in it")
	_check(w.creative.dig_tunnel(), "creative mode digs one")
	var low: Vector2i = w.world_to_cell(w.player.position)
	var level := h.at(low) + 1
	var way := Vector2i.ZERO
	for step: Vector2i in w.DIRS4:
		if w.inside.is_dug(Levels.on(low + step, level)):
			way = step
	var room := Levels.on(low + way * 7, level)
	var torch: Array = w.lights.torches.keys().filter(func(c: Vector2i) -> bool: return Levels.of(c) == level)
	_check(way != Vector2i.ZERO and not torch.is_empty() and not w.lights.torches[torch.back()].visible, "a torch in it, out of sight")
	_stand(room)
	for i in 60:
		w.inside.update(0.05)
	_check(w.lights.torches[torch.back()].visible and w.clock.deep > 0.5, "inside it lights the dark")
	_check(w.biome_at(room) == "cave" and not w.caves.under, "it is a cave, but not the underground")
	# a slime comes after you, and one on the hill can't get at you
	var slime: Node2D = w.spawner._add(w.cell_to_world(low), false)
	var above: Node2D = w.spawner._add(w.cell_to_world(room), false)
	slime.set_physics_process(false)
	above.set_physics_process(false)
	for i in 400:
		slime._move((w.cell_to_world(room) - slime.position).limit_length(1.0))
	_check(slime.level == level and slime.position.distance_to(w.cell_to_world(room)) < 20.0, "a slime walks in after you")
	w.inside.update(0.01)
	_check(above.level == 0 and not above.visible and slime.visible, "the one on the hill is out of sight")
	_check(w.apart(above.level, above.position) and not w.apart(slime.level, slime.position), "and out of reach")
	var hp: int = above.hp
	w.player.position = above.position + Vector2(0, 8)
	w._on_player_attacked(Vector2i.UP)
	_check(above.hp == hp and slime.hp < hp, "your sword only hits the one beside you")
	slime.queue_free()
	above.queue_free()
	await process_frame
	# a room with a door
	_check(not w.building.is_enclosed(room), "an open tunnel is no room")
	var mouth := Levels.on(low + way, level)
	_check(w.building.can_place("door", mouth), "a door fits the mouth")
	w.set_tile(mouth, w.T.DOOR)
	_check(w.building.is_enclosed(room), "behind a door it is one")
	w.inside.update(0.01)
	_check(w._chunks.objects.has(mouth), "and you see the door")
	_check(w.spawner.spawn_at(room) == null, "nothing appears in it")
	# things on the floor
	w.set_tile(room, w.T.STORAGE)
	state.storage[room] = []
	_check(w.get_tile(Levels.flat(room)) != w.T.STORAGE, "a chest in it is not on top")
	_check(w.get_tile(Levels.on(low, level)) == w.get_tile(low), "seen from inside, the ground outside is the same")
	_stand(low - way)
	await process_frame
	_check(w.sees(mouth) and not w.sees(room), "from outside you see the mouth and not the room")
	_check(w.controls.aim.touch(low + way) == mouth, "and can reach what stands in the mouth")
	_check(w.minimap._color_of(low + way * 6).get_luminance() < 0.3, "the map shows the tunnel")


func _refused() -> void:
	print("What stays closed")
	var found := 0
	for x in range(-60, 60):
		for y in range(-60, 60):
			var cell: Vector2i = w.map.spawn + Vector2i(x, y)
			var slope := h.slope_on(cell)
			if slope != null and slope.way == Vector2i.DOWN and h.at(cell) > slope.level and w.inside.why_not(Levels.on(cell, slope.level + 1)) != "":
				found += 1
	_check(found > 0, "rock that carries a slope")
	var top := _side(Vector2i.UP) + Vector2i.UP * 4
	var below := Levels.on(top, h.at(top))
	_check(w.inside.why_not(below) == "", "plain rock can be dug")
	w.set_tile(top, w.T.DUG_HOLE)
	_check(w.inside.why_not(below) != "", "not below a hole")
	w.set_tile(top, w.original_tile(top))
	w.set_tile(below, w.T.CAVE_FLOOR)
	_check(w.digging._why_not(top) != "" or h.is_slope(top), "and no hole into a tunnel")


func _panel() -> void:
	print("Workshop tools")
	var low := _side(Vector2i.UP)
	var cell := Levels.on(low + Vector2i.UP, h.at(low) + 1)
	var plan: Array = [w.T.CAVE_FLOOR, WorldData.NOTHING, WorldData.NOTHING]
	w.creative.tools.put(cell, plan)
	w.creative.tools.finish()
	_check(w.inside.is_dug(cell), "the brush digs")
	w.creative.tools.undo()
	_check(not w.inside.is_dug(cell) and not state.places.has(cell), "undo closes it again")


func _saved() -> void:
	print("Saving")
	w.creative.dig_tunnel()
	var low: Vector2i = w.world_to_cell(w.player.position)
	var cell := Vector2i.MAX
	for step: Vector2i in w.DIRS4:
		if w.inside.is_dug(Levels.on(low + step, h.at(low) + 1)):
			cell = Levels.on(low + step * 3, h.at(low) + 1)
	_stand(cell)
	var level: int = w.level
	var at: Vector2 = w.player.position
	w.drops.spawn("stone", 3, 0, at + Vector2(3, 0))
	var slime: Node2D = w.spawner._add(at, false, false, level)
	slime.set_physics_process(false)
	var places: Dictionary = state.places.duplicate(true)
	_check(w._saver.save(), "saved")
	w.queue_free()
	await process_frame
	await process_frame
	state.new_run()
	state.load_game()
	await _open_loaded()
	_check(w.level == level and w.player.position.distance_to(at) < 1.0, "you are back inside")
	_check(state.places == places, "with every tunnel")
	_check(w.inside.is_dug(cell), "dug as it was")


func _open_loaded() -> void:
	state.pending_load = true
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await process_frame
	_check(w.spawner.enemies().any(func(e: Node2D) -> bool: return e.level > 0), "the slime is in there too")
	_check(w.drops.all().any(func(d: Node2D) -> bool: return d.level > 0), "and the stone")
	for one: Node in [w.animals, w.spawner, w.water_life]:
		one.set_process(false)
	w.creative.clear_enemies()
	h = w.heights
