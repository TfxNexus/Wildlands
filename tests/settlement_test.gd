extends SceneTree
## Your settlement: planting a banner, the land, growing from camp to city (3.0, D-138).
## Run: godot --headless --path . -s tests/settlement_test.gd

var _failures := 0
var _world
var _state: Node
var _town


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


## A closed room of walls with a door in its front, and these things in it.
func _room(box: Rect2i, things: Array) -> void:
	var door := Vector2i(box.position.x + 1, box.end.y - 1)
	for x in range(box.position.x, box.end.x):
		for y in range(box.position.y, box.end.y):
			if not box.grow(-1).has_point(Vector2i(x, y)):
				_put(Vector2i(x, y), "DOOR" if Vector2i(x, y) == door else "WALL")
	for i in things.size():
		_put(box.position + Vector2i(1 + i % (box.size.x - 2), 1 + i / (box.size.x - 2)), things[i])


## Looks, and goes all the way round the wall.
func _look(banner: Vector2i) -> void:
	_town.look(banner)
	for i in 40:
		_town.update(0.0)


func _fence(box: Rect2i, tile: String) -> void:
	for x in range(box.position.x, box.end.x):
		for y in range(box.position.y, box.end.y):
			if not box.grow(-1).has_point(Vector2i(x, y)):
				_put(Vector2i(x, y), tile)


func _run() -> void:
	_state = root.get_node("GameState")
	SaveSystem.base = "user://settlement_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://settlement_test.cfg"
	Totals.path = "user://settlement_test_totals.json"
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
	_world.set_process(false)
	_world.survival.set_process(false)
	_town = _world.settlement
	var none: Vector2i = _town.NONE
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	for x in range(-19, 20):
		for y in range(-19, 20):
			_world.set_place(here + Vector2i(x, y), [_world.T.GRASS, -1, -1])
	await _frames(3)

	print("Claiming")
	var banner := here + Vector2i(0, -2)
	_world.inventory.add("settlement_banner", 3)
	_world.inventory.select(0)
	_check(_town.at(here) == none and not _town.owns(here), "at first nothing is yours")
	_room(Rect2i(here + Vector2i(6, 6), Vector2i(4, 4)), [])
	_check(_world.building.why_not("settlement_banner", here + Vector2i(7, 7)).contains("open sky"), "not in a house")
	_check(_world.building.can_place("settlement_banner", banner), "but on open ground")
	_world.building.put("settlement_banner", banner)
	var one: Dictionary = _state.settlements.get(banner, {})
	_check(not one.is_empty() and one["rank"] == 0 and one["name"] != "", "a banner makes a settlement with a name (%s)" % one.get("name"))
	_check(_town.owns(here) and _town.at(banner + Vector2i(12, 12)) == banner and not _town.owns(banner + Vector2i(13, 0)), "with 12 tiles each way")
	_check(not _town.owns(Levels.on(here, -1)) and _town.owns(Levels.on(here, 1)), "the caves below are not yours, upper floors are")
	_check(_world.building.why_not("settlement_banner", here + Vector2i(5, 0)).contains("too near"), "no second one beside it")
	_check(not _world.building.can_place("settlement_banner", here + Vector2i(200, 0)) if _state.settlements.size() == 1 else false, "nor far away yet")
	_check(_state.found.get(banner, {}).get("type") == "settlement", "it is on your map and in the journal")

	print("A camp")
	_put(here + Vector2i(-3, 0), "CAMPFIRE")
	_look(banner)
	_check(one["rank"] == 0 and _town.have(banner, "fire") == 1 and _town.have(banner, "bed") == 0, "a fire alone is no camp")
	_put(here + Vector2i(3, 0), "BED")
	_look(banner)
	_check(one["rank"] == 1 and _town.reach(banner) == 16, "a bed makes it one, and the land grows")
	_put(here + Vector2i(14, 0), "STORAGE")
	_state.storage[here + Vector2i(14, 0)] = [["stone", 30, 0]]
	_world.inventory.add("hammer", 1)
	for i in 9:
		if _world.inventory.slots[i] != null and _world.inventory.slots[i][0] == "hammer":
			_world.inventory.select(i)
	_check(_world.building.stores.in_chests("stone") == 30, "the hammer takes from a chest at the other end of your land")
	one["rank"] = 0
	_town.changes += 1
	_check(_world.building.stores.in_chests("stone") == 0, "but not on a mere claim")
	one["rank"] = 1
	_town.changes += 1

	print("A village")
	_room(Rect2i(here + Vector2i(-12, -10), Vector2i(6, 5)), ["CAMPFIRE", "TABLE"])
	_look(banner)
	_check(_town.have(banner, "kitchen") == 1 and _town.have(banner, "storage") == 1 and one["rank"] == 1, "a kitchen and a chest, but nobody lives there")
	_town.settle_more(4)
	_check(one["rank"] == 2, "four settlers make it a village")

	print("A town")
	_town.settle_more(6)
	_room(Rect2i(here + Vector2i(-5, -12), Vector2i(6, 5)), ["FURNACE", "ANVIL", "STORAGE"])
	_room(Rect2i(here + Vector2i(2, -15), Vector2i(12, 8)), ["TABLE", "STOOL", "STOOL", "STOOL", "STOOL", "STOOL", "STOOL"])
	var back := here + Vector2i(4, -15)
	_world.hangings.put("banner", back)
	_world.hangings.put("banner", back + Vector2i(3, 0))
	_look(banner)
	_check(_town.have(banner, "workshop") == 1 and _town.have(banner, "hall") == 1, "a workshop and a hall count")
	_check(one["rank"] == 2 and _town.have(banner, "wall") == 0, "without a wall it stays a village")
	var ring := Rect2i(here - Vector2i(17, 17), Vector2i(35, 35))
	_fence(ring, "FENCE")
	_put(here + Vector2i(17, 0), "GRASS")
	_look(banner)
	_check(one["rank"] == 2, "nor with a hole in it")
	_put(here + Vector2i(17, 0), "GATE")
	_look(banner)
	_check(one["rank"] == 3 and _town.allowed() == 2, "a wall all round with a gate makes it a town, which may begin another")
	_put(here + Vector2i(17, 0), "GRASS")
	_look(banner)
	_check(one["rank"] == 3, "a rank you reached stays")

	print("A city")
	_town.settle_more(15)
	_check(_town.have(banner, "districts") == 0 and one["rank"] == 3, "25 people are not all it takes")
	for i in 40:
		_put(here + Vector2i(-14 + i % 10, 8 + i / 10), "TILLED")
	_look(banner)
	_check(_town.have(banner, "districts") == 1, "40 tilled soil are a district")
	_town.raise(banner)
	_check(one["rank"] == 4 and _town.needs(banner).is_empty(), "above a city there is nothing")

	print("The page")
	_check(_world.building.interact(banner) and _world.settlement_menu.is_open and _world.player.locked, "a right click on the banner opens it")
	_world.settlement_menu._name.text = "  Testburg  "
	_world.settlement_menu._save_name()
	_check(one["name"] == "Testburg" and _state.found[banner]["name"] == "Testburg", "you can name it")
	_world.settlement_menu._on_colour(2)
	_check(one["colour"] == 2 and _world._chunks.objects[banner].region_rect.position.y == 144.0, "and choose a colour")
	_world.settlement_menu.set_open(false)
	_check(not _world.player.locked, "and close it")

	print("Slimes")
	var bad := 0
	_world.spawner.enabled = true
	_world.clock.set_clock(3, 0.9)
	for i in 60:
		_world.spawner._try_spawn()
	for slime in _world.spawner.enemies():
		bad += int(_town.owns(_world.world_to_cell(slime.position)))
	_check(bad == 0, "none of %d appeared on your land" % _world.spawner.count())
	var kept: Dictionary = _state.settlements.duplicate()
	_state.settlements.clear()
	for i in 60:
		_world.spawner._try_spawn()
	_check(_world.spawner.count() > 0, "though %d would without a banner" % _world.spawner.count())
	_state.settlements = kept
	one = kept[banner]
	_world.spawner.despawn_all()
	_world.spawner.enabled = false

	print("Saving")
	_state.save_game()
	var before: Dictionary = _state.settlements.duplicate(true)
	_check(_state.load_game() == "" and str(_state.settlements) == str(before), "a settlement is saved")
	one = _state.settlements[banner]
	_world.set_place(banner, [_world.T.GRASS, -1, -1])
	_check(_state.settlements.is_empty() and _state.rolled_up.get("name") == "Testburg" and not _state.found.has(banner) and not _town.owns(here), "without its banner the land is free again")
	_state.save_game()
	_check(_state.load_game() == "" and _state.rolled_up.get("name") == "Testburg" and _world.settlers.of_town(none).size() == 25, "the rolled up one is saved too")
	_put(here + Vector2i(0, 2), "SETTLEMENT_BANNER")
	one = _state.settlements[here + Vector2i(0, 2)]
	_check(one["name"] == "Testburg" and _world.settlers.of_town(here + Vector2i(0, 2)).size() == 25 and _state.rolled_up.is_empty(), "and lives on where you plant it next")
	_state.new_run()
	_check(_state.settlements.is_empty(), "a new run begins without")
	SaveSystem.delete()
	print("RESULT: " + ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(_failures)
