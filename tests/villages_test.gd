extends SceneTree
## Villages and the roads between them (2.8, D-128).
##   godot --headless --path . -s tests/villages_test.gd

const WAYS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const SIZE := 64

var state: Node
var w: Node2D
var v: RefCounted            # villages.gd
var roads: RefCounted
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failed += 1


func _run() -> void:
	state = root.get_node("GameState")
	SaveSystem.base = "user://test_villages_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://test_villages.cfg"
	Totals.path = "user://test_villages_totals.json"
	Drops.instant = true
	_data()
	await _start()
	_keys()
	var one: Dictionary = _planned()
	await _built(one)
	var laid: Dictionary = _roads()
	await _together(one)
	await _signs(one)
	await _saving(one)
	await _again(one, laid)
	await _older()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	quit(mini(failed, 1))


func _start() -> void:
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.spawner.enabled = false
	w.animals.enabled = false
	w.water_life.enabled = false
	w.clock.running = false
	w.set_process(false)
	w.people.set_process(false)
	w.player.set_physics_process(false)
	v = w.landmarks.villages
	roads = w.landmarks.roads


func _stop() -> void:
	w.queue_free()
	for i in 3:
		await process_frame


func _data() -> void:
	print("What is written down")
	var data: Dictionary = load("res://villages.gd").data()
	var bad := []
	for land: String in Landmarks_FLOOR():
		var rule: Dictionary = data["lands"].get(land, {})
		if rule.is_empty() or rule["names"].size() < 9 or rule["people"].size() < 4 or not "trader" in rule["people"]:
			bad.append(land)
			continue
		for id: String in rule["people"]:
			if load("res://homes.gd").person(id).is_empty():
				bad.append(id)
		for piece: String in rule["extra"] + [rule["path"], rule["cover"]]:
			if not TileDefs.has_name(piece):
				bad.append(piece)
		if rule["roof"] != "wood" and not ItemDefs.has_item(rule["roof"]) or rule["walls"] != "wood" and not TileDefs.has_name(String(rule["walls"]).to_upper() + "_WALL"):
			bad.append(land + " house")
	_check(bad.is_empty(), "every land has its people, houses and names %s" % ("" if bad.is_empty() else str(bad)))
	var wide: int = String(data["square"][0]).length()
	_check(data["square"].all(func(row: String) -> bool: return row.length() == wide), "the square is a square")


func Landmarks_FLOOR() -> Array:
	return ["beach", "grassland", "forest", "desert", "snow", "swamp", "mountains"]


func _keys() -> void:
	var good := true
	for area: Vector2i in [Vector2i.ZERO, Vector2i(-7, 3), Vector2i(500, -200)]:
		for number: int in [0, 5, 20, 40]:
			good = good and v.area_of(v.key_of(area, number)) == area and v.key_of(area, number) != area
		good = good and v.area_of(area) == area
	_check(good, "every home of a village has a key of its own, and leads back to its area")


func _planned() -> Dictionary:
	print("Where they are")
	var start: Vector2i = w.map.spawn
	var found: Array = v.near(start, 4, 1)
	_check(found.size() >= 3, "%d around the start: %s" % [found.size(), ", ".join(found.map(func(one: Dictionary) -> String: return one["name"]))])
	var names := {}
	for one: Dictionary in found:
		names[one["name"]] = true
	_check(names.size() == found.size(), "each with a name of its own")
	var bad := []
	for one: Dictionary in found:
		var boxes: Array = [one["box"]]
		var level: int = w.heights.at(one["middle"])
		var rule: Dictionary = v.data()["lands"][one["biome"]]
		if one["homes"].size() < 3:
			bad.append("too small")
		for key: Vector2i in one["homes"]:
			var made: Dictionary = w.landmarks.homes.all[key]
			if boxes.any(func(box: Rect2i) -> bool: return box.grow(1).intersects(made["box"])):
				bad.append("too close")
			boxes.append(made["box"])
			if not made["person"] in rule["people"] or made["area"] != key or v.area_of(key) != one["area"]:
				bad.append("wrong one")
		for box: Rect2i in boxes:
			if not w.map.generator.heights.is_level(box) or w.map.generator.heights.at(box.position) != level:
				bad.append("not level")
			if not Rect2i(one["area"] * SIZE, Vector2i.ONE * SIZE).encloses(box.grow(1)):
				bad.append("outside")
			for x in range(box.position.x, box.end.x):
				for y in range(box.position.y, box.end.y):
					if w.map.generator.is_water(Vector2i(x, y)):
						bad.append("wet")
	_check(bad.is_empty(), "their houses fit the land, level and dry, and not into each other %s" % str(bad.slice(0, 4)))
	return found[0]


func _go(cell: Vector2i) -> void:
	w.player.position = w.cell_to_world(cell)
	w.player.camera.reset_smoothing()
	var still := 0   # a chunk whose hills are being worked out takes some calls
	for i in 2000:
		var loads: int = w.map.loads
		w.map.update(cell)
		still = still + 1 if w.map.loads == loads and w.landmarks._begun.is_empty() else 0
		if still > 250:
			break
	await process_frame


func _built(one: Dictionary) -> void:
	print("In %s" % one["name"])
	var middle: Vector2i = one["middle"] + Vector2i(1, 4)
	await _go(middle)
	_check(TileDefs.get_def(w.cover_at(middle))["name"] == v.data()["lands"][one["biome"]]["cover"], "you stand on its square")
	var seen := {middle: true}
	var queue: Array[Vector2i] = [middle]
	var land := Rect2i(one["area"] * SIZE, Vector2i.ONE * SIZE)
	while not queue.is_empty():
		var at: Vector2i = queue.pop_back()
		for way in WAYS:
			var next := at + way
			if land.has_point(next) and w._grid.has(next) and not seen.has(next) and w.is_open(next) and w.heights.joined(at, next):
				seen[next] = true
				queue.append(next)
	var bad := []
	for key: Vector2i in one["homes"]:
		var made: Dictionary = w.landmarks.homes.all[key]
		if not seen.has(made["door"]) or not seen.has(made["m"][0]):
			bad.append(made["person"])
	_check(bad.is_empty(), "you can walk to every door %s" % str(bad))
	var well := false
	for site: Dictionary in w.landmarks.sites:
		well = well or (site["type"] == "well" and one["box"].has_point(site["cell"]))
	_check(well, "there is a well")
	w.people.look_around(true)
	_check(w.hud._toast.text == one["name"], "its name: %s" % w.hud._toast.text)
	w.minimap.update()
	w.discoveries.look_around()
	var marks: Array = state.found.values().filter(func(place: Dictionary) -> bool: return place["name"] == one["name"])
	_check(marks.size() == 1 and marks[0]["type"] == "village", "it is on your map")
	w.hud.toast("")
	w.people.look_around(true)
	_check(w.hud._toast.text == "", "said once")


## All around the first village: every area that its roads run through.
func _roads() -> Dictionary:
	print("Roads")
	var block: Vector2i = v.block_of(v.block_of(Vector2i.ZERO))
	var start := Vector2i((Vector2(w.map.spawn) / SIZE).floor())
	block = v.block_of(start)
	var routes := []
	for x in range(-1, 2):
		for y in range(-1, 2):
			for side: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				var way: Array = roads._route(block + Vector2i(x, y), side)
				if not way.is_empty():
					routes.append(way)
	_check(routes.size() >= 2, "%d roads between villages" % routes.size())
	routes.sort_custom(func(a: Array, b: Array) -> bool: return a.size() < b.size())
	var laid := {}
	var joined := 0
	var met := 0
	var bad := []
	for way: Array in routes.slice(0, 3):
		for area: Vector2i in way:
			w.landmarks.plan_region(area * 4)
			laid[area] = true
		for i in way.size() - 1:
			var side: Vector2i = way[i + 1] - way[i]
			var here: Vector2i = roads.meeting(way[i], side)
			var there: Vector2i = roads.meeting(way[i + 1], -side)
			if here == roads.NOWHERE or there == roads.NOWHERE:
				if here != there:
					bad.append("half a meeting")
				continue
			if there != here + side:
				bad.append([way[i], here, there])
			met += 1
			joined += int(roads.cells.has(here) and roads.cells.has(there))
	_check(bad.is_empty() and met > 3, "neighbours meet at the same spot %s" % str(bad))
	_check(joined >= met * 0.7, "%d of %d borders have road on both sides" % [joined, met])
	var wrong := []
	var bridges := 0
	for cell: Vector2i in roads.cells:
		var type: int = w.landmarks._cleared[cell]
		var def := TileDefs.get_def(type)
		if def.has("span"):
			bridges += 1
			var ways: Array = [Vector2i.LEFT, Vector2i.RIGHT] if def["span"] == "east" else [Vector2i.UP, Vector2i.DOWN]
			for way: Vector2i in ways:   # it goes on, over land or water, at the same height
				if not roads.cells.has(cell + way) or w.heights.at(cell + way) != w.heights.at(cell):
					wrong.append(cell)
		elif def["name"] != "DIRT" or w.map.generator.is_water(cell) or w.landmarks.blocks(cell) or w.map.generator.heights.is_face(cell):
			wrong.append(cell)
	_check(wrong.is_empty(), "%d tiles of road, %d of them bridges, none through a wall or a cliff %s" % [roads.cells.size(), bridges, str(wrong.slice(0, 4))])
	return {"areas": laid.keys(), "cells": roads.cells.duplicate()}


func _together(one: Dictionary) -> void:
	print("Noon")
	w.clock.set_clock(3, 0.52)
	await _go(one["middle"] + Vector2i(1, 4))
	w.people.look_around(true)
	var spots := {}
	var here: Array = w.people.all().filter(func(p: Node2D) -> bool: return one["homes"].has(p.home.get("area", null)))
	for p: Node2D in here:
		p.set_physics_process(false)
		p.place_now()
		spots[w.world_to_cell(p.position)] = true
	_check(here.size() == one["homes"].size() and spots.size() == mini(here.size(), 8) \
		and spots.keys().all(func(cell: Vector2i) -> bool: return one["box"].has_point(cell)), "all %d of them meet at the square" % here.size())
	var stuck := []
	var before := Time.get_ticks_usec()
	for p: Node2D in here:
		p.position = w.cell_to_world(p.home["door"])
		p._grid = null
		if p._find_path(p.home["m"][0]).is_empty():
			stuck.append(p.def["id"])
	_check(stuck.is_empty(), "and find the way there from home, %.1f ms each %s" % [(Time.get_ticks_usec() - before) / 1000.0 / here.size(), str(stuck)])


func _signs(one: Dictionary) -> void:
	print("Signposts and what is theirs")
	var lamp := Vector2i.MAX
	var homes: RefCounted = w.landmarks.homes
	for x in one["box"].size.x:
		for y in one["box"].size.y:
			var cell: Vector2i = one["box"].position + Vector2i(x, y)
			if TileDefs.get_def(w.get_tile(cell)).has("lamp"):
				lamp = cell
	_check(lamp != Vector2i.MAX and homes.forbids(lamp) and one["name"] in w.hud._toast.text, "you leave their lamps alone: %s" % w.hud._toast.text)
	var sign := Vector2i.MAX
	for cell: Vector2i in state.places:
		if WorldData.top(state.places[cell]) == TileDefs.id_of("SIGNPOST"):
			sign = cell
	_check(sign != Vector2i.MAX and homes.is_theirs(sign), "there are signposts by the road")
	await _go(sign + Vector2i.DOWN)
	_check(w.building.interact(sign) and " steps " in w.hud._toast.text, w.hud._toast.text.replace("\n", ", "))
	var mine := Vector2i.MAX
	await _go(one["middle"] + Vector2i(1, 4))
	for reach in range(3, 20):
		var cell: Vector2i = one["middle"] + Vector2i(-reach, reach)
		if w.building.why_not("signpost", cell) == "":
			mine = cell
			break
	w.inventory.add("signpost", 1)
	w.building.put("signpost", mine)
	_check(w.get_tile(mine) == TileDefs.id_of("SIGNPOST") and w.building.interact(mine) and one["name"] in w.hud._toast.text, "you can put up your own: %s" % w.hud._toast.text.replace("\n", ", "))


func _saving(one: Dictionary) -> void:
	print("Saving")
	var key: Vector2i = one["homes"][1]
	var who: Node2D = null
	w.people.look_around(true)
	for p: Node2D in w.people.all():
		if p.home.get("area", null) == key:
			who = p
	w.favors.notes(who)["points"] = 45
	var gone: Vector2i = Vector2i.MAX
	for cell: Vector2i in w.landmarks.homes.all[key]["places"]:
		if TileDefs.get_def(w.get_tile(cell)).get("furniture", "") == "stool":
			gone = cell
	state.creative = true
	w.set_tile(gone, w.data.below_top(gone))
	state.creative = false
	var places: int = state.places.size()
	_check(w._saver.save(), "saved")
	await _stop()
	_check(state.load_game() == "" and state.places.size() == places, "and loaded")
	state.pending_load = true
	await _start()
	var again: Array = v.near(w.world_to_cell(w.player.position), 1, 1)
	_check(not again.is_empty() and again[0]["homes"] == one["homes"] and again[0]["name"] == one["name"], "the village is where it was")
	await _go(one["middle"] + Vector2i(1, 4))
	_check(TileDefs.get_def(w.get_tile(gone)).get("furniture", "") != "stool", "nothing is built twice")
	w.people.look_around(true)
	for p: Node2D in w.people.all():
		if p.home.get("area", null) == key:
			who = p
	_check(is_instance_valid(who) and w.favors.hearts(who) == 2, "and its people know you")
	_check(w.landmarks.homes.in_area(one["area"]).size() == one["homes"].size(), "all of them at home")
	w.player.position = w.cell_to_world(Vector2i(one["middle"]) + Vector2i(60, 0))
	_check(w.creative.find_site("village") and v.near(w.world_to_cell(w.player.position), 1)[0]["middle"].distance_to(w.world_to_cell(w.player.position)) < 24, "creative mode takes you to one")
	_check(w.landmarks.homes.door_of(key) == w.landmarks.homes.all[key]["door"], "a request finds the way back to them")


## The same seed, looked at in another order.
func _again(one: Dictionary, laid: Dictionary) -> void:
	print("The same for everyone")
	await _stop()
	state.new_run()
	await _start()
	var areas: Array = laid["areas"]
	areas.reverse()
	for area: Vector2i in areas:
		w.landmarks.plan_region(area * 4)
	var same := true
	for cell: Vector2i in laid["cells"]:
		if areas.has(Vector2i((Vector2(cell) / SIZE).floor())):
			same = same and roads.cells.has(cell)
	_check(same, "the roads don't depend on where you went first")
	w.landmarks.plan_home(one["area"])
	_check(v.all[one["area"]]["homes"] == one["homes"] and v.all[one["area"]]["box"] == one["box"], "nor do the villages")


func _older() -> void:
	print("Older worlds")
	await _stop()
	SaveSystem.new_gen = 14
	state.new_run()
	await _start()
	_check(state.world_gen == 14 and v.near(w.map.spawn, 3, 1).is_empty() and roads.sides(Vector2i.ZERO).is_empty(), "stay as they are")
	SaveSystem.new_gen = SaveSystem.WORLD_GEN
	await _stop()
