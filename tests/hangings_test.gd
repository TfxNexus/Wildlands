extends SceneTree
## Things on walls (2.6, D-110): torches, banners, shelves and trophies. Where they fit, taking
## down, other looks, light, rooms, what falls when the wall goes, undo and saving.
## Run: godot --headless --path . -s tests/hangings_test.gd

var _failed := 0
var w: Node2D
var state: Node
var hang: RefCounted
var hammer: RefCounted
var here: Vector2i


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _run() -> void:
	SaveSystem.base = "user://test_hangings_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://hangings_test_settings.cfg"
	Totals.path = "user://hangings_test_totals.json"
	Drops.instant = true
	state = root.get_node("GameState")
	await _start()
	here = w.world_to_cell(w.player.position)
	_room()
	_where()
	_each()
	_looks()
	_mouse()
	_falling()
	_light_and_rooms()
	_trophies()
	await _saving()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _start() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.animals.set_process(false)
	w.spawner.set_process(false)
	w.creative.clear_enemies()
	w.set_process(false)
	w.survival.set_process(false)
	w.controls.mouse_aim = false
	hammer = w.building.hammer
	hang = w.hangings


func _at(x: int, y: int) -> Vector2i:
	return here + Vector2i(x, y)


## A room of 7 x 5 round you with its walls outside that, and a door in the front. Nothing in your bag.
func _room() -> void:
	state.hung.clear()
	w.change_together(func() -> void:
		for x in range(-8, 9):
			for y in range(-8, 9):
				w.set_place(_at(x, y), [w.T.GRASS, WorldData.NOTHING, WorldData.NOTHING])
		for x in range(-4, 5):
			for y in range(-3, 4):
				if absi(x) == 4 or absi(y) == 3:
					w.set_tile(_at(x, y), w.T.DOOR if Vector2i(x, y) == Vector2i(0, 3) else w.T.WALL)
		w.set_tile(_at(3, -3), TileDefs.id_of("WINDOW")))
	hang.update()
	for id: String in w.inventory.all().keys():
		w.inventory.remove(id, w.inventory.count(id))
	w.building.drag._steps.clear()
	w.controls.mouse_aim = false
	hang.next_look = 0
	_stand(0, -2)


func _stand(x: int, y: int) -> void:
	w.player.position = w.cell_to_world(_at(x, y))
	w.player.facing = Vector2i.UP


func _key(action: String) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = Keybinds.key_of(action) as Key
	event.pressed = true
	w.controls._unhandled_input(event)


func _picture(x: int, y: int) -> Sprite2D:
	return w._chunks.objects[_at(x, y)].get_node_or_null("Hung")


func _where() -> void:
	print("Where it fits")
	_check(hang.has_front(_at(0, -3)) and hang.has_front(_at(-2, 3)), "the back wall and the front wall")
	_check(not hang.has_front(_at(-4, -3)) and not hang.has_front(_at(-4, 0)), "not corners and side walls")
	_check(not hang.has_front(_at(3, -3)) and not hang.has_front(_at(0, 3)) and not hang.has_front(_at(0, 0)), "not windows, doors or floor")
	_check(hang.aimed() == _at(0, -3), "you face one")
	w.player.facing = Vector2i.LEFT
	_check(hang.aimed() == hang.NONE, "not beside you")
	_stand(-2, 2)
	w.player.facing = Vector2i.DOWN
	_check(hang.aimed() == hang.NONE, "not from behind")
	w.inventory.add("banner", 1)
	w.inventory.select(0)
	w.controls.secondary()
	_check(state.hung.is_empty() and w.hud._toast.text.begins_with("Point at the front"), "and it says so")


func _each() -> void:
	print("Everything that hangs")
	var ids: Array[String] = ["torch", "banner"]
	ids.assign(ids + hammer.WOODS.map(func(of: String) -> String: return hammer.piece_of("shelf", of)) + hang.TROPHIES)
	var wrong := []
	var looks := {}
	for id in ids:
		_room()
		var price: Dictionary = {id: 1}
		if id.ends_with("shelf"):
			price = hammer.worth(id)
			w.inventory.add("hammer", 1)
			hammer.pick_shape("shelf")
			hammer.pick_kind(hammer.parts(id)[1])
		w.inventory.add(price.keys()[0], price.values()[0])
		w.inventory.select(0)
		w.controls.secondary()
		if hang.at(_at(0, -3)) != id or w.inventory.count(price.keys()[0]) != 0 or not ItemDefs.has_item(id) or _picture(0, -3) == null:
			wrong.append(id)
			continue
		var s := _picture(0, -3)
		looks[s.texture.get_image().get_region(Rect2i(s.region_rect)).get_data().hex_encode().md5_text()] = true
		w.controls.primary()
		if hang.at(_at(0, -3)) != "" or w.inventory.count(price.keys()[0]) != price.values()[0] or w.get_tile(_at(0, -3)) != w.T.WALL or _picture(0, -3) != null:
			wrong.append("back: " + id)
	_check(wrong.is_empty() and ids.size() == 22, "22 things go up and come down in one swing, the wall stays %s" % str(wrong))
	_check(looks.size() == 22, "each with a picture of its own")
	_check(Crafting.recipes().any(func(r: Dictionary) -> bool: return r["id"] == "banner"), "banners are crafted")


func _looks() -> void:
	print("Other looks")
	_room()
	w.inventory.add("banner", 3)
	w.inventory.select(0)
	_key("restart")
	w.controls.secondary()
	_check(state.hung[_at(0, -3)] == ["banner", 1], "R before: a blue one")
	_key("restart")
	_check(state.hung[_at(0, -3)] == ["banner", 2] and int(_picture(0, -3).region_rect.position.x) == 48, "R on the wall: green")
	w.controls.secondary()
	_check(state.hung[_at(0, -3)] == ["banner", 3] and w.inventory.count("banner") == 2, "right click again too, for nothing")
	_stand(1, -2)
	w.controls.secondary()
	_check(state.hung[_at(1, -3)] == ["banner", 3], "the next one is the same colour")
	w.inventory.add("wolf_trophy", 1)
	hang.put_on("wolf_trophy", _at(1, -3))
	_check(hang.at(_at(1, -3)) == "wolf_trophy" and w.inventory.count("banner") == 2, "something else takes its place, and you get it back")
	_check(w.building.drag.undo() and state.hung[_at(1, -3)] == ["banner", 3] and w.inventory.count("banner") == 1 and w.inventory.count("wolf_trophy") == 1, "undo")
	_check(w.building.drag.undo() and not state.hung.has(_at(1, -3)) and w.inventory.count("banner") == 2, "and once more")


func _mouse() -> void:
	print("With the mouse")
	_room()
	var aim: RefCounted = w.controls.aim
	var middle: Vector2 = w.cell_to_world(_at(1, -3))
	for spot: Array in [[Vector2(0, 5), true], [Vector2(0, -15), true], [Vector2(0, -25), false], [Vector2(0, 12), false]]:
		aim.pointer = middle + spot[0]
		_check((hang.aimed() == _at(1, -3)) == spot[1], "%d px from the middle of the wall: %s" % [spot[0].y, "yes" if spot[1] else "no"])
	aim.pointer = null


func _falling() -> void:
	print("When the wall goes")
	_room()
	w.inventory.add("banner", 1)
	hang.put_on("banner", _at(0, -3))
	w.set_tile(_at(0, -3), TileDefs.id_of("BIRCH_WALL"))
	hang.update()
	_check(hang.at(_at(0, -3)) == "banner" and _picture(0, -3) != null, "another kind of wall holds it")
	w.set_tile(_at(0, -2), w.T.WALL)
	hang.update()
	_check(hang.at(_at(0, -3)) == "" and w.inventory.count("banner") == 1, "a wall in front of it does not")
	w.set_tile(_at(0, -2), w.T.GRASS)
	hang.put_on("banner", _at(0, -3))
	w.set_tile(_at(0, -3), w.T.GRASS)
	hang.update()
	_check(state.hung.is_empty() and w.inventory.count("banner") == 1, "without a wall it falls into your bag")


func _light_and_rooms() -> void:
	print("Light and rooms")
	_room()
	w.inventory.add("torch", 2)
	w.inventory.select(0)
	w.controls.secondary()
	_check(hang.at(_at(0, -3)) == "torch" and w.lights.torches.has(_at(0, -3)), "a torch on the wall shines")
	w.set_tile(_at(-3, 2), w.T.BED)
	_check(w.rooms.look(here).kinds == (["bedroom"] as Array[String]), "and lights a bedroom")
	w.set_tile(_at(0, -3), TileDefs.id_of("PINE_WALL"))
	hang.update()
	_check(w.lights.torches.has(_at(0, -3)), "also in a new wall")
	w.controls.primary()
	_check(not w.lights.torches.has(_at(0, -3)) and w.rooms.look(here).kinds.is_empty(), "taken down it is dark")
	w.player.facing = Vector2i.RIGHT
	w.controls.secondary()
	_check(w.get_tile(_at(1, -2)) == w.T.TORCH, "on the floor it still stands")
	hang.put("banner", _at(-1, 3))
	_check(hang.count_in(w.building.room(here), "banner") == 0, "a banner outside is not in the room")


func _trophies() -> void:
	print("Trophies")
	var tables: Dictionary = ItemDefs.load_json("res://data/drops.json")["tables"]
	for id: String in hang.TROPHIES:
		var row: Array = tables[id.trim_suffix("_trophy")].filter(func(r: Dictionary) -> bool: return r["item"] == id)
		_check(row.size() == 1 and float(row[0]["chance"]) == (1.0 if id not in ["rabbit_trophy", "goat_trophy", "boar_trophy", "wolf_trophy", "shark_trophy"] else 0.1), id)


func _saving() -> void:
	print("Saving")
	_room()
	Crafting.costless = true
	hang.put("torch", _at(0, -3))
	hang.next_look = 3
	hang.put("pine_shelf", _at(1, -3))
	Crafting.costless = false
	_check(w._saver.save() and SaveSystem.read()["data"]["hung"].size() == 2, "saved")
	w.queue_free()
	await process_frame
	state.new_run()
	_check(state.hung.is_empty(), "a new run has bare walls")
	state.load_game()
	await _start()
	_check(state.hung == {_at(0, -3): ["torch", 0], _at(1, -3): ["pine_shelf", 3]}, "all there again")
	_check(_picture(1, -3) != null and w.lights.torches.has(_at(0, -3)), "to be seen, and burning")
