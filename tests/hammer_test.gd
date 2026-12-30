extends SceneTree
## Building with a hammer (2.6, D-062): shapes and materials, the price, a whole house from one
## drag, taking it back, the bar, and walls that drop while you are inside (D-105).
## Run: godot --headless --path . -s tests/hammer_test.gd

var _failed := 0
var w: Node2D
var state: Node
var kind: GDScript    # Hammer
var hammer: RefCounted
var drag: RefCounted
var here: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _run() -> void:
	SaveSystem.base = "user://test_hammer_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://hammer_test_settings.cfg"
	Totals.path = "user://hammer_test_totals.json"
	Drops.instant = true
	load("res://homes.gd").enabled = false   # these count every roof there is
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.animals.set_process(false)
	w.spawner.set_process(false)
	w.creative.clear_enemies()
	state = root.get_node("GameState")
	kind = load("res://hammer.gd")
	hammer = w.building.hammer
	drag = w.building.drag
	here = w.world_to_cell(w.player.position)
	w.controls.mouse_aim = false
	_prices()
	_picking()
	_last_sets()
	_placing()
	_house()
	_too_much()
	await _low_walls()
	await _bar()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _clear(items: Dictionary) -> void:
	w.roofs.clear(_area())
	for cell in _area():
		w.set_place(cell, [w.T.GRASS, WorldData.NOTHING, WorldData.NOTHING])
	for id: String in w.inventory.all().keys():
		w.inventory.remove(id, _have(id))
	w.inventory.add("hammer", 1)
	w.inventory.select(0)
	for id: String in items:
		w.inventory.add(id, items[id])
	drag.cancel()
	drag._steps.clear()
	hammer._chosen = false
	w.player.position = w.cell_to_world(here)
	w.player.facing = Vector2i.UP


func _area() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(-10, 11):
		for y in range(-10, 11):
			out.append(here + Vector2i(x, y))
	return out


func _have(id: String) -> int:
	return w.inventory.count(id)


func _at(x: int, y: int) -> String:
	return w.building.piece_at(here + Vector2i(x, y))


func _pull(a: Vector2i, b: Vector2i) -> int:
	if not drag.start(w.controls.held_piece(), here + a):
		return -1
	drag.move(here + b)
	return drag.finish()


func _prices() -> void:
	print("Prices")
	_check(kind.parts("white_clay_wall") == (["wall", "white_clay"] as Array[String]) and kind.parts("bed").is_empty()
		and kind.parts("stairs").is_empty() and kind.parts("granite_floor") == (["floor", "granite"] as Array[String]), "it knows its own pieces")
	_check(kind.worth("birch_door", 2) == {"birch_log": 6} and kind.worth("ladder") == {"ladder": 1}, "a door is three logs, a ladder is a ladder")
	_check(kind.piece_of("floor", "brick") == "bricks" and kind.piece_of("wall", "") == "wall", "a brick floor is laid from bricks, oak has no name")
	var recipes: Array = Crafting.recipes()
	_check(recipes.any(func(r: Dictionary) -> bool: return r["id"] == "hammer") and not recipes.any(func(r: Dictionary) -> bool:
		return not kind.parts(Crafting.output_id(r)).is_empty()), "you craft the hammer, not the pieces")


func _picking() -> void:
	print("Picking")
	_clear({"wood": 5, "birch_log": 9, "stone": 2})
	_check(hammer.is_held() and hammer.kind() == "birch", "it begins with what you have most of")
	_check(hammer.kinds() == (["", "birch", "granite"] as Array[String]), "only what you carry is offered")
	hammer.pick_shape("wall")
	hammer.next_kind()
	_check(hammer.kind() == "granite" and hammer.piece() == "granite_wall", "the next material")
	hammer.next_shape()
	_check(hammer.piece() == "granite_halfwall", "the next shape")
	hammer.next_shape()
	w.inventory.remove("stone", 2)
	_check(hammer.kind() == "birch", "out of stone: back to what you have")
	Crafting.costless = true
	_check(hammer.kinds().size() == 19 and hammer.stock("marble_wall") > 1000, "creative has all nineteen")
	Crafting.costless = false


## Thatch, timber frame, cobble and iron (D-115).
func _last_sets() -> void:
	print("The last four sets")
	_clear({"wood": 20, "fiber": 90, "iron_ingot": 60})
	_check(hammer.kind() == "", "fiber and iron are not used up unasked")
	_check(not "timber" in hammer.kinds() and "thatch" in hammer.kinds(), "no timber frame without clay")
	w.inventory.add("clay_block", 3)
	hammer.pick_shape("wall")
	hammer.pick_kind("timber")
	_check(hammer.kind() == "timber" and hammer.stock("timber_wall") == 3 and hammer.stock("timber_door") == 3, "wood and clay: as many as the clay allows")
	_check(kind.worth("timber_door", 2) == {"wood": 6, "clay_block": 2}, "a door takes 3 wood and 1 clay")
	_check(drag.start("timber_wall", here + Vector2i(-2, -3)), "drag")
	drag.move(here + Vector2i(2, -3))
	_check(drag.finish() == 3 and w.inventory.count("wood") == 17 and w.inventory.count("clay_block") == 0, "both are paid")
	_check(drag.undo() and w.inventory.count("wood") == 20 and w.inventory.count("clay_block") == 3, "both come back")
	var price: Dictionary = kind.house_price(Rect2i(0, 0, 7, 5), "timber")
	_check(price["wood"] == 59 and price["clay_block"] == 50, "a whole house (%s)" % price)
	_check(hammer.short_of("timber_wall") == "You need 1 oak log and 1 red clay", hammer.short_of("timber_wall"))
	_check(w.building.best_tool("iron_wall") == "mine" and w.building.best_tool("thatch_wall") == "chop" and w.roofs.best_tool("timber_roof") == "chop" and w.roofs.best_tool("iron_roof") == "mine", "iron and cobble are hard, thatch and timber are not")
	for id: String in ["thatch_wall", "timber_window", "cobble_wall", "iron_wall"]:
		w.set_tile(here + Vector2i(0, -3), TileDefs.id_of(w.building.PIECES[id]))
		_check(w.siege.is_weak(here + Vector2i(0, -3)) == (id.begins_with("t")), "slimes %s through %s" % ["get" if id.begins_with("t") else "don't get", id])
	_clear({})


func _placing() -> void:
	print("Placing")
	_clear({"wood": 10})
	hammer.pick_shape("door")
	w.controls.secondary()
	_check(_at(0, -1) == "door" and _have("wood") == 7, "a right click, three logs")
	w.controls.primary()
	w.controls.primary()
	_check(_at(0, -1) == "" and _have("wood") == 10, "two swings with the hammer take it down, and all of it comes back")
	hammer.pick_shape("wall")
	_check(_pull(Vector2i(-4, -3), Vector2i(4, -3)) == 9 and _have("wood") == 1, "a line of nine walls")
	_check(_pull(Vector2i(-4, -5), Vector2i(4, -5)) == 1 and _have("wood") == 0, "one more, then you run out")
	_check(drag.undo() and drag.undo() and _have("wood") == 10, "Ctrl+Z gives the logs back")
	hammer.pick_shape("roof")
	w.controls.secondary()
	_check(state.roofs.is_empty() and _have("wood") == 10, "no roof without a room")
	w.inventory.add("wall", 2)
	hammer.pick_shape("wall")
	_pull(Vector2i(-1, -3), Vector2i(1, -3))
	_check(_have("wall") == 0 and _have("wood") == 9, "walls from before the hammer are used up first")
	_clear({"wood": 2})
	hammer.pick_shape("door")
	w.controls.secondary()
	_check(_at(0, -1) == "" and _have("wood") == 2, "two logs are no door")
	_clear({"bricks": 9})
	hammer.pick_shape("floor")
	_check(_pull(Vector2i(-1, -4), Vector2i(1, -2)) == 9 and w.cover_at(here + Vector2i(0, -3)) == TileDefs.id_of("BRICKS") and _have("bricks") == 0, "a brick floor")


func _house() -> void:
	print("A whole house")
	_clear({"stone": 99})
	hammer.pick_shape("house")
	var box: Rect2i = kind.house_box(here + Vector2i(0, -1), here + Vector2i(0, -1))
	var price: int = kind.house_price(box, "granite")["stone"]
	_check(drag.house_box() == box and drag.house_problem() == "", "it stands ready in front of you")
	w.controls.begin_drag(here)
	drag.finish()
	_check(_at(0, -1) == "granite_door" and _at(-3, -1) == "granite_wall" and _at(3, -5) == "granite_wall" and _at(0, -3) == "granite_floor", "one click: walls, floor and a door before you")
	_check(_at(-2, -1) == "granite_window" and _at(2, -1) == "granite_window", "with a window on either side of the door")
	_check(w.roofs.covers(here + Vector2i(0, -3)) and w.building.is_enclosed(here + Vector2i(0, -3)), "a closed room with a roof")
	_check(99 - _have("stone") == price, "for the price it said (%d)" % price)
	_check(drag.undo() and _have("stone") == 99 and state.roofs.is_empty() and _at(0, -1) == "" and w.get_tile(here + Vector2i(0, -3)) == w.T.GRASS, "one Ctrl+Z takes all of it back")
	w.inventory.add("stone", 60)
	_check(_pull(Vector2i(-4, -8), Vector2i(4, -2)) > 0 and _at(0, -2) == "granite_door" and _at(4, -8) == "granite_wall", "or drag it as big as you like")
	for wide in range(4, 11):
		for deep in range(4, 9):
			var plan: Dictionary = kind.house(Rect2i(0, 0, wide, deep), "")
			if plan.values().count("door") != 1 or plan.size() != wide * deep or plan[Vector2i.ZERO] != "wall" or plan[Vector2i(wide - 1, deep - 1)] != "wall":
				_check(false, "a house of %d x %d has one door and four corners" % [wide, deep])
	_check(true, "every size has one door and four corners")


func _too_much() -> void:
	print("What stops a house")
	_clear({"stone": 20})
	hammer.pick_shape("house")
	_check(drag.house_problem().begins_with("Needs"), "too little stone (%s)" % drag.house_problem())
	_check(_pull(Vector2i(-4, -8), Vector2i(4, -2)) == 0 and _have("stone") == 20 and _at(4, -8) == "", "then nothing is built")
	_clear({"stone": 99})
	_check(_pull(Vector2i(0, -3), Vector2i(1, -2)) == 0, "too small")
	w.set_place(here + Vector2i(1, -3), [w.T.WATER, WorldData.NOTHING, WorldData.NOTHING])
	drag._house_for = []
	_check(drag.house_problem() == "Not on water", "not in the water")
	w.set_place(here + Vector2i(1, -3), [w.T.FOREST, WorldData.NOTHING, WorldData.NOTHING])
	drag._house_for = []
	_check(drag.house_problem().begins_with("Clear"), "a tree has to go first")
	_check(w.building.why_not("wall", here) == "You stand in the way", "and you say so when you are in the way")


func _low_walls() -> void:
	print("Walls that drop")
	_clear({"wood": 99})
	hammer.pick_shape("house")
	_pull(Vector2i(-3, -6), Vector2i(3, -2))
	await process_frame
	var front: Sprite2D = w._chunks.objects[here + Vector2i(-1, -2)]
	_check(front.region_rect.size.y > 30.0, "walls are taller than you")
	w.player.position = w.cell_to_world(here + Vector2i(0, -4))
	await process_frame
	front = w._chunks.objects[here + Vector2i(-1, -2)]
	_check(front.region_rect.size.y < 30.0, "the front wall drops while you are inside")
	_check(w._chunks.objects[here + Vector2i(-1, -6)].region_rect.size.y > 30.0 and w._chunks.objects[here + Vector2i(-3, -2)].region_rect.size.y > 30.0, "the back wall and the corners stay")
	w.player.position = w.cell_to_world(here + Vector2i(0, -2))
	await process_frame
	_check(w._chunks.objects[here + Vector2i(-1, -2)].region_rect.size.y < 30.0, "also in the doorway")
	w.player.position = w.cell_to_world(here)
	await process_frame
	_check(w._chunks.objects[here + Vector2i(-1, -2)].region_rect.size.y > 30.0, "outside it stands again")


func _bar() -> void:
	print("The bar")
	_clear({"wood": 5, "birch_log": 3})
	await process_frame
	await process_frame
	var bar: Control = null
	for child in w.hud._messages.get_children():
		if child.get_script() == load("res://hammer_bar.gd"):
			bar = child
	_check(bar != null and bar.visible, "it shows while you hold the hammer")
	bar._shapes["window"].pressed.emit()
	bar._kinds["birch"].pressed.emit()
	bar.refresh()
	_check(hammer.piece() == "birch_window" and "2 birch log" in bar._title.text, "click a shape and a material (%s)" % bar._title.text)
	_check(bar._kinds["birch"].visible and not bar._kinds["marble"].visible, "with only what you carry")
	_check(bar.size.x < 480.0, "it fits the smallest view (%d)" % bar.size.x)
	w.inventory.select(5)
	await process_frame
	_check(not bar.visible, "and goes away with it")
