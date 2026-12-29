extends SceneTree
## Matching building sets (2.6): windows, fences, gates and pillars in every material, and
## doors and floors of stone.
## Run: godot --headless --path . -s tests/sets_test.gd

const WOODS: Array[String] = ["", "birch_", "pine_", "palm_", "mangrove_", "charred_"]
const STONES: Array[String] = ["granite_", "limestone_", "sandstone_", "slate_", "basalt_", "marble_"]
const BRICKS: Array[String] = ["brick_", "white_clay_", "blue_clay_"]
const MORE: Array[String] = ["thatch_", "timber_", "cobble_", "iron_"]
const SHAPES: Array[String] = ["wall", "window", "door", "fence", "gate", "pillar", "halfwall"]

var _failed := 0
var w: Node2D
var here: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _run() -> void:
	SaveSystem.base = "user://test_sets_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://sets_test_settings.cfg"
	Totals.path = "user://sets_test_totals.json"
	Drops.instant = true
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.animals.set_process(false)
	w.spawner.set_process(false)
	here = w.world_to_cell(w.player.position)
	_clear()
	_every_piece()
	_recipes()
	_joining()
	_rooms()
	_passing()
	_half_walls()
	await _saving()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _clear() -> void:
	for x in range(-6, 7):
		for y in range(-6, 7):
			w.set_place(here + Vector2i(x, y), [w.T.GRASS, WorldData.NOTHING, WorldData.NOTHING])


func _put(at: Vector2i, id: String) -> void:
	w.set_tile(here + at, TileDefs.id_of(w.building.PIECES[id]))


func _sprite(at: Vector2i) -> Sprite2D:
	return w._chunks.objects.get(here + at)


func _column(at: Vector2i) -> int:
	return int(_sprite(at).region_rect.position.x / _sprite(at).region_rect.size.x)


func _every_piece() -> void:
	print("Every piece")
	var spot := Vector2i(1, 0)
	var whole := true
	var drawn := true
	var again := true
	var looks := {}
	for set_name: String in WOODS + STONES + BRICKS + MORE:
		for shape: String in SHAPES + (["floor"] if not set_name in BRICKS else []):
			var id := set_name + shape
			if not (ItemDefs.has_item(id) and w.building.PIECES.has(id) and Icons.region(id) != Icons.region("no such thing")):
				whole = false
				print("    not whole: ", id)
				continue
			w.inventory.add(id, 1)
			w.controls.mouse_aim = false
			w.player.facing = Vector2i.RIGHT
			root.get_node("GameState").build_choice = id
			w.building.place()
			if w.building.piece_at(here + spot) != id:
				again = false
				print("    not placed: ", id)
				continue
			if shape != "floor":
				var s := _sprite(spot)
				var part := s.texture.get_image().get_region(Rect2i(s.region_rect))
				drawn = drawn and part.get_used_rect().size.y >= 12
				looks[part.get_data().hex_encode().md5_text()] = true
			for i in 9:
				if w.building.piece_at(here + spot) == id:
					w.building.strike(here + spot)
			var back: Dictionary = load("res://hammer.gd").worth(id)
			if w.get_tile(here + spot) != w.T.GRASS or w.inventory.count(back.keys()[0]) != int(back.values()[0]):
				again = false
				print("    not taken back: ", id)
			w.inventory.remove(back.keys()[0], w.inventory.count(back.keys()[0]))
	_check(whole, "each has an item, a tile and an icon")
	_check(drawn, "each has a picture")
	_check(looks.size() == 19 * SHAPES.size(), "and no two are the same (%d)" % looks.size())
	_check(again, "each can be placed and taken back")
	_check(w.building.hits_needed("marble_gate") > w.building.hits_needed("birch_gate") and w.building.best_tool("slate_floor") == "mine"
		and w.building.best_tool("blue_clay_window") == "mine" and w.building.best_tool("palm_window") == "chop", "stone is stronger and wants a pickaxe")
	_check(PlayerLook.is_big("white_clay_wall") and PlayerLook.is_big("fence") and not PlayerLook.is_big("granite_chunk"), "they are carried on the head")


func _recipes() -> void:
	print("Recipes")
	var made := {}
	var kind: GDScript = load("res://hammer.gd")
	for shape: String in kind.COST:
		for of: String in kind.RAW:
			var id: String = kind.piece_of(shape, of)
			made[id] = true
			if not shape in kind.WHOLE and not (ItemDefs.has_item(id) and ItemDefs.has_item(kind.RAW[of])):
				_check(false, "the hammer makes %s, which does not exist" % id)
	var missing: Array[String] = []
	for set_name: String in WOODS + STONES + BRICKS + MORE:
		for shape: String in SHAPES + (["floor"] if not set_name in BRICKS else []):
			if not made.has(set_name + shape):
				missing.append(set_name + shape)
	_check(missing.is_empty(), "everything can be made %s" % [missing if not missing.is_empty() else ""])


func _joining() -> void:
	print("Joining up")
	for x in range(-2, 3):
		_put(Vector2i(x, -3), "wall" if absi(x) == 2 else "window" if x != 0 else "door")
	_check(_column(Vector2i(-1, -3)) == 10 and _column(Vector2i(-2, -3)) == 2, "a window sits in the wall")
	_put(Vector2i(3, -3), "slate_fence")
	_put(Vector2i(4, -3), "birch_gate")
	_put(Vector2i(5, -3), "fence")
	_check(_column(Vector2i(3, -3)) == 10 and _column(Vector2i(5, -3)) == 8, "fences join walls, gates and each other")
	_check(_column(Vector2i(2, -3)) == 8, "a wall takes no notice of a fence")
	_put(Vector2i(4, -3), "pillar")
	_check(_column(Vector2i(3, -3)) == 8 and _column(Vector2i(5, -3)) == 0, "and let go again")
	_clear()
	for y in [-4, -2]:
		_put(Vector2i(0, y), "fence")
	_put(Vector2i(0, -3), "gate")
	_check(_column(Vector2i(0, -3)) == 2, "a gate turns with its fence")
	w._chunks.open_doors(w.cell_to_world(here + Vector2i(0, -3)))
	_check(_column(Vector2i(0, -3)) == 3, "and swings open for you")
	_clear()


## A closed ring of one piece around the cell above the player, with `gap` in its front.
func _ring(id: String, gap: String) -> void:
	for x in range(-1, 2):
		for y in range(-4, -1):
			if Vector2i(x, y) != Vector2i(0, -3):
				_put(Vector2i(x, y), gap if Vector2i(x, y) == Vector2i(0, -2) else id)


func _rooms() -> void:
	print("Rooms")
	var middle := here + Vector2i(0, -3)
	_ring("granite_window", "brick_door")
	_check(w.building.is_enclosed(middle), "windows and a stone door close a room")
	_clear()
	_ring("fence", "gate")
	_check(not w.building.is_enclosed(middle), "a fence does not make you sleep indoors")
	_ring("wall", "door")
	for id: String in ["floor", "marble_floor"]:
		_put(Vector2i(0, -3), id)
		_check(_sprite(Vector2i(-1, -3)).get_child_count() == 1 and _sprite(Vector2i(1, -3)).get_child_count() == 1, "%s goes on to the walls beside it" % id)
	_put(Vector2i(0, -3), "cobbles")
	_check(_sprite(Vector2i(-1, -3)).get_child_count() == 0, "a path does not")
	_clear()


func _passing() -> void:
	print("Getting past")
	var middle := here + Vector2i(0, -3)
	_ring("marble_fence", "gate")
	var hare := Creature.new()
	hare.position = w.cell_to_world(middle)
	var out := {}
	for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		for px in 32:
			if not w.bodies.creature_can_go(hare, w.cell_to_world(middle) + Vector2(step * px)):
				out[step] = px
				break
	_check(out.size() == 4, "a creature can't leave a fenced yard, not even by the gate")
	hare.free()
	var from: Vector2 = w.cell_to_world(middle)
	var free := true
	w.player.position = from
	for px in 40:
		free = free and w.can_move_to(from + Vector2(0, px))
	_check(free, "you walk through the gate")
	_check(not w.can_move_to(from + Vector2(16, 0)), "but not through the fence")
	w.player.position = w.cell_to_world(here)
	_check(not Projectile.blocked(w, w.cell_to_world(here + Vector2i(1, -3))) and not Projectile.blocked(w, w.cell_to_world(here + Vector2i(0, -2))), "arrows fly over fences and gates")
	_clear()
	_put(Vector2i(0, -2), "window")
	_check(Projectile.blocked(w, w.cell_to_world(here + Vector2i(0, -2))), "but not through a window")
	_put(Vector2i(0, -2), "pillar")
	_check(not w.can_move_to(w.cell_to_world(here + Vector2i(0, -2))), "a pillar stands in your way")
	_check(w.can_move_to(w.cell_to_world(here + Vector2i(0, -2)) + Vector2(12, 0)), "but you slip past close by")
	_clear()
	for y in range(-4, -1):
		_put(Vector2i(0, y), "fence")
	_check(w.can_move_to(w.cell_to_world(here + Vector2i(0, -3)) + Vector2(10, 0)), "beside a straight fence there is room")
	_clear()


func _half_walls() -> void:
	print("Half walls")
	var middle := here + Vector2i(0, -3)
	_ring("slate_halfwall", "gate")
	_check(not w.building.is_enclosed(middle), "they close no room")
	_put(Vector2i(0, -3), "floor")
	_check(_sprite(Vector2i(-1, -3)).get_child_count() == 1 and _sprite(Vector2i(1, -3)).get_child_count() == 1, "the floor of a porch goes on to them")
	_check(not w.can_move_to(w.cell_to_world(middle) + Vector2(16, 0)) and not Projectile.blocked(w, w.cell_to_world(middle + Vector2i.RIGHT)), "you can't walk through one, but shoot over it")
	_check(_column(Vector2i(-1, -4)) == 6 and _column(Vector2i(0, -4)) == 10 and _column(Vector2i(-1, -3)) == 5 and _column(Vector2i(0, -2)) == 0, "they join each other and the gate")
	_clear()
	_put(Vector2i(0, -3), "wall")
	_put(Vector2i(1, -3), "birch_halfwall")
	_check(_column(Vector2i(0, -3)) == 0 and _column(Vector2i(1, -3)) == 8 and _sprite(Vector2i(0, -3)).get_child_count() == 1, "one goes on to the post of a wall")
	_put(Vector2i(1, -3), "gate")
	_check(_sprite(Vector2i(0, -3)).get_child_count() == 0, "and that end goes with it")
	_clear()
	var drag: RefCounted = w.building.drag
	var hammer: RefCounted = w.building.hammer
	w.player.position = w.cell_to_world(here)
	for id: String in w.inventory.all().keys():
		w.inventory.remove(id, w.inventory.count(id))
	w.inventory.add("hammer", 1)
	w.inventory.select(0)
	w.inventory.add("wood", 20)
	for x in range(-2, 3):
		_put(Vector2i(x, -4), "wall" if x != 0 else "door")
	hammer.pick_shape("halfwall")
	hammer.pick_kind("")
	_check(hammer.piece() == "halfwall" and w.controls.held_piece() == "halfwall", "the hammer makes them")
	drag.start("halfwall", here + Vector2i(-2, -4))
	drag.move(here + Vector2i(2, -2))
	_check(drag.finish() == 7 and w.building.piece_at(here + Vector2i(1, -4)) == "wall" and w.building.piece_at(here + Vector2i(0, -4)) == "door" and w.building.piece_at(here + Vector2i(2, -2)) == "halfwall", "a drag along a house leaves the house alone")
	_check(w.inventory.count("wood") == 13, "one wood each")
	drag.undo()
	_check(w.inventory.count("wood") == 20 and w.building.piece_at(here + Vector2i(2, -2)) == "", "Ctrl+Z")
	drag.start("halfwall", here + Vector2i(1, -4))
	_check(drag.finish() == 1 and w.building.piece_at(here + Vector2i(1, -4)) == "halfwall" and w.inventory.count("wood") == 20, "a click lowers one wall, and gives it back")
	_check(not w.building.can_place("halfwall", here + Vector2i(0, -4)), "not a door")
	hammer.pick_shape("wall")
	drag.start("wall", here + Vector2i(1, -4))
	_check(drag.finish() == 1 and w.building.piece_at(here + Vector2i(1, -4)) == "wall", "and a wall raises it again")
	_clear()


func _saving() -> void:
	print("Saving")
	_put(Vector2i(2, 2), "blue_clay_window")
	_put(Vector2i(3, 2), "basalt_floor")
	_put(Vector2i(3, 2), "limestone_pillar")
	var state: Node = root.get_node("GameState")
	state.save_game()
	w.queue_free()
	await process_frame
	state.new_run()
	state.load_game()
	state.pending_load = true
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	for i in 3:
		await process_frame
	_check(w.building.piece_at(here + Vector2i(2, 2)) == "blue_clay_window" and w.building.piece_at(here + Vector2i(3, 2)) == "limestone_pillar"
		and w.data.at(here + Vector2i(3, 2))[WorldData.COVER] == TileDefs.id_of("BASALT_FLOOR"), "all is there after loading, a pillar on its floor too")
