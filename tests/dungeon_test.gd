extends SceneTree
## Dungeons, level -4: their plans, gates, keys, guards, traps, bosses and saves (3.5, D-167).
##   godot --headless --path . -s tests/dungeon_test.gd

const SEEDS: Array[int] = [12345, 7, 99, 2024]

var state: Node
var w: Node2D
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failed += 1


func _start() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.spawner.enabled = false
	w.water_life.enabled = false


func _run() -> void:
	state = root.get_node("GameState")
	SaveSystem.base = "user://test_dungeon_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_dungeon.cfg"
	Totals.path = "user://test_dungeon_totals.json"
	Drops.instant = true
	_data()
	_plans()
	await _start()
	_gates()
	await _in_and_out()
	_walls()
	await _key_rooms()
	await _traps()
	await _boss()
	await _saved()
	await _wakes_up()
	_damaged()
	await _creative()
	_older_world()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	quit(mini(failed, 1))


func _type(tile: String) -> int:
	return TileDefs.id_of(tile)


# --- Without a world ------------------------------------------------------------------------------

func _data() -> void:
	var tables: Dictionary = ItemDefs.load_json("res://data/drops.json")["tables"]
	var bosses: Array = ItemDefs.load_json("res://data/bosses.json").map(func(one: Dictionary) -> String: return one["id"])
	var beasts: Array = ItemDefs.load_json("res://data/creatures.json").map(func(one: Dictionary) -> String: return one["id"])
	var fine := true
	for kind: Dictionary in DungeonPlan.kinds():
		fine = fine and kind["boss"] in bosses and kind["elite"] in beasts and kind["guards"].all(func(id: String) -> bool: return id in beasts)
		fine = fine and tables.has(kind["chest"]) and tables.has(kind["hoard"]) and tables.has(kind["boss"]) and _type(kind["thing"]) > 0 and _type(kind["lamp"]) > 0
		fine = fine and kind["region"] in CaveRegions.DUNGEON_NAMES
	_check(fine and DungeonPlan.kinds().size() == 3, "the three kinds know their guards, boss, treasure and things")
	fine = true
	for room: Dictionary in DungeonPlan.data()["rooms"]:
		fine = fine and room["rows"].size() == DungeonPlan.ROOM.y and room["rows"].all(func(row: String) -> bool: return row.length() == DungeonPlan.ROOM.x)
	for kind: Dictionary in DungeonPlan.kinds():
		fine = fine and kind["hall"].size() == DungeonPlan.HALL.y and kind["hall"].all(func(row: String) -> bool: return row.length() == DungeonPlan.HALL.x)
	_check(fine, "every room and hall has the right size")
	fine = true
	for room: Dictionary in DungeonPlan.data()["rooms"]:
		for at: Vector2i in [Vector2i(5, 0), Vector2i(6, 0), Vector2i(7, 0), Vector2i(5, 8), Vector2i(6, 8), Vector2i(7, 8), Vector2i(0, 3), Vector2i(0, 4), Vector2i(0, 5), Vector2i(12, 3), Vector2i(12, 4), Vector2i(12, 5)]:
			fine = fine and String(room["rows"][at.y])[at.x] in ".^g"
	_check(fine, "nothing stands where a way into a room can be")


## In each one the keys can be found in their order, and nothing can be reached without its key.
func _plans() -> void:
	var order := true
	var all := true
	var closed := true
	var alike := true
	var whole := true
	var box := true
	var layouts := {}
	var took := Time.get_ticks_msec()
	for world_seed in SEEDS:
		for i in 15:
			var area := Vector2i(i * 7 - 40, i % 5 - 2)
			var kind: Dictionary = DungeonPlan.kinds()[i % 3]
			var at := Levels.on(area * 64 + Vector2i(2, 4), Levels.DUNGEONS)
			var plan := DungeonPlan.new(world_seed, area, kind, at)
			layouts[str(plan.rooms.keys())] = true
			var keys := []
			for key in DungeonPlan.KEYS:
				var seen := plan.reach(keys)
				var found := _chest_of(plan, key)
				order = order and _beside(seen, found)
				for later in DungeonPlan.KEYS.slice(DungeonPlan.KEYS.find(key) + 1):
					closed = closed and not _beside(seen, _chest_of(plan, later))
				closed = closed and not seen.has(plan.lair)
				keys.append(key)
			var end := plan.reach(keys)
			all = all and end.has(plan.lair) and _beside(end, plan.out) and _beside(end, plan.hoard)
			for place: Vector2i in plan.rooms:
				for cell: Vector2i in plan.rooms[place]["guards"]:
					all = all and end.has(cell)
				if plan.rooms[place]["kind"] == "treasure":
					all = all and plan.tiles.keys().any(func(cell: Vector2i) -> bool: return plan.room_at(cell) == place and plan.tiles[cell] == "CAVE_CHEST" and _beside(end, cell))
			whole = whole and plan.rooms.size() == 13 and plan.doors.size() == 3 and plan.rooms.values().filter(func(room: Dictionary) -> bool: return room["kind"] == "key").size() == 3
			for cell: Vector2i in plan.tiles:
				box = box and Rect2i(at, DungeonPlan.SIZE).grow(-1 + 1).has_point(cell) and Levels.is_dungeon(cell)
			alike = alike and DungeonPlan.new(world_seed, area, kind, at).tiles == plan.tiles
	_check(order, "each key lies where you can get with the keys before it")
	_check(closed, "no later key and no boss can be reached without its key")
	_check(all, "with all keys you reach the boss, the stairs behind it, every guard and all treasure")
	_check(whole, "thirteen rooms, three locked doors, three keys")
	_check(box, "a dungeon stays inside its area")
	_check(alike, "the same seed gives the same dungeon")
	_check(layouts.size() > 50, "and others give others: %d of 60" % layouts.size())
	_check(Time.get_ticks_msec() - took < 20000, "planning one takes %d ms" % ((Time.get_ticks_msec() - took) / 120))


func _chest_of(plan: DungeonPlan, key: String) -> Vector2i:
	for place: Vector2i in plan.rooms:
		if plan.rooms[place]["key"] == key:
			return plan.rooms[place]["chest"]
	return Vector2i.MAX


func _beside(seen: Dictionary, cell: Vector2i) -> bool:
	return DungeonPlan.WAYS.any(func(way: Vector2i) -> bool: return seen.has(cell + way))


# --- In the world ------------------------------------------------------------------------------------

func _areas(id: String, reach: int = 7) -> Array:
	return load("res://build_tools.gd").filled(Rect2i(-reach, -reach, reach * 2 + 1, reach * 2 + 1)).filter(func(area: Vector2i) -> bool:
		return w.map.generator.dungeons().kind_in(area).get("id", "") == id)


func _gates() -> void:
	var made: DungeonGenerator = w.map.generator.dungeons()
	for id: String in ["drowned temple", "clockwork vault"]:
		var level := Levels.CAVES if id == "drowned temple" else Levels.DEEPS
		var areas := _areas(id, 4)
		var there := 0
		var right := true
		for area: Vector2i in areas:
			var gate: Variant = made.gate_in(area)
			if gate == null:
				continue
			there += 1
			right = right and Levels.of(gate) == level and DungeonGenerator.area_of(gate) == area and w.get_tile(gate) == _type(DungeonGenerator.GATES[level]) and w.is_open(gate + Vector2i.DOWN)
		_check(areas.size() >= 6 and there >= areas.size() * 0.75, "%s: %d of %d have their gate" % [id, there, areas.size()])
		_check(right, "%s: its gate stands on the right level, with floor before it" % id)
	var crypts := 0
	var doors := 0
	for area: Vector2i in _areas("forgotten crypt", 4):
		w.landmarks.plan_home(area)
		var site: Dictionary = {}
		for one: Dictionary in w.landmarks.sites:
			if one["type"] == "old crypt" and one["area"] == area:
				site = one
		crypts += 1
		doors += 0 if site.is_empty() else 1
	_check(doors >= 3, "%d of %d crypts have a door on the surface (the others lie under water or people)" % [doors, crypts])


func _stand(cell: Vector2i) -> void:
	w.player.position = w.cell_to_world(cell)
	w.level = Levels.of(cell)


func _in_and_out() -> void:
	_check(w.creative.find_site("drowned temple"), "travel finds the nearest drowned temple")
	var gate: Vector2i = w.world_to_cell(w.player.position) + Vector2i.UP
	_check(w.get_tile(gate) == _type("TEMPLE_GATE"), "you stand before its gate")
	await process_frame
	w.discoveries.look_around()
	_check(state.found.has(gate), "and the journal has it")
	_check(w.caves.interact(gate) and w.level == Levels.DUNGEONS and w.dungeons.here() != null, "a right click leads inside")
	var plan: DungeonPlan = w.dungeons.here()
	_check(w.world_to_cell(w.player.position) == plan.stairs + Vector2i.DOWN and plan.kind["id"] == "drowned temple", "you stand before the stairs of the temple")
	_check(CaveRegions.DUNGEON_NAMES[w.dungeon_regions.at(plan.stairs)] == "Drowned temple", "the rock knows whose it is")
	_check(w.difficulty_level() >= int(plan.kind["harder"]), "everyone here is stronger")
	_check(w.caves.interact(plan.stairs) and w.world_to_cell(w.player.position) == gate + Vector2i.DOWN, "the stairs lead out to the gate")
	w.dungeons.enter(gate)
	w.caves.toggle()
	_check(w.world_to_cell(w.player.position) == gate + Vector2i.DOWN, "so does the key for up")
	w.dungeons.enter(gate)


func _walls() -> void:
	var plan: DungeonPlan = w.dungeons.here()
	var wall: Vector2i = plan.stairs + Vector2i.UP * 2
	w.inventory.add("steel_pickaxe", 1)
	for i in 40:
		w._gathering.strike(wall, true)
	_check(w.get_tile(wall) == w.T.CAVE_WALL, "no pick gets through its walls")
	w.creative.costless = false
	_check(w.building.why_not("wall", plan.stairs + Vector2i(0, 2)) != "" and w.blocks.why_not("stone_block", plan.stairs + Vector2i(0, 2)) != "", "nobody builds here")
	_check(w.building.why_not("torch", plan.stairs + Vector2i(1, 1)) != load("res://building.gd").NOT_IN_DUNGEONS, "but a torch may stand")


func _room_of(plan: DungeonPlan, key: String) -> Vector2i:
	for place: Vector2i in plan.rooms:
		if plan.rooms[place]["key"] == key:
			return place
	return Vector2i.MAX


## A free tile of a room that is as far as it can be from where its guards stand.
func _spot(plan: DungeonPlan, place: Vector2i) -> Vector2i:
	var best := Vector2i.MAX
	var far := -1.0
	for cell: Vector2i in plan.tiles:
		if plan.tiles[cell] == "CAVE_FLOOR" and plan.room_at(cell) == place:
			var near := 99.0
			for guard: Vector2i in plan.rooms[place]["guards"]:
				near = minf(near, Vector2(guard - cell).length())
			if near > far:
				far = near
				best = cell
	return best


func _clear(place: Vector2i) -> int:
	w.dungeons.advance(0.1)
	w.dungeons.advance(0.5)
	var count: int = w.dungeons._awake[place]["left"] if w.dungeons._awake.has(place) else 0
	for i in 6:
		if w.dungeons._awake.has(place):
			for one in w.dungeons._awake[place]["who"].duplicate():
				if is_instance_valid(one):
					one.hurt(9999)
		await create_timer(0.1).timeout
		w.dungeons.advance(0.01)
	return count


func _key_rooms() -> void:
	w.stats.invincible = true
	w.animals.enabled = true
	var plan: DungeonPlan = w.dungeons.here()
	var was: Dictionary = w.dungeons.state(DungeonGenerator.area_of(plan.corner))
	var place := _room_of(plan, "copper")
	var chest: Vector2i = plan.rooms[place]["chest"]
	var copper: Vector2i = plan.doors.find_key("copper")
	w.caves.interact(copper)
	_check(w.get_tile(copper) == _type("COPPER_LOCK"), "the copper door is locked")
	_stand(_spot(plan, place))
	w.caves.interact(chest)
	_check(w.get_tile(chest) == _type("KEY_CHEST") and was["keys"].is_empty(), "its chest stays shut while there are guards")
	var guards: int = await _clear(place)
	_check(guards == plan.rooms[place]["guards"].size() and guards > 0, "%d guards stand up when you come in" % guards)
	_check(place in was["beaten"], "the room is beaten when they have fallen")
	w.caves.interact(chest)
	_check("copper" in was["keys"] and w.get_tile(chest) == _type("KEY_CHEST_OPEN"), "the copper key is yours")
	w.dungeons.advance(0.1)
	w.dungeons.advance(0.5)
	_check(not w.dungeons._awake.has(place), "beaten guards stay down")
	w.caves.interact(copper)
	_check(w.get_tile(copper) == w.T.CAVE_FLOOR, "the copper door opens")
	w.caves.interact(plan.doors.find_key("silver"))
	_check(w.get_tile(plan.doors.find_key("silver")) == _type("SILVER_LOCK"), "and the silver one doesn't")
	await process_frame
	_check(w.hud.find_children("*", "DungeonKeys", true, false).size() == 1 and w.hud.find_children("*", "DungeonKeys", true, false)[0].visible, "the keys show under the map")


func _traps() -> void:
	var plan: DungeonPlan = w.dungeons.here()
	w.stats.invincible = false
	w.animals.enabled = false
	var cell: Vector2i = plan.spikes.keys()[0]
	_stand(cell)
	w.player._invulnerable = 0.0
	w.dungeons._hurt = 0.0
	var before: float = w.stats.health
	var hurt_at := -1.0
	var out := 0
	for i in 52:
		w.dungeons.advance(0.05)
		w.player._invulnerable = 0.0
		out += 1 if w.dungeons.are_out(plan, cell) else 0
		if w.stats.health < before and hurt_at < 0.0:
			hurt_at = w.dungeons._round(plan, cell)
	_check(hurt_at >= 1.75 and out > 8 and out < 20, "spikes hurt when they are out, and only then")
	_check(w.stats.health < before and w.stats.last_cause == "trap", "and it was a trap")
	w.stats.health = w.stats.max_health if "max_health" in w.stats else 100.0
	var statue: Vector2i = plan.statues.keys()[0]
	_stand(_spot(plan, plan.room_at(statue)))
	var shots := 0
	for i in 60:
		w.dungeons.advance(0.05)
	for one in w.get_children():
		shots += 1 if _is_shot(one) else 0
	_check(shots > 0, "the statues of a room shoot: %d" % shots)
	w.stats.invincible = true
	for one in w.get_children():
		if _is_shot(one):
			one.queue_free()
	w.animals.enabled = true


func _is_shot(one: Node) -> bool:
	return one.get_script() != null and one.get_script().get_global_name() == &"Projectile"


func _boss() -> void:
	var plan: DungeonPlan = w.dungeons.here()
	var was: Dictionary = w.dungeons.state(DungeonGenerator.area_of(plan.corner))
	_stand(plan.lair + Vector2i(0, 5))
	w.dungeons.advance(0.1)
	_check(w.bosses.alive() and w.bosses.boss.def["id"] == "tide_priest", "the high priest waits in its hall")
	_stand(plan.stairs + Vector2i.DOWN)
	w.dungeons.advance(0.1)
	var entry: Variant = plan.room_at(plan.stairs + Vector2i.DOWN)
	_check(entry != null, "the stairs stand in a room")
	_check(not w.bosses.alive(), "it stays behind when you run")
	await process_frame
	_stand(plan.lair + Vector2i(0, 5))
	w.dungeons.advance(0.1)
	_check(w.bosses.alive(), "and is there again when you come back")
	_check(w.get_tile(plan.hoard) == w.T.CAVE_FLOOR and w.get_tile(plan.out) == w.T.CAVE_FLOOR, "its treasure is nowhere to be seen")
	var had: int = w.inventory.count("tide_amulet")
	for i in 30:
		if w.bosses.alive():
			w.bosses.boss.hurt(5000)
			await create_timer(0.1).timeout
	_check(not w.bosses.alive() and was["won"] > 0, "it can be beaten")
	await create_timer(0.3).timeout
	_check(w.inventory.count("tide_amulet") == had + 1, "it gives its amulet")
	_check(w.get_tile(plan.hoard) == w.T.CAVE_CHEST and w.get_tile(plan.out) == _type("DUNGEON_STAIRS"), "its hoard and stairs out appear")
	_check(w.dungeons.loot_of(plan.hoard) == "temple_hoard" and w.dungeons.loot_of(plan.hoard + Vector2i.ONE) == "temple_chest", "and the hoard is better than other chests")
	var gold: int = w.inventory.count("gold_ingot")
	w.caves.interact(plan.hoard)
	await create_timer(0.3).timeout
	_check(w.inventory.count("gold_ingot") > gold, "there is gold in it")
	w.dungeons.advance(0.1)
	_check(not w.bosses.alive(), "the priest does not come back")
	_check(w.bosses.offering("tide_priest").is_empty(), "and no bait calls it elsewhere")


func _saved() -> void:
	var plan: DungeonPlan = w.dungeons.here()
	var area := DungeonGenerator.area_of(plan.corner)
	var was: Dictionary = state.dungeons[area].duplicate(true)
	_stand(plan.stairs + Vector2i.DOWN)
	_check(w._saver.save(), "a world with a dungeon is saved")
	w.queue_free()
	await process_frame
	await process_frame
	_check(state.load_game() == "", "and loaded")
	state.pending_load = true
	await _start()
	_check(state.dungeons.get(area, {}) == was, "keys, rooms and victory are still known")
	_check(w.level == Levels.DUNGEONS and w.dungeons.here() != null and w.get_tile(plan.doors.find_key("copper")) == w.T.CAVE_FLOOR and w.get_tile(plan.hoard) == w.T.CAVE_CHEST_OPEN, "you are where you were, and its doors stay open")
	_check(DungeonGenerator.area_of(w.dungeons.door_of(area)) == area, "the way out is still known")


func _wakes_up() -> void:
	var plan: DungeonPlan = w.dungeons.here()
	var area := DungeonGenerator.area_of(plan.corner)
	var gate: Vector2i = w.dungeons.door_of(area)
	w.dungeons.leave()
	w.dungeons.enter(gate)
	_check(w.get_tile(plan.doors.find_key("copper")) == w.T.CAVE_FLOOR and w.dungeons.rests(area) > 0, "a beaten dungeon rests")
	w.dungeons.leave()
	w.clock.day += int(Balance.num("dungeons", "rest_days"))
	w.dungeons.enter(gate)
	var chest: Vector2i = plan.rooms[_room_of(plan, "copper")]["chest"]
	_check(w.get_tile(plan.doors.find_key("copper")) == _type("COPPER_LOCK") and w.get_tile(chest) == _type("KEY_CHEST") and w.get_tile(plan.hoard) == w.T.CAVE_FLOOR, "after many days it is as it was")
	_check(w.dungeons.state(area)["keys"].is_empty() and w.dungeons.state(area)["won"] == 0 and w.dungeons.state(area)["door"] == gate, "and its keys are back in their chests")


func _damaged() -> void:
	_check(SaveSystem._are_dungeons([]) and SaveSystem._are_dungeons(load("res://dungeons.gd").to_rows()), "what is saved can be read")
	for bad: Variant in [5, [[1, 2]], [[0, 0, 0, 0, 0, "x", [], 0]], [[0, 0, 0, 0, 0, [], [[1]], 0]], [[0, 0, 0, 0, 0, [], [], "x"]]]:
		_check(not SaveSystem._are_dungeons(bad), "a damaged one is noticed: %s" % [bad])


func _creative() -> void:
	w.dungeons.leave()
	for id: String in ["old crypt", "clockwork vault"]:
		_check(w.creative.find_site(id), "travel finds the nearest %s" % id)
	_check(w.dungeons.enter_nearest(w.world_to_cell(w.player.position)) and w.dungeons.here() != null, "creative mode puts you into the nearest dungeon")
	w.dungeons.take_key("bone")
	w.dungeons.start_over()
	_check(w.dungeons.here() != null and w.dungeons.state(DungeonGenerator.area_of(w.dungeons.here().corner))["keys"].is_empty(), "and wakes it up again")
	w.dungeons.leave()
	_check(w.level != Levels.DUNGEONS, "from there you get out too")
	# The crypt: through its door and back.
	_check(w.creative.find_site("old crypt"), "back to the crypt")
	await process_frame
	var here: Vector2i = w.world_to_cell(w.player.position)
	var site: Dictionary = {}
	for one: Dictionary in w.landmarks.sites:
		if one["type"] == "old crypt" and (Vector2(Levels.flat(one["cell"]) - Levels.flat(here))).length() < 8.0:
			site = one
	_check(not site.is_empty() and w.landmarks.places.is_usable(site), "its door can be used")
	if not site.is_empty():
		w.landmarks.places.use(site)
		_check(w.dungeons.here() != null and w.dungeons.here().kind["id"] == "forgotten crypt", "it leads into the forgotten crypt")
		w.dungeons.leave()
		_check(w.level == Levels.of(site["cell"]) and Vector2(w.world_to_cell(w.player.position) - site["cell"]).length() < 4.0, "and its stairs lead back to the door")


func _older_world() -> void:
	var was: int = CaveGenerator.rules
	CaveGenerator.rules = 20
	_check(w.map.generator.dungeons().kind_in(Vector2i(3, 3)).is_empty() and w.map.generator.dungeons().kind_in(Vector2i(0, 1)).is_empty(), "older worlds have none")
	CaveGenerator.rules = was
