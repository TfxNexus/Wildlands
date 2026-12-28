extends SceneTree
## Chips, leaves, sparks and the camera shake (1.7).
##   godot --headless --path . -s tests/impact_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Drops.instant = true
	SaveSystem.base = "user://impact_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://impact_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)  # a saved "shake off" must not carry over
	Totals.path = "user://impact_test_totals.json"
	var w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	await process_frame
	w.spawner.despawn_all()

	var cell: Vector2i = w.world_to_cell(w.player.position) + Vector2i(3, 0)
	for tile: String in ["FOREST", "SNOW_FOREST", "CACTUS", "ROCK", "GOLD_ORE", "HERB", "WALL", "FURNACE"]:
		w.impacts._bits.clear()
		w.set_tile(cell, TileDefs.id_of(tile))
		w.impacts.hit_cell(cell, false)
		var few: int = w.impacts.count()
		w.impacts._bits.clear()
		w.impacts.hit_cell(cell, true)
		_check(few > 0 and w.impacts.count() > few, "%s throws bits, more when it breaks" % tile)

	# a real swing goes through the same path
	w.impacts._bits.clear()
	w.set_tile(cell, TileDefs.id_of("FOREST"))
	w._gathering.strike(cell, true)
	_check(w.impacts.count() > 0, "chopping a tree throws chips")

	for case: Array in [["", "punch"], ["axe", "chop"], ["pickaxe", "mine"]]:
		var item: String = case[0]
		if item != "":
			item = ItemDefs.order().filter(func(id: String) -> bool: return ItemDefs.tool_kind(id) == case[1])[0]
		w.player.facing = Vector2i.LEFT
		w.effects.swing(item, Vector2i.LEFT)
		_check(w.effects.motion_for(item) == case[1], "%s has its own motion" % case[1])
		w.effects._process(0.1)
		_check(str(w.player._sprite.animation) == case[1] + "_side", "%s has its own pose" % case[1])
		w.effects._process(1.0)
		w.player._physics_process(1.0)
		_check(str(w.player._sprite.animation) == "idle_side", "%s ends standing" % case[1])

	w.inventory.add("berries", 1)
	w._actions.consume("berries")
	_check(w.effects._motion == "eat", "eating is animated")
	w.effects._process(0.1)
	_check(str(w.player._sprite.animation) == "eat_side", "with the hands at the mouth")
	w.stats.health = 10.0
	w.inventory.add("salve", 1)
	w._actions.heal()
	_check(w.effects._motion == "heal", "healing is animated")
	var cap: String = ItemDefs.order().filter(func(id: String) -> bool: return ItemDefs.slot(id) == "head")[0]
	w.inventory.add(cap, 1)
	w.survival.wear(cap)
	_check(w.effects._motion == "wear", "putting on armour is animated")
	w.inventory.add("water", 1)
	w.stats.thirst = 10.0
	w.survival.drink()
	_check(w.effects._motion == "drink", "drinking is animated")
	w.effects._process(1.0)

	var spot: Vector2i = w.world_to_cell(w.player.position) + Vector2i(0, 2)
	w.set_tile(spot, w.T.GRASS)
	w.effects.puff(spot)
	_check(w.effects._puffs.size() == 1, "dust appears")
	w.effects._process(1.0)
	_check(w.effects._puffs.is_empty(), "dust settles")
	var home: Vector2i = w.world_to_cell(w.player.position)
	var was: int = w.get_tile(home)
	w.set_tile(home, TileDefs.id_of("DOOR"))
	var door: Sprite2D = w._chunks.objects.get(home)
	var shut: float = door.region_rect.position.x
	w.effects._process(0.1)
	w._chunks.open_doors(w.player.position)
	_check(door.region_rect.position.x == shut + door.region_rect.size.x and door.scale == Vector2.ONE,
		"a door opens as you pass, in one way only")
	w.set_tile(home, was)

	w.effects.gained("berries")
	_check(w.effects._gained.size() == 1, "pickup is shown")
	w.effects._process(1.0)
	_check(w.effects._gained.is_empty(), "and goes away")
	w.fishing.start(w.world_to_cell(w.player.position) + Vector2i(2, 0), w.player.position)
	_check(w.fishing.cast_share() == 0.0, "the float starts in your hand")
	w.fishing.advance(0.5)
	_check(w.fishing.cast_share() == 1.0, "and lands on the water")
	w.fishing.cancel()
	w.player.flash_hurt()
	_check(w.player._sprite.scale != Vector2.ONE, "being hurt makes you flinch")

	var look = w.player._look
	var who: Dictionary = CharacterArt.look_of("man")
	look.dress(who, {})
	var plain: PackedByteArray = look.picture.get_data()
	look.dress(who, {"head": "iron_helmet"})
	_check(look.picture.get_data() != plain, "armour changes the character")
	look.dress(who, {})
	_check(look.picture.get_data() == plain, "and taking it off changes it back")
	for id: String in ItemDefs.order():
		if ItemDefs.slot(id) not in ["", "ring"]:  # a ring is too small to see
			_check(CharacterArt.shows(id), "%s has a worn look" % id)
	w.player.hands_busy = false
	w.player._physics_process(1.0)
	w.player.held_item = "axe"
	w.player._process(0.0)
	_check(look.visible, "the held item shows in the hand")
	w.player.held_item = ""
	w.player._process(0.0)
	_check(not look.visible, "an empty hand shows nothing")

	w.impacts.shake(Impacts.BREAK_SHAKE)
	w.impacts._process(0.02)
	_check(w.player.camera.offset != Vector2.ZERO, "the camera shakes")
	w.impacts._process(Impacts.SHAKE_SECONDS)
	_check(w.player.camera.offset == Vector2.ZERO, "and comes back to rest")

	GameSettings.shake = 0
	w.impacts.shake(Impacts.HURT_SHAKE)
	w.impacts._process(0.02)
	_check(w.player.camera.offset == Vector2.ZERO, "no shake when the slider is off")
	var widest: Array[float] = []
	for level: int in [5, GameSettings.STEPS]:
		GameSettings.shake = level
		w.impacts.shake(Impacts.HURT_SHAKE)
		w.impacts._process(0.01)
		widest.append(w.player.camera.offset.x)
		w.impacts._process(Impacts.SHAKE_SECONDS)
	_check(widest[0] > 0.0 and widest[0] < widest[1], "the slider sets how far it shakes")

	var panel = load("res://settings_panel.gd").new()  # by path: it needs the autoload
	w.add_child(panel)
	panel._step(panel._coordinates, 1)
	_check(root.gui_get_focus_owner() == panel._shake, "the keyboard reaches the slider")
	panel._step(panel._shake, 1)
	_check(root.gui_get_focus_owner() is Button, "and moves on past it")
	panel._shake.value = 3
	_check(GameSettings.shake == 3 and panel._shake_label.text == "Screen shake 30%", "moving the slider changes the setting")
	panel._shake.value = 0
	_check(panel._shake_label.text == "Screen shake Off", "the far left is Off")
	var saved := ConfigFile.new()
	saved.load(GameSettings.path)
	_check(int(saved.get_value("display", "shake", -1)) == 0, "and it is remembered")
	panel.free()
	GameSettings.shake = 5

	w.impacts._bits.clear()
	var enemy := Enemy.new()
	w.add_child(enemy)
	enemy._world = w
	enemy.hp = 5
	enemy.hurt(1, Vector2.RIGHT)
	_check(w.impacts.count() > 0, "hitting a creature throws sparks")

	for i in 100:
		w.impacts.hit_cell(cell, true)
	_check(w.impacts.count() <= Impacts.MAX_BITS, "the number of bits is capped")
	for i in 200:
		w.impacts._process(0.02)
	_check(w.impacts.count() == 0, "bits fade away")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
