extends SceneTree
## Three accessories at once, and what each does (3.3, D-158).
##   godot --headless --path . -s tests/accessories_test.gd

const NEW := ["magnet_ring", "miners_lamp", "quiver", "runners_belt", "work_gloves", "ice_pendant", "thorn_pendant", "lucky_scarab", "swift_boots"]

var _failed := 0
var _w: Node2D
var _gear: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://accessories_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://accessories_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://accessories_test_totals.json"
	_w = load("res://main.tscn").instantiate()
	_w.world_seed = 12345
	root.add_child(_w)
	await process_frame
	await process_frame
	_w.spawner.enabled = false
	_w.animals.enabled = false
	_w.set_process(false)
	_w.survival.set_process(false)
	var state: Node = root.get_node("GameState")
	_gear = state.equipment
	var here: Vector2i = _w.world_to_cell(_w.player.position)
	for x in range(-8, 9):
		for y in range(-6, 7):
			_w.set_place(here + Vector2i(x, y), [_w.T.GRASS, -1, -1])
	_w.player.position = _w.cell_to_world(here)
	var inv: Inventory = _w.inventory
	var survival: Node = _w.survival
	for id: String in inv.all().keys():
		inv.remove(id, inv.count(id))
	for id: String in NEW + ["ruby_ring", "quartz_ring"]:
		inv.add(id, 1)

	print("Slots")
	for id: String in NEW:
		_check(Icons.has(id) and ItemDefs.info(id) != "", "%s has a picture and says what it does" % id)
	_check(survival.is_upgrade("ruby_ring"), "the first one goes on by itself")
	for id: String in ["ruby_ring", "magnet_ring", "quiver"]:
		survival.wear(id)
	_check(_gear["ring"] == "ruby_ring" and _gear["ring2"] == "magnet_ring" and _gear["ring3"] == "quiver", "three at once")
	_check(not survival.is_upgrade("ice_pendant"), "a fourth doesn't push one out by itself")
	survival.wear("ice_pendant")
	_check(_gear.values() == ["magnet_ring", "quiver", "ice_pendant"], "chosen by you, it replaces the oldest (%s)" % [_gear])
	survival.wear("magnet_ring", "ring3")
	_check(_gear.values().count("magnet_ring") == 1 and _gear["ring3"] == "magnet_ring", "nothing is worn twice")
	inv.remove("magnet_ring", 1)
	survival._check_worn()
	_check(survival.worn_in("magnet_ring") == "", "what you no longer carry comes off")
	inv.add("magnet_ring", 1)
	_clear()
	_w.bag.set_open(true)
	var at: int = inv.slots.find_custom(func(slot: Variant) -> bool: return slot != null and slot[0] == "quiver")
	_w.bag.click(at, false, true)
	_check(survival.worn_in("quiver") != "", "shift click wears one")
	_w.bag.click(at, false, true)
	_check(survival.worn_in("quiver") == "", "and takes it off")
	await process_frame
	await process_frame
	var size: Vector2 = _w.bag._panel.get_combined_minimum_size()
	_check(size.x <= 480.0 and size.y <= 270.0, "the page fits (%s)" % size)
	_w.bag.set_open(false)

	print("What they do")
	for child in _w.drops.list():
		child.free()
	var far: Vector2 = _w.player.position + Vector2(60, 0)
	var pile = _w.drops.spawn("gel", 1, 0, far)
	_pass(2.0)
	_check(is_instance_valid(pile) and pile.position.x > _w.player.position.x + 50.0, "without the ring things lie where they are")
	survival.wear("magnet_ring")
	_pass(2.0)
	_check(inv.count("gel") == 1, "the magnet ring fetches them")
	pile = _w.drops.spawn("coal", 1, 0, far)
	pile.thrown = true
	_pass(2.0)
	_check(inv.count("coal") == 0, "but not what you threw away")
	pile.free()
	_clear()

	survival.advance(0.01)
	var pace: float = _w.player.sprint_scale
	survival.wear("swift_boots")
	survival.advance(0.01)
	_check(is_equal_approx(_w.player.sprint_scale, pace * 1.12), "swift boots")
	_clear()
	survival.wear("runners_belt")
	survival.advance(0.01)
	_check(is_equal_approx(_w.stats.stamina_saved, 0.5), "runner's belt")
	_clear()
	survival.wear("quartz_ring")
	survival.wear("miners_lamp")
	_check(survival.worn_best("light") == 120.0, "two lights don't add up")
	_clear()
	var rule := TileDefs.harvest(_w.T.FOREST)
	var hits: int = _w._gathering.hits_needed(rule, "wood")
	survival.wear("work_gloves")
	_check(_w._gathering.hits_needed(rule, "wood") == hits - 1, "work gloves: %d blows become %d" % [hits, hits - 1])
	_clear()

	inv.add("arrow", 99)
	inv.add("bow", 1)
	inv.move(inv.slots.find_custom(func(slot: Variant) -> bool: return slot != null and slot[0] == "bow"), 0)
	inv.select(0)
	survival.wear("quiver")
	seed(5)
	var shots := 60
	var free := 0
	for i in shots:
		_w.stats.stamina = 100.0
		_w.archery.start(false)
		_w.archery.drawn = 2.0
		var arrow: Projectile = _w.archery.release(Vector2.RIGHT)
		free += int(arrow.item == "")
		arrow.free()
	_check(inv.count("arrow") == 99 - shots + free and free > 8 and free < 35, "quiver: %d of %d arrows were free, and those can't be picked up" % [free, shots])
	_clear()

	var foe: Enemy = _w.spawner.spawn_kind(here + Vector2i(1, 0), "slime")
	foe.set_physics_process(false)
	foe.hp = 20
	survival.wear("thorn_pendant")
	_w._on_enemy_touched(1.0, foe.global_position)
	_check(foe.hp == 16, "thorns hurt who hits you")
	foe.position = _w.player.position + Vector2(90, 0)
	_w.player._invulnerable = 0.0
	_w._take_hit(1.0, foe.global_position)
	_check(foe.hp == 16, "but not from afar")
	_clear()
	var plain := 0
	var lucky := 0
	for i in 400:
		plain += _w._gathering._loot("bandit", false).size()
	survival.wear("lucky_scarab")
	for i in 400:
		lucky += _w._gathering._loot("bandit", false).size()
	_check(lucky > plain * 1.1 and lucky < plain * 1.45, "lucky scarab: %d things became %d" % [plain, lucky])
	_clear()

	print("Saving")
	for id: String in ["ruby_ring", "ice_pendant", "quiver"]:
		survival.wear(id)
	_w._saver.save()
	var before := _gear.duplicate()
	state.equipment = {}
	_check(state.load_game() == "" and state.equipment == before, "all three are in the save")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(1 if _failed > 0 else 0)


func _clear() -> void:
	_gear.clear()


func _pass(seconds: float) -> void:
	for i in int(seconds / 0.05):
		for drop in _w.drops.list():
			drop._process(0.05) if drop.has_method("_process") else null
		_w.drops._physics_process(0.05)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
