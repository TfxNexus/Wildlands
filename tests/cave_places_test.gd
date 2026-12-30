extends SceneTree
## Two special places for every region underground (2.7, D-122).
##   godot --headless --path . -s tests/cave_places_test.gd

const AREAS := 13      # each way

var state: Node
var w: Node2D
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failed += 1


func _run() -> void:
	state = root.get_node("GameState")
	SaveSystem.base = "user://test_places_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_places.cfg"
	Totals.path = "user://test_places_totals.json"
	Drops.instant = true
	_data()
	_land()
	_older()
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.spawner.enabled = false
	w.animals.enabled = false
	w.water_life.enabled = false
	w.survival.set_process(false)
	await _visit()
	_furniture()
	_guards()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	quit(mini(failed, 1))


func _data() -> void:
	print("Data")
	var tables: Dictionary = ItemDefs.load_json("res://data/drops.json")["tables"]
	var kinds: Array = ItemDefs.load_json("res://data/creatures.json").map(func(d: Dictionary) -> String: return d["id"])
	for region: String in CaveRegions.NAMES + CaveRegions.DEEP_NAMES:
		_check(CavePlaces.all().filter(func(d: Dictionary) -> bool: return d["region"] == region).size() == 2, "%s has two" % region)
	for def: Dictionary in CavePlaces.all():
		var letters := "".join(def["rows"])
		var good: bool = tables.has(def["chest"]) and def["guard"] in kinds and letters.contains("X") and letters.contains(CavePlaces.CHEST) and letters.contains(CavePlaces.GUARD)
		for row: String in def["rows"]:
			good = good and row.length() == String(def["rows"][0]).length()
		for letter in letters:
			good = good and (letter == " " or TileDefs.names().has(CavePlaces.tile_for(def["id"], letter, "PALE_CAP", "COAL")))
		_check(good, "%s: %s, %s" % [def["id"], def["thing"], def["guard"]])


func _land() -> void:
	print("In the land")
	CaveGenerator.rules = SaveSystem.WORLD_GEN
	var map := EndlessGenerator.new(12345, SaveSystem.WORLD_GEN)
	for level in [-1, -2]:
		var start := Time.get_ticks_msec()
		var found := {}
		var bare := 0
		var shut: Array[String] = []
		var wrong := 0
		for x in range(-AREAS, AREAS):
			for y in range(-AREAS, AREAS):
				var corner := Levels.on(Vector2i(x, y) * CavePlaces.AREA, level)
				var place := map.places_of(corner).in_area(CavePlaces.area_of(corner))
				var old := CaveGenerator.kind_in(12345, CavePlaces.area_of(corner))
				if place.is_empty():
					bare += int(old == "" or level == -2 and old == "mine")
					continue
				var id: String = place["def"]["id"]
				found[id] = found.get(id, 0) + 1
				var chest := CavePlaces.cells_of(place, CavePlaces.CHEST)[0]
				wrong += int(map.tile_at(chest) != TileDefs.id_of("CAVE_CHEST"))
				if found[id] <= 3 and not _leads_out(map, chest + Vector2i.DOWN, Rect2i(place["at"], CavePlaces.size_of(place["def"])).grow(2)):
					shut.append("%s %s" % [id, Levels.flat(place["at"])])
		print("       %s, %d areas without (%d ms)" % [found, bare, Time.get_ticks_msec() - start])
		_check(found.size() >= (10 if level == -1 else 8), "level %d: %d kinds of place" % [level, found.size()])
		_check(wrong == 0, "every chest is there")
		_check(bare < AREAS * AREAS, "most areas have something (%d of %d have nothing)" % [bare, AREAS * AREAS * 4])
		_check(shut.is_empty(), "you can walk out of all of them %s" % [shut])


## Is there a way from a cell to anywhere outside a box?
func _leads_out(map: EndlessGenerator, from: Vector2i, box: Rect2i) -> bool:
	var seen := {from: true}
	var next: Array[Vector2i] = [from]
	while not next.is_empty():
		var cell: Vector2i = next.pop_back()
		if not box.has_point(cell):
			return true
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not seen.has(cell + step) and TileDefs.is_walkable(map.tile_at(cell + step)):
				seen[cell + step] = true
				next.append(cell + step)
	return false


func _older() -> void:
	print("Older worlds")
	CaveGenerator.rules = 12
	var map := EndlessGenerator.new(12345, 12)
	var none := true
	for x in range(-AREAS, AREAS):
		for level in [-1, -2]:
			var corner := Levels.on(Vector2i(x, 2) * CavePlaces.AREA, level)
			none = none and map.places_of(corner).in_area(CavePlaces.area_of(corner)).is_empty()
	_check(none, "their caves have none")


func _here() -> Vector2i:
	return w.world_to_cell(w.player.position)


func _visit() -> void:
	print("Visiting")
	for def: Dictionary in CavePlaces.all():
		var start := Time.get_ticks_msec()
		var there: bool = def["id"] in w.creative.sites() and w.creative.find_site(def["id"])
		var took := Time.get_ticks_msec() - start
		await process_frame
		if not there:
			_check(false, "creative finds the " + def["id"])
			continue
		var place: Array = w.caves.place_at(_here())
		_check(not place.is_empty() and place[0] == def["id"] and w.caves._place == def["id"], "creative goes to the %s (%d ms) %s" % [def["id"], took, "" if place.size() > 0 and place[0] == def["id"] and w.caves._place == def["id"] else "but %s %s %s" % [_here(), place, w.caves._place]])
		_check(w.caves._loot_of(_here()) == def["chest"], "  its chest holds what the region has")
		var chest := _here() + Vector2i.UP
		_check(w.caves.interact(chest) and w.get_tile(chest) == w.T.CAVE_CHEST_OPEN, "  and opens")


func _furniture() -> void:
	print("What stands there")
	w.creative.find_site("old forge")
	var anvil := _look_for("ANVIL")
	_check(anvil != Vector2i.MAX and w.data.at(anvil) == [w.T.CAVE_FLOOR, -1, TileDefs.id_of("ANVIL")], "an anvil on the cave floor")
	var before: int = w.inventory.count("anvil")
	for i in 12:
		w.building.strike(anvil)
	_check(w.inventory.count("anvil") == before + 1 and w.get_tile(anvil) == w.T.CAVE_FLOOR, "you can take it, once")
	_check(w.data.places.has(anvil), "and it stays gone")
	w.set_tile(anvil, TileDefs.id_of("ANVIL"))
	_check(not w.data.places.has(anvil), "putting it back is as if nothing happened")
	var thing := _look_for("GREAT_FORGE")
	w._gathering.strike(thing)
	_check(w.get_tile(thing) == TileDefs.id_of("GREAT_FORGE") and not w.is_open(thing + Vector2i.LEFT) and not w.is_open(thing + Vector2i.UP), "the forge itself stays and takes up its room")


func _look_for(tile: String) -> Vector2i:
	for x in range(-9, 10):
		for y in range(-9, 10):
			if w.get_tile(_here() + Vector2i(x, y)) == TileDefs.id_of(tile):
				return _here() + Vector2i(x, y)
	return Vector2i.MAX


func _in_vault() -> Array:
	return w.animals.animals().filter(func(a: Animal) -> bool:
		var place: Array = w.caves.place_at(w.cell_of(a))
		return not place.is_empty() and place[0] == "vault" and CavePlaces.area_of(w.cell_of(a)) == CavePlaces.area_of(_here()))


func _guards() -> void:
	print("Guards")
	w.creative.find_site("vault")
	for one: Node in w.animals.animals():
		one.free()
	w.animals._animals.clear()
	var guards := PlaceGuards.new(w)
	guards.update(1.0)
	_check(w.animals.animals().is_empty(), "nobody while creatures are switched off")
	w.animals.enabled = true
	guards.update(1.0)
	var there := _in_vault()
	_check(there.size() == 2 and there.all(func(a: Animal) -> bool: return a.def["id"] == "stone_guard" and a.asleep), "two guards sleep in the vault %s" % [there.map(func(a: Animal) -> String: return "%s %s" % [w.cell_of(a), a.asleep])])
	var many: int = w.animals.animals().size()
	guards.update(1.0)
	_check(w.animals.animals().size() == many, "no more of them while you stay")
	w.animals.enabled = false
	for one: Node in w.animals.animals():
		one.free()
	w.animals._animals.clear()
	for x in range(-13, 14):
		for y in range(-10, 11):
			w.caves.interact(_here() + Vector2i(x, y)) if w.get_tile(_here() + Vector2i(x, y)) == w.T.CAVE_CHEST else null
	w.animals.enabled = true
	PlaceGuards.new(w).update(1.0)
	_check(_in_vault().is_empty(), "and none once the chests are open")
