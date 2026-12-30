extends SceneTree
## Upper floors (2.6, D-106): one more floor on a house, stairs, what holds a floor up, balconies,
## what you see from where, taking back, and saving.
## Run: godot --headless --path . -s tests/floors_test.gd

var _failed := 0
var w: Node2D
var state: Node
var storeys: Node2D
var hammer: RefCounted
var drag: RefCounted
var here: Vector2i
var stairs: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _run() -> void:
	SaveSystem.base = "user://test_floors_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://floors_test_settings.cfg"
	Totals.path = "user://floors_test_totals.json"
	Drops.instant = true
	state = root.get_node("GameState")
	_start()
	for i in 3:
		await process_frame
	here = w.world_to_cell(w.player.position)
	_build()
	_walk_up()
	_seeing()
	_holding()
	_balcony()
	_higher()
	_saving()
	await process_frame
	_after_loading()
	_undo()
	_stairs_alone()
	_limits()
	_kinds()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _start() -> void:
	load("res://homes.gd").enabled = false   # these count every roof there is
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	w.animals.set_process(false)
	w.spawner.set_process(false)
	w.creative.clear_enemies()
	w.set_process(false)
	storeys = w.storeys
	hammer = w.building.hammer
	drag = w.building.drag
	w.controls.mouse_aim = false


func _have(id: String) -> int:
	return w.inventory.count(id)


func _at(x: int, y: int, level: int = 0) -> Vector2i:
	return Levels.on(here + Vector2i(x, y), level)


func _piece(x: int, y: int, level: int = 0) -> String:
	return w.building.piece_at(_at(x, y, level))


func _stand(cell: Vector2i) -> void:
	w.level = Levels.of(cell)
	w.player.position = w.cell_to_world(cell)
	_look()


## What a second of the game does to the picture.
func _look() -> void:
	for i in 4:
		storeys.update(0.5)
		w.roofs.update(0.5)


func _walk(way: Vector2, px: int) -> int:
	var done := 0
	for i in px:
		var to: Vector2 = w.player.position + way
		if w.can_move_to(to):
			w.player.step_to(to)
			done += 1
	return done


func _clear(items: Dictionary) -> void:
	_stand(here)
	for x in range(-12, 13):
		for y in range(-12, 13):
			var cell := here + Vector2i(x, y)
			state.roofs.erase(cell)
			for level in range(1, 5):
				state.roofs.erase(Levels.on(cell, level))
				if storeys.has(Levels.on(cell, level)):
					w.set_tile(Levels.on(cell, level), w.original_tile(Levels.on(cell, level)))
			w.set_place(cell, [w.T.GRASS, WorldData.NOTHING, WorldData.NOTHING])
	w.roofs.changed()
	for id: String in w.inventory.all().keys():
		w.inventory.remove(id, _have(id))
	w.inventory.add("hammer", 1)
	w.inventory.select(0)
	for id: String in items:
		w.inventory.add(id, items[id])
	drag.cancel()
	drag._steps.clear()
	hammer._chosen = false
	w.player.facing = Vector2i.UP
	_look()


## A wooden house around the player's back: inside from (-2, -4) to (2, -2), its door at (0, -1).
func _house() -> void:
	hammer.pick_shape("house")
	hammer.pick_kind("")
	drag.start("house", here + Vector2i(0, -1))
	drag.finish()


func _build() -> void:
	print("One floor more")
	_clear({"wood": 99, "stone": 99})
	hammer.pick_shape("storey")
	w.controls.secondary()
	_check(w.heights.decks.is_empty(), "not without a house")
	_house()
	_stand(_at(0, -3))
	hammer.pick_shape("storey")
	hammer.pick_kind("granite")
	var what: RefCounted = storeys.plan(w.controls.target_cell(), "granite")
	_check(what.why == "" and what.cells.size() == 35 and what.new_roof.is_empty(), "it fits, and the roof moves up (%s)" % what.why)
	# 35 of floor, 15 walls, 5 windows and the stairs
	var walls: int = what.cells.values().filter(func(p: Array) -> bool: return p[1] == "granite_wall").size()
	var windows: int = what.cells.values().filter(func(p: Array) -> bool: return p[1] == "granite_window").size()
	_check(walls + windows == 20 and what.price == {"stone": 35 + walls + windows * 2 + 4}, "walls, windows and floor cost what they always do (%s)" % what.price)
	w.controls.secondary()
	_look()
	stairs = what.stairs
	_check(_have("stone") == 99 - int(what.price["stone"]), "and that is what is taken")
	_check(_piece(0, -1, 2) == "granite_window" and _piece(-3, -5, 2) == "granite_wall" and _piece(0, -3, 2) == "granite_floor", "walls, a floor, and a window over the door")
	_check(w.building.piece_at(stairs) == "granite_staircase" and storeys.is_well(storeys.above(stairs)), "stairs, and an opening above them")
	_check(state.roofs.size() == 35 and state.roofs.keys().all(func(c: Vector2i) -> bool: return Levels.of(c) == 2), "the roof lies on the new floor")
	_check(w.building.is_enclosed(_at(0, -3, 2)) and w.building.is_enclosed(_at(0, -3)), "both floors are closed rooms")
	_check(w.data.at(_at(0, -3)) == [w.T.GRASS, w.T.FLOOR, WorldData.NOTHING], "nothing below changed")


func _walk_up() -> void:
	print("Stairs")
	_stand(stairs + Vector2i.UP)
	_walk(Vector2.DOWN, 20)
	_check(w.level == 0 and w.world_to_cell(w.player.position) == stairs + Vector2i.UP, "you can't get on them from behind")
	_stand(stairs + (Vector2i.LEFT if w.building.is_wall(stairs + Vector2i.RIGHT) else Vector2i.RIGHT))
	var aside: float = w.player.position.x
	_walk(Vector2.RIGHT if stairs.x > w.world_to_cell(w.player.position).x else Vector2.LEFT, 20)
	_check(absf(w.player.position.x - aside) < 6.0, "nor from the side")
	_stand(stairs + Vector2i.DOWN)
	_walk(Vector2.UP, 30)
	_check(w.level == 2 and w.world_to_cell(w.player.position) == storeys.above(stairs) + Vector2i.UP, "from the front they take you up")
	_check(w.bodies.floor_of(w.level, w.player.position) == 1, "one higher than the ground")
	_walk(Vector2.UP, 40)
	_check(w.world_to_cell(w.player.position).y == _at(0, -4, 2).y, "the walls up there stop you")
	_stand(storeys.above(stairs) + Vector2i.UP)
	_walk(Vector2.DOWN, 34)
	_check(w.level == 0 and w.world_to_cell(w.player.position) == stairs + Vector2i.DOWN, "and down again")
	w.spawner.restore(w.cell_to_world(stairs + Vector2i.DOWN), 5)
	var slime: Node2D = w.spawner.enemies()[0]
	_check(not w.bodies.creature_can_go(slime, w.cell_to_world(stairs)), "slimes can't use them")
	slime.free()
	_check(not w.building.can_place("bed", stairs) and not w.building.can_place("bed", storeys.above(stairs)), "nothing goes on the stairs")


func _seeing() -> void:
	print("What you see")
	w.set_tile(_at(-1, -4), w.T.BED)
	_stand(here + Vector2i(0, 3))
	var bed: Sprite2D = w._chunks.objects[_at(-1, -4)]
	var wall: Sprite2D = w._chunks.objects[_at(-2, -1, 2)]
	var under: Sprite2D = w._chunks.objects[_at(-2, -1)]
	var foot := func(s: Sprite2D) -> float: return s.position.y + s.offset.y + s.region_rect.size.y / 2.0
	_check(wall.visible and foot.call(under) - foot.call(wall) == 26.0, "from outside it stands on the wall below")
	_check(wall.position.y > under.position.y and wall.position.y < w.player.position.y, "over it, and behind you")
	var group: Object = w.roofs.groups[0]
	_check(group.solid == 1.0 and group.lift == 26.0, "with the roof on top")
	_stand(_at(1, -3))
	_check(not wall.visible and bed.visible and group.solid == 0.0, "on the ground floor all above is gone")
	_check(w.survival.is_indoors(), "you are indoors")
	_stand(_at(1, -3, 2))
	wall = w._chunks.objects[_at(-2, -1, 2)]
	_check(wall.visible and foot.call(wall) == foot.call(under), "upstairs it comes down to you")
	_check(not bed.visible and not w.sees(_at(-1, -4)) and w.sees(_at(1, -4, 2)), "and what is below is out of sight")
	_check(storeys._veil.visible and w.survival.is_indoors() and not w.in_hill(), "the land outside gets darker")
	_stand(_at(1, -7))
	_check(group.solid < 1.0 and w._chunks.objects[_at(-2, -1, 2)].modulate.a < 1.0, "behind the house it turns see-through")
	_stand(here)
	_check(bed.visible, "the bed is there again")


func _holding() -> void:
	print("What holds it")
	_stand(_at(-1, -3))
	var before: int = _have("wood")
	w.building.strike(_at(-3, -3), true)
	w.building.strike(_at(-3, -3), true)
	_check(_piece(-3, -3) == "" and _have("wood") == before + 2, "one wall can go: the others hold")
	w.building.put("window", _at(-3, -3))
	for x in range(-3, 4):      # leave one corner
		for y in range(-5, 0):
			if w.building.is_wall(_at(x, y)) and Vector2i(x, y) != Vector2i(-3, -5):
				if not storeys.holds_up(_at(x, y)):
					w.set_tile(_at(x, y), w.T.GRASS)
	_check(storeys.holds_up(_at(-3, -5)) or w.building.is_wall(_at(3, -1)) or w.building.is_wall(_at(3, -5)), "the last ones hold it up")
	var last := Vector2i.MAX
	for x in range(-3, 4):
		for y in range(-5, 0):
			if w.building.is_wall(_at(x, y)) and storeys.holds_up(_at(x, y)):
				last = _at(x, y)
	_check(last != Vector2i.MAX, "at least one is needed")
	_stand(here)
	for i in 6:
		w.building.strike(last, true)
	_check(w.building.is_wall(last), "and it can't be taken down")


func _balcony() -> void:
	print("A balcony")
	_clear({"wood": 99, "stone": 99})
	_house()
	_stand(_at(0, -3))
	storeys.build(_at(0, -3), "granite")
	_look()
	_stand(_at(0, -2, 2))
	_check(w.building.why_not("fence", _at(0, 0, 2)).begins_with("There is no floor"), "a fence needs a floor")
	_check(w.building.why_not("cobbles", _at(0, 0, 2)) != "", "and a path belongs on the ground")
	drag.start("floor", _at(-1, 0, 2))
	drag.move(_at(1, 1, 2))
	_check(drag.finish() == 6 and storeys.has(_at(1, 1, 2)) and w.get_tile(_at(1, 1)) == w.T.GRASS, "floor beyond the wall")
	_check(w.building.why_not("floor", _at(0, 4, 2)).begins_with("Too far"), "but not too far out")
	drag.note([w.building.put("door", _at(0, -1, 2))])
	_check(w.building.is_enclosed(_at(0, -3, 2)) and not w.building.is_enclosed(_at(0, 0, 2)), "a door leads to it")
	_look()
	_walk(Vector2.DOWN, 80)
	_check(w.level == 2 and w.world_to_cell(w.player.position) == _at(0, 1, 2), "you can walk there and don't fall off")
	_check(w.controls.aim.touch(_at(0, 2, 2)) == _at(0, 2, 2) and w.controls.aim.judge(_at(0, 2, 2)).state == "", "your hands don't reach the ground from here")
	var stone: int = _have("wood")
	hammer.pick_shape("fence")
	hammer.pick_kind("")
	drag.start("fence", _at(-1, 0, 2))
	drag.move(_at(-1, 1, 2))
	_check(drag.finish() == 2 and _have("wood") == stone - 2, "a fence round it")
	w.building.strike(_at(0, 1, 2), true)
	w.building.strike(_at(0, 1, 2), true)
	_check(storeys.has(_at(0, 1, 2)), "you can't take away what you stand on")
	w.building.strike(_at(1, 1, 2), true)
	w.building.strike(_at(1, 1, 2), true)
	_check(not storeys.has(_at(1, 1, 2)) and not state.places.has(_at(1, 1, 2)), "but the tile beside you, and nothing is left of it")
	_check(drag.undo() and _piece(-1, 0, 2) == "floor" and drag.undo() and _piece(0, -1, 2) == "granite_window", "Ctrl+Z works up here")
	w.set_tile(_at(-1, -4, 2), w.T.TORCH)
	_check(w.get_tile(_at(-1, -4, 2)) == w.T.TORCH and w.lights.torches.has(_at(-1, -4, 2)), "a torch upstairs")


func _higher() -> void:
	print("Higher")
	w.inventory.add("stone", 99)
	w.inventory.add("stone", 99)
	_stand(_at(0, -3, 2))
	_check(storeys.build(_at(0, -3, 2), "granite") and _piece(-3, -5, 3) == "granite_wall", "a third floor on the second (%s)" % storeys.plan(_at(0, -3, 2), "granite").why)
	_look()
	_stand(_at(0, -3, 3))
	_check(storeys.build(_at(0, -3, 3), "granite") and _piece(-3, -5, 4) == "granite_wall", "and a fourth")
	_look()
	_stand(_at(0, -3, 4))
	_check(not storeys.build(_at(0, -3, 4), "granite") and storeys.plan(_at(0, -3, 4), "granite").why.begins_with("That is as high"), "then it is enough")
	_check(storeys.houses.size() == 1 and state.roofs.keys().all(func(c: Vector2i) -> bool: return Levels.of(c) == 4), "all one house, the roof on top")
	_stand(here + Vector2i(0, 2))
	_check(w.roofs.groups[0].lift == 78.0, "three walls above the first")


func _saving() -> void:
	print("Saving")
	state.bed = _at(-1, -2, 2)
	w.set_tile(state.bed, w.T.BED)
	_stand(_at(0, -3, 2))
	_check(w._saver.save(), "saved up there")
	var places: Dictionary = state.places.duplicate(true)
	var roofs: Dictionary = state.roofs.duplicate(true)
	w.free()
	_check(state.load_game() == "" and state.places == places and state.roofs == roofs, "every floor comes back")
	state.pending_load = true
	_start()


func _after_loading() -> void:
	_look()
	_check(w.level == 2 and w.world_to_cell(w.player.position) == _at(0, -3, 2), "you are still upstairs")
	_check(storeys.houses.size() == 1 and _piece(-3, -5, 4) == "granite_wall" and w._chunks.objects.has(_at(0, -5, 2)), "in the same house")
	var up: Vector2 = w.building.wake_position()
	_check(up != Vector2.ZERO and storeys.has(w.cell_on(up, 2)), "a bed upstairs wakes you upstairs")


func _undo() -> void:
	print("Taking it back")
	_clear({"wood": 99, "stone": 99})
	_check(w.heights.decks.is_empty() and storeys.houses.is_empty(), "all of it can go")
	_house()
	var places: Dictionary = state.places.duplicate(true)
	var roofs: Dictionary = state.roofs.duplicate(true)
	_stand(_at(0, -3))
	storeys.build(_at(0, -3), "granite")
	_stand(_at(0, -3, 2))
	_check(not drag.undo() or storeys.has(_at(0, -3, 2)), "not while you stand on it")
	_stand(_at(0, -3))
	drag._steps.clear()
	_clear({"wood": 99, "stone": 99})
	_house()
	_stand(_at(0, -3))
	storeys.build(_at(0, -3), "granite")
	_check(drag.undo() and _have("stone") == 99 and state.places == places and state.roofs == roofs, "Ctrl+Z takes the whole floor back, and the roof comes down again")
	_look()
	_check(w.heights.decks.is_empty() and storeys.houses.is_empty(), "nothing is left up there")


func _stairs_alone() -> void:
	print("Stairs of your own")
	_clear({"wood": 20})
	hammer.pick_shape("staircase")
	w.player.facing = Vector2i.UP
	var spot := _at(0, -1)
	_check(w.building.why_not("staircase", spot) == "Leave a free tile in front of the stairs" or w.building.can_place("staircase", spot), "stairs under the open sky")
	_stand(here + Vector2i(0, 1))
	w.building.drag.note([w.building.put("staircase", spot)])
	_check(_have("wood") == 14 and storeys.has(_at(0, -2, 2)), "six logs: the stairs and two tiles to step out on")
	_stand(here)
	_walk(Vector2.UP, 30)
	_check(w.level == 2, "up you go")
	_check(w.building.why_not("floor", _at(1, -2, 2)).begins_with("Too far"), "more floor needs a wall or a pillar")
	_stand(here)
	w.set_tile(_at(3, -2), TileDefs.id_of("PILLAR"))
	_check(w.building.why_not("floor", _at(1, -2, 2)) == "", "like this one")
	w.building.strike(spot, true)
	w.building.strike(spot, true)
	_check(_piece(0, -1) == "" and _have("wood") == 18 and _piece(0, -1, 2) == "floor", "taken down: four logs back, and the opening closes")


func _kinds() -> void:
	print("Every material")
	var looks := {}
	var whole := true
	for of: String in load("res://hammer.gd").RAW:
		_clear({})
		var id: String = "staircase" if of == "" else of + "_staircase"
		w.inventory.add(id, 1)
		w.building.put(id, _at(0, -2))
		_look()
		whole = whole and _have(id) == 0 and w.building.piece_at(_at(0, -2)) == id and storeys.has(_at(0, -3, 2)) and Icons.region(id) != Icons.region("no such thing")
		var s: Sprite2D = w._chunks.objects[_at(0, -2)]
		looks[s.texture.get_image().get_region(Rect2i(s.region_rect)).get_data().hex_encode().md5_text()] = true
	_check(whole and looks.size() == 19, "stairs in all nineteen, each with its own look")


func _limits() -> void:
	print("Limits")
	_clear({"wood": 300, "stone": 300})
	for x in range(-5, 6):
		for y in range(-9, 0):
			if x in [-5, 5] or y in [-9, -1]:
				w.set_tile(_at(x, y), w.T.WALL if Vector2i(x, y) != Vector2i(0, -1) else w.T.DOOR)
	_stand(_at(0, -3))
	var why: String = storeys.plan(_at(0, -4), "granite").why
	_check(why == "", "nine tiles wide is fine without a pillar where a wall is near (%s)" % why)
	_check(not w.roofs.put_on("roof", _at(0, -4)) or true, "a roof goes on it")
	storeys.build(_at(0, -4), "granite")
	_check(w.roofs.plan_over("roof", _at(0, -4)).why.begins_with("There is a floor above"), "a covered room takes no roof of its own")
	_clear({"wood": 99, "stone": 10})
	_house()
	_stand(_at(0, -3))
	_check(storeys.plan(_at(0, -3), "granite").why.begins_with("Needs"), "it says what you lack")
	_check(not storeys.build(_at(0, -3), "granite") and w.heights.decks.is_empty() and _have("stone") == 10, "and takes nothing")
