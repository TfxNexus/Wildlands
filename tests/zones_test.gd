extends SceneTree
## What chests are for, locked things and tidying up (3.0, D-140).
## Run: godot --headless --path . -s tests/zones_test.gd

const DAY := 240.0

var _failures := 0
var _world
var _state: Node
var _folk
var _rules: GDScript
var _town: Vector2i
var _here: Vector2i
var _chests: Array[Vector2i] = []


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	_failures += int(not ok)


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _put(cell: Vector2i, tile: String) -> void:
	_world.set_tile(cell, TileDefs.id_of(tile))


func _in(chest: int, id: String) -> int:
	return int(ChestSlots.totals(_state.storage.get(_chests[chest], [])).get(id, 0))


func _clear() -> void:
	_state.storage.clear()
	_state.store_rules.clear()
	_state.kept_items.clear()


func _worker(job: String) -> Dictionary:
	_state.folk.clear()
	_folk.homes.clear()
	_folk.bring(1, _town)
	var key: Vector2i = _state.folk.keys()[0]
	_folk.look(_town)
	_folk.give_job(key, job)
	_state.folk[key]["food"] = 100000.0
	return _state.folk[key]


func _run() -> void:
	_state = root.get_node("GameState")
	_rules = load("res://store_rules.gd")
	SaveSystem.base = "user://zones_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://zones_test.cfg"
	Totals.path = "user://zones_test_totals.json"
	GameSettings.load_once()
	load("res://drops.gd").instant = true
	root.size = Vector2i(1440, 810)
	_world = load("res://main.tscn").instantiate()
	_world.world_seed = 12345
	root.add_child(_world)
	await _frames(5)
	_world.spawner.enabled = false
	_world.animals.enabled = false
	_world.small_life.enabled = false
	_world.clock.running = false
	_world.controls.mouse_aim = false
	_world.survival.set_process(false)
	_folk = _world.settlers
	_here = _world.world_to_cell(_world.player.position)
	for x in range(-18, 19):
		for y in range(-18, 19):
			_world.set_place(_here + Vector2i(x, y), [_world.T.GRASS, -1, -1])
	_world.clock.set_clock(3, 0.25)
	_town = _here + Vector2i(0, -3)
	_put(_town, "SETTLEMENT_BANNER")
	_put(_here + Vector2i(-6, 0), "CAMPFIRE")
	_put(_here + Vector2i(6, 0), "BED")
	for i in 3:
		_chests.append(_here + Vector2i(-2 + i * 2, 1))
		_put(_chests[i], "STORAGE")
	_world.settlement.look(_town)
	_kinds()
	_placing()
	_taking()
	_tidying()
	_rooms()
	await _pages()
	_saving()
	SaveSystem.delete()
	print("RESULT: " + ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(_failures)


func _kinds() -> void:
	print("Kinds")
	_check(_rules.kinds().all(func(kind: Dictionary) -> bool: return Icons.has(kind["icon"])), "every kind has a picture")
	var want := {"bread": "food", "trout": "food", "potato": "food", "wheat": "farm", "tomato_seeds": "farm", "apple_sapling": "farm", "wood": "wood", "pine_log": "wood", "resin": "wood",
		"stone": "stone", "slate_chunk": "stone", "clay_block": "stone", "dirt_block": "stone", "ore": "metal", "tin_ore": "metal", "iron_ingot": "metal", "coal": "metal", "ruby_gem": "metal",
		"cotton": "cloth", "hide": "cloth", "silk_cloth": "cloth", "rope": "cloth", "iron_axe": "gear", "iron_helmet": "gear", "arrow": "gear", "granite_roof": "built", "birch_shelf": "built", "gel": "other", "bed": "built", "wood_wall": "built", "pine_table": "built", "brick_wall": "built"}
	for id: String in want:
		if ItemDefs.has_item(id) and _rules.kind_of(id) != want[id]:
			_check(false, "%s is %s, not %s" % [id, want[id], _rules.kind_of(id)])
	var other: Array = ItemDefs.order().filter(func(id: String) -> bool: return _rules.kind_of(id) == "other")
	print("  in no kind: ", other)
	_check(other.size() < 15, "nearly everything belongs somewhere")


func _placing() -> void:
	print("Putting things away")
	_clear()
	_rules.set_rule(_chests[2], "wood")
	_folk.store(_town, "wood", 5)
	_folk.store(_town, "stone", 5)
	_check(_in(2, "wood") == 5 and _in(2, "stone") == 0 and _in(0, "stone") == 5, "wood goes to its own chest, the rest to the others")
	_rules.set_rule(_chests[0], "mine")
	_rules.set_rule(_chests[1], "food")
	_check(_folk.store(_town, "stone", 5) == 0 and _folk.why_full(_town, "stone").contains("No chest takes"), "nothing goes where it doesn't belong: %s" % _folk.why_full(_town, "stone"))
	var one := _worker("mine")
	_folk.advance(DAY)
	_check(one["why"].contains("No chest"), "a miner says so")
	var full := []
	for i in 27:
		full.append(["wood", 99999, 0])
	_state.storage[_chests[2]] = full
	_check(_folk.why_full(_town, "pine_log").contains("full"), "and a full one is full")


func _taking() -> void:
	print("Taking things")
	_clear()
	_folk.store(_town, "potato", 10)
	_check(_folk.stock(_town).get("potato") == 10, "settlers use what is there")
	_rules.keep("potato", true)
	_check(not _folk.stock(_town).has("potato") and not _folk.fetch(_town, "potato", 1) and _folk.everything(_town)["potato"] == 10, "but not what you locked")
	var one := _worker("cook")
	one["food"] = 1.0
	_folk.advance(DAY)
	_check(one["food"] == 0.0 and _in(0, "potato") + _in(1, "potato") + _in(2, "potato") == 10, "nobody eats or cooks it")
	_rules.keep("potato", false)
	for chest in _chests:
		if _state.storage.has(chest):
			_rules.set_rule(chest, "mine")
	_check(not _folk.stock(_town).has("potato"), "nor what is in a chest of your own")
	_state.store_rules.clear()
	one["food"] = 100000.0
	_folk.advance(DAY)
	_check(_folk.stock(_town).get("baked_potato", 0) == 10, "free again, they do")


func _tidying() -> void:
	print("The hauler")
	_clear()
	var slots: Array = ChestSlots.empty()
	slots[0] = ["wood", 20, 0]
	slots[1] = ["bread", 4, 0]
	slots[2] = ["iron_axe", 1, 2]
	slots[3] = ["gel", 9, 0]
	_state.storage[_chests[0]] = slots
	_check(not _folk.tidy(_town), "without rules there is nothing to tidy")
	_rules.set_rule(_chests[1], "wood")
	_rules.set_rule(_chests[2], "gear")
	_worker("haul")
	_folk.advance(DAY)
	_check(_in(1, "wood") == 20 and _in(0, "wood") == 0 and _in(0, "bread") == 4 and _in(0, "gel") == 9, "wood is carried to the chest for wood")
	_check(_in(2, "iron_axe") == 1 and _state.storage[_chests[2]].any(func(slot: Variant) -> bool: return slot != null and slot[2] == 2), "a fine axe stays a fine axe")
	_check(not _folk.tidy(_town), "then all is in its place")
	_rules.set_rule(_chests[0], "mine")
	_rules.set_rule(_chests[1], "food")
	_rules.set_rule(_chests[2], "any")
	_folk.advance(DAY)
	_check(_in(2, "wood") == 20 and _in(0, "bread") == 4, "a chest that is for something else now is cleared, your own is not")
	_put(_chests[1], "GRASS")
	_check(not _state.store_rules.has(_chests[1]), "a chest that is gone has no rule")
	_put(_chests[1], "STORAGE")


func _rooms() -> void:
	print("Rooms")
	_clear()
	_check(_folk.zone(_chests[0]).size() == 2, "outdoors, chests close by belong together (%d)" % _folk.zone(_chests[0]).size())
	var box := Rect2i(_here + Vector2i(4, 4), Vector2i(6, 5))
	for x in range(box.position.x, box.end.x):
		for y in range(box.position.y, box.end.y):
			if not box.grow(-1).has_point(Vector2i(x, y)):
				_put(Vector2i(x, y), "DOOR" if Vector2i(x, y) == box.position + Vector2i(2, 4) else "WALL")
	for i in 4:
		_put(box.position + Vector2i(1 + i, 1), "STORAGE")
	var zone: Array = _folk.zone(box.position + Vector2i(1, 1))
	_check(zone.size() == 4, "all four in a room are one store room")
	var picker = _world.storage_menu._picker
	_world.storage_menu.open_chest(zone[0])
	picker.open(zone[0])
	picker._room_button.pressed.emit()
	picker._buttons["food"].pressed.emit()
	_check(zone.all(func(cell: Vector2i) -> bool: return _rules.rule(cell) == "food") and not picker.visible, "one click makes it a larder")
	_check(_world.storage_menu._title.text.begins_with("FOOD"), "and the chest says so")
	_world.storage_menu.set_open(false)
	_world.storage_menu.open_chest(_here + Vector2i(200, 200))
	_check(not _world.storage_menu._rule_button.visible, "off your land there is no such button")
	_world.storage_menu.set_open(false)


func _pages() -> void:
	print("The page")
	_clear()
	_folk.store(_town, "potato", 3)
	_folk.store(_town, "wood", 1240)
	_folk.store(_town, "ore", 7)
	var menu = _world.settlement_menu
	_world.player.position = _world.cell_to_world(_town + Vector2i(0, 1))
	menu.open(_town)
	menu.show_page(2)
	var page = menu._stores
	_check(page._slots.keys() == ["wood", "ore", "potato"], "everything is there, the most first")
	_check(page._slots["wood"].get_node("Count").text == "1.2k", "with how many")
	page._slots["ore"].pressed.emit()
	_check(_rules.is_kept("ore") and page._slots["ore"].get_node("Lock").visible, "a click locks it")
	page._slots["ore"].pressed.emit()
	_check(not _rules.is_kept("ore"), "and another one lets go")
	page._filters["food"].pressed.emit()
	_check(page._slots.keys() == ["potato"], "a filter shows one kind")
	page._filters["any"].pressed.emit()
	page._search.text = "woo"
	page.refresh()
	_check(page._slots.keys() == ["wood"], "and the search finds things")
	await _frames(2)
	menu.set_open(false)
	_check(page._search.text == "", "it is empty again next time")


func _saving() -> void:
	print("Saving")
	_clear()
	_rules.set_rule(_chests[0], "metal")
	_rules.keep("ore", true)
	_state.save_game()
	_check(_state.load_game() == "" and str(_state.store_rules) == str({_chests[0]: "metal"}) and _state.kept_items.has("ore"), "rules and locks are saved")
	_check(not SaveSystem._is_store_rules({"store_rules": [[1, 2]]}) and not SaveSystem._is_store_rules({"kept_items": [3]}) and SaveSystem._is_store_rules({}), "damaged ones are noticed")
	_state.new_run()
	_check(_state.store_rules.is_empty() and _state.kept_items.is_empty(), "a new run begins without")
