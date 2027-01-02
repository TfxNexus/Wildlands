extends SceneTree
## Weapon kinds (3.3, D-156): reach, speed, stamina, special moves, stuns and shots.
##   godot --headless --path . -s tests/weapons_test.gd

var _failed := 0
var _w: Node2D
var _here: Vector2i
var _motions: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://weapons_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://weapons_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://weapons_test_totals.json"
	_w = load("res://main.tscn").instantiate()
	_w.world_seed = 12345
	root.add_child(_w)
	await process_frame
	await process_frame
	_w.spawner.enabled = false
	_w.animals.enabled = false
	_w.water_life.enabled = false
	_w.survival.set_process(false)
	_w.controls.mouse_aim = false
	_here = _w.world_to_cell(_w.player.position)
	for x in range(-9, 16):
		for y in range(-5, 6):
			_w.set_place(_here + Vector2i(x, y), [_w.T.GRASS, -1, -1])
	_w.set_process(false)
	_w.weapons.set_process(false)   # time only goes on when a test says so
	_motions = load("res://hand_effects.gd").MOTIONS
	_data_is_whole()
	_melee()
	_specials()
	_shots()
	_buttons()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(1 if _failed > 0 else 0)


func _data_is_whole() -> void:
	var rows := {}
	var sheet: Texture2D = load(PlayerLook.WEAPONS_PATH)
	for id in ItemDefs.order():
		if WeaponDefs.kind(id) == "":
			continue
		_check(WeaponDefs.data()["kinds"].has(WeaponDefs.kind(id)) and _motions.has(WeaponDefs.word(id, "motion")) and _motions.has(WeaponDefs.word(id, "motion", true)), "%s is of a known kind" % id)
		var row := int(ItemDefs.value(id, "art"))
		_check(row > 0 and not rows.has(row) and row * PlayerLook.WEAPON_CELL <= sheet.get_height(), "%s has its own row of pictures" % id)
		rows[row] = true
		_check(_motions[WeaponDefs.word(id, "motion")] <= WeaponDefs.wait(id), "%s: the motion ends before the next" % id)
	_check(rows.size() == 27, "27 weapons beside the bow")


## Nothing around but these, `steps` px from you. Each has a lot of health and stands still.
func _foes(steps: Array) -> Array:
	for one: Creature in _w.creatures():
		one.free()
	_w.weapons._stunned.clear()
	_w.player.position = _w.cell_to_world(_here)
	_w.stats.stamina = 100.0
	_w.stats.exhausted = false
	_w.weapons.stop()
	_w.weapons.advance(5.0)
	var out := []
	for step: Vector2 in steps:
		var slime: Enemy = _w.spawner._add(_w.player.position + step, false)
		slime.hp = 500
		slime.night = true
		slime.set_physics_process(false)
		slime._row = 1
		slime._sprite.flip_h = step.x > 0.0   # looks at you
		out.append(slime)
	return out


func _hold(id: String) -> void:
	if _w.inventory.count(id) == 0:
		_w.inventory.slots[0] = null   # room in the hotbar
		_w.inventory.add(id, 1)
	for i in Inventory.HOTBAR:
		if _w.inventory.slots[i] != null and _w.inventory.slots[i][0] == id:
			_w.inventory.select(i)
	_check(_w.inventory.held() == id, "%s in hand" % id)


func _lost(one: Creature) -> int:
	return 500 - one.hp


func _melee() -> void:
	_hold("iron_sword")
	var foes := _foes([Vector2(18, 0), Vector2(40, 0)])
	_check(_w.weapons.strike(Vector2.RIGHT) == 1 and _lost(foes[0]) == 9 and _lost(foes[1]) == 0, "a sword hits what is close")
	_hold("iron_spear")
	foes = _foes([Vector2(18, 0), Vector2(40, 0), Vector2(20, 20), Vector2(-18, 0)])
	_check(_w.weapons.strike(Vector2.RIGHT) == 2 and _lost(foes[1]) == 8 and _lost(foes[2]) == 0 and _lost(foes[3]) == 0, "a spear hits two in a line, far off")
	_w.set_tile(_here + Vector2i(1, 0), TileDefs.id_of("WALL"))
	foes = _foes([Vector2(36, 0)])
	_check(_w.weapons.strike(Vector2.RIGHT) == 0, "but not through a wall")
	_w.set_tile(_here + Vector2i(1, 0), TileDefs.id_of("FENCE"))
	_check(_w.weapons.strike(Vector2.RIGHT) == 1, "over a fence it does")
	_w.set_tile(_here + Vector2i(1, 0), _w.T.GRASS)

	_hold("iron_warhammer")
	foes = _foes([Vector2(18, 0), Vector2(20, 14)])
	_check(_w.weapons.strike(Vector2.RIGHT) == 0 and _lost(foes[0]) == 0, "a war hammer takes a moment")
	_w.weapons.advance(0.25)
	_check(_lost(foes[0]) == 15 and _lost(foes[1]) == 15 and _w.weapons.is_stunned(foes[0]), "then hits both and dazes them")
	_check(not foes[0].is_physics_processing(), "a dazed one stands still")
	_w.weapons.advance(0.5)
	_check(not _w.weapons.is_stunned(foes[0]) and foes[0].is_physics_processing(), "and wakes up again")
	_check(not _w.weapons.ready_to_hit(), "it is slow")
	_w.weapons.advance(0.3)
	_check(_w.weapons.ready_to_hit(), "but gets ready")

	_hold("iron_dagger")
	foes = _foes([Vector2(14, 0)])
	_w.weapons.strike(Vector2.RIGHT)
	_check(_lost(foes[0]) == 5, "a dagger from the front: %d" % _lost(foes[0]))
	foes = _foes([Vector2(14, 0)])
	foes[0]._sprite.flip_h = false
	_w.weapons.strike(Vector2.RIGHT)
	_check(_lost(foes[0]) == 13, "in the back 2.5 times as much: %d" % _lost(foes[0]))

	foes = _foes([Vector2(14, 0)])
	_w.stats.stamina = 0.0
	_hold("iron_sword")
	_w.weapons.strike(Vector2.RIGHT)
	_check(_lost(foes[0]) == 5, "out of breath you hit half as hard: %d" % _lost(foes[0]))
	foes = _foes([])
	_w.weapons.strike(Vector2.RIGHT)
	_check(_w.stats.stamina == 100.0, "a miss costs nothing")


## Holds the button long enough and lets go.
func _special(way: Vector2, seconds: float = 3.0) -> bool:
	_w.weapons.start(false)
	_w.weapons.held_for = seconds
	return _w.weapons.release(way)


func _specials() -> void:
	_hold("iron_sword")
	var foes := _foes([Vector2(25, 0), Vector2(-25, 0), Vector2(0, 25), Vector2(60, 0)])
	_check(not _special(Vector2.RIGHT, 0.4) and _lost(foes[0]) == 0, "let go too early: nothing")
	_check(_special(Vector2.RIGHT) and foes.slice(0, 3).all(func(one: Creature) -> bool: return _lost(one) == 14) and _lost(foes[3]) == 0, "whirl hits all around")
	_check(_w.stats.stamina == 86.0, "for 14 stamina")
	foes = _foes([Vector2(25, 0)])
	_w.stats.stamina = 5.0
	_check(not _special(Vector2.RIGHT) and _lost(foes[0]) == 0, "not when tired")

	_hold("iron_spear")
	foes = _foes([Vector2(70, 0)])
	_special(Vector2.RIGHT)
	for i in 20:
		_w.player._update_hit_recovery(0.02)
	_check(_lost(foes[0]) == 16 and absf(_w.player.position.x - _w.cell_to_world(_here).x - 44.0) < 2.0, "lunge: forward and twice as hard")
	_w.set_tile(_here + Vector2i(1, 0), TileDefs.id_of("WALL"))
	foes = _foes([])
	_special(Vector2.RIGHT)
	for i in 20:
		_w.player._update_hit_recovery(0.02)
	_check(_w.player.position.x < _w.cell_to_world(_here + Vector2i(1, 0)).x - 8.0, "a wall stops the lunge")
	_w.set_tile(_here + Vector2i(1, 0), _w.T.GRASS)

	_hold("iron_warhammer")
	foes = _foes([Vector2(35, 0), Vector2(-35, 0)])
	_special(Vector2.RIGHT)
	_w.weapons.advance(0.25)
	_w.weapons.advance(1.0)
	_check(_lost(foes[1]) == 23 and _w.weapons.is_stunned(foes[1]), "slam: all around, and dazed for long")

	_hold("iron_dagger")
	foes = _foes([Vector2(60, 0)])
	_check(_special(Vector2.RIGHT) and _w.player.position.x > foes[0].position.x - 9.0 and _lost(foes[0]) == 13, "shadow step: behind it, in the back: %s %d" % [_w.player.position - foes[0].position, _lost(foes[0])])
	_w.set_tile(_here + Vector2i(2, 0), TileDefs.id_of("WALL"))
	foes = _foes([Vector2(60, 0)])
	_special(Vector2.RIGHT)
	_check(_lost(foes[0]) == 0, "never through a wall")
	_w.set_tile(_here + Vector2i(2, 0), _w.T.GRASS)
	_w.player._knock_time = 0.0


func _fly(shots: Array) -> void:
	for shot: Projectile in shots:
		for i in 40:
			if not shot.is_queued_for_deletion():
				shot.advance(0.05)


func _shots() -> void:
	_hold("crossbow")
	var foes := _foes([Vector2(40, 0), Vector2(70, 0)])
	_w.inventory.remove("arrow", 999)
	_check(_w.weapons.shoot(Vector2.RIGHT).is_empty() and _w.weapons.ready_to_hit(), "no arrows, no shot")
	_w.inventory.add("arrow", 5)
	_fly(_w.weapons.shoot(Vector2.RIGHT))
	_check(_lost(foes[0]) == 12 and _lost(foes[1]) == 0 and _w.inventory.count("arrow") == 4, "a bolt at once, and it stops in the first")
	_check(not _w.weapons.ready_to_hit(), "then it must be loaded")
	foes = _foes([Vector2(40, 0), Vector2(70, 0)])
	_w.weapons.start(false)
	_w.weapons.held_for = 3.0
	_w.weapons.release(Vector2.RIGHT)
	_fly(_flying())
	_check(_lost(foes[0]) == 19 and _lost(foes[1]) == 19, "a heavy bolt goes through both")

	_hold("ember_staff")
	foes = _foes([Vector2(50, 0), Vector2(50, 18), Vector2(50, 60)])
	_fly(_w.weapons.shoot(Vector2.RIGHT))
	_check(_lost(foes[0]) == 7 and _lost(foes[1]) == 4 and _lost(foes[2]) == 0, "a spark bursts")
	_check(_w.stats.stamina == 93.0, "for stamina, not arrows")
	_w.stats.stamina = 3.0
	_check(_w.weapons.shoot(Vector2.RIGHT).is_empty(), "none when tired")
	_hold("frost_staff")
	foes = _foes([Vector2(50, 0)])
	_fly(_w.weapons.shoot(Vector2.RIGHT))
	_check(_w.weapons.is_stunned(foes[0]), "frost holds it")
	_foes([])
	_special(Vector2.RIGHT)
	_check(_flying().size() == 3, "three at once")
	_fly(_flying())

	_w.inventory.add("throwing_knife", 2)
	_hold("throwing_knife")
	var had: int = _w.inventory.count("throwing_knife")
	foes = _foes([Vector2(40, 0)])
	_fly(_w.weapons.shoot(Vector2.RIGHT))
	_check(_lost(foes[0]) == 6 and _w.inventory.count("throwing_knife") == had - 1, "a knife flies")
	_foes([])
	_w.inventory.select(_w.inventory.selected)
	_special(Vector2.RIGHT)
	_check(_w.inventory.count("throwing_knife") == maxi(0, had - 4), "three go at once, or what you have")
	_fly(_flying())


func _flying() -> Array:
	return _w.get_children().filter(func(one: Node) -> bool: return one is Projectile and not one.is_queued_for_deletion())


## The mouse button and Space.
func _buttons() -> void:
	_hold("iron_warhammer")
	var foes := _foes([Vector2(18, 0)])
	_w.player.facing = Vector2i.RIGHT
	_w.controls.primary()
	_w.weapons.advance(0.25)
	_check(_lost(foes[0]) == 15 and _w.weapons.charging, "a click hits, and holding on gets the special ready")
	_w.weapons.stop()
	_w.controls.primary()
	_w.weapons.advance(0.25)
	_check(_lost(foes[0]) == 15, "no second blow before it is ready")
	foes[0].position = _w.player.position + Vector2(18, 0)   # it was pushed away
	_w.controls.primary()
	_w.weapons.advance(0.2)
	_w.controls.primary()
	_w.weapons.advance(0.2)
	_w.weapons.advance(0.25)
	_check(_lost(foes[0]) == 30, "a click a bit early still counts: %d" % _lost(foes[0]))
	# at a tree, holding on keeps hitting it
	_foes([])
	_w.weapons.stop()
	_w.set_tile(_here + Vector2i(1, 0), _w.T.FOREST)
	_w.controls.primary()
	_check(not _w.weapons.charging and _w.effects.damage.has(_here + Vector2i(1, 0)), "at a tree the button keeps hitting")
	_hold("pickaxe")
	_w.set_tile(_here + Vector2i(1, 0), _w.T.GRASS)
	_w.weapons.advance(2.0)
	_w.controls.primary()
	_check(not _w.weapons.charging and _w.weapons.ready_to_hit(), "tools are as they were")
	_check(_w.weapons.make_targets() == 6, "creative: six targets")


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failed += 1
