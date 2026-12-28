extends SceneTree
## The layered character: every part and colour works, both people can be chosen, and the
## choice is saved.
## godot --headless --path . -s tests/character_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://character_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://character_test_settings.cfg"
	Totals.path = "user://character_test_totals.json"
	root.size = Vector2i(1440, 810)
	var state = root.get_node("GameState")

	print("Parts")
	var people := CharacterArt.people()
	_check(people.size() >= 2, "there are at least two people to play")
	for person: Dictionary in people:
		_check(CharacterArt.repaired(person["look"]) == person["look"], "%s is made of parts that exist" % person["name"])
	var man := CharacterArt.look_of("man")
	var plain := CharacterArt.build(man, {}).get_data()
	_check(plain != CharacterArt.build(CharacterArt.look_of("woman"), {}).get_data(), "they look different")
	var poses := CharacterArt.poses()
	var columns := CharacterArt.size().x / CharacterArt.CELL
	var last: Array = poses["poses"]["fall"]
	_check(columns == last[0] + last[1] and CharacterArt.size().y == 3 * CharacterArt.CELL, "the sheet holds every pose")
	for way: String in CharacterArt.DIRS:
		_check(poses["head"][way].size() == columns and poses["hand"][way].size() == columns, "head and hand are known in every pose, %s" % way)
	var colors: Dictionary = CharacterArt._info()["colors"]
	var same := PackedStringArray()
	for part: String in colors:
		for name: String in colors[part]:
			var other := man.duplicate()
			other[part] = name
			if name != man[part] and CharacterArt.build(other, {}).get_data() == plain:
				same.append("%s %s" % [part, name])
	_check(same.is_empty(), "every colour changes the picture %s" % ", ".join(same))
	for id: String in CharacterArt._info()["worn"]:
		if ItemDefs.slot(id) == "" or CharacterArt.build(man, {ItemDefs.slot(id): id}).get_data() == plain:
			same.append(id)
	_check(same.is_empty(), "and so does everything you can wear %s" % ", ".join(same))
	for id: String in ItemDefs.order():
		if ItemDefs.tool_kind(id) in ["chop", "mine"]:
			_check(CharacterArt.material_of(id) >= 0, "%s has its own picture in the hand" % id)

	var held: Image = load(PlayerLook.HELD_PATH).get_image()
	var bare := PackedStringArray()
	for id: String in ItemDefs.order():
		if held.get_region(Rect2i(PlayerLook.held_region(id))).is_invisible():
			bare.append(id)
	_check(bare.is_empty(), "every item has a picture for the hand %s" % ", ".join(bare))

	print("Mending")
	_check(CharacterArt.repaired({}) == man, "no look at all gives the first character")
	var odd := CharacterArt.repaired({"skin": "dark", "hair": "no such hair", "eyes": 7})
	_check(odd["skin"] == "dark" and odd["hair"] == man["hair"] and odd["eyes"] == man["eyes"], "unknown parts are replaced, the rest kept")

	print("Choosing")
	var title = load("res://title.tscn").instantiate()
	root.add_child(title)
	await process_frame
	title._choose_slot(1)
	title._person_button.pressed.emit()
	_check(title._person == 1, "the button steps to the next character")
	title._people[0].pressed.emit()
	_check(title._person == 0, "clicking a picture picks it")
	title.free()
	state.setup_look = CharacterArt.look_of("woman")
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await process_frame
	await process_frame
	_check(state.look == CharacterArt.look_of("woman"), "a new run starts as who you chose")
	_check(w.player._look.picture.get_data() == CharacterArt.build(state.look, {}).get_data(), "and that is who you see")
	w._saver.save()
	state.look = {}
	_check(state.load_game() == "" and state.look == CharacterArt.look_of("woman"), "it is saved with the game")

	print("Holding")
	var hand: PlayerLook = w.player._look
	hand.hold("shovel", "idle", "down", 0, false)
	_check(hand.position == PlayerLook.hand("down", 0) and hand.flip_h and hand._fist.visible, "facing you, in the right hand and pointing away from the body")
	hand.hold("shovel", "idle", "side", 0, true)
	_check(hand.position.x < 0.0 and hand.flip_h and hand.scale == Vector2.ONE, "mirrored to the left, at its drawn size")
	hand.hold("shovel", "punch", "side", int(poses["poses"]["punch"][0]) + 1, false)
	_check(hand.visible and hand.flip_v, "and it comes down in a swing")

	print("Poses")
	for pose: String in ["chop", "mine", "punch"]:
		_check(Player.pose_frame(pose, 0.0, 4) == 0 and Player.pose_frame(pose, 1.0, 4) == 3, "%s goes from first to last picture" % pose)
	w.player.facing = Vector2i.UP
	w.player.act("chop", 0.3)
	_check(str(w.player._sprite.animation) == "chop_up" and w.player.is_swinging(), "chopping away from you")
	w.player._physics_process(1.0)
	_check(not w.player.is_swinging(), "and done")
	w.player.set_dead()
	_check(str(w.player._sprite.animation) == "fall_side", "dying has a pose")

	w.free()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
