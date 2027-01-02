extends SceneTree
## Building plans (2.6, D-112): the twelve, what they cost, crafted things, turning, building,
## undo, and copies of your own.
## Run: godot --headless --path . -s tests/plans_test.gd

var _failed := 0
var w: Node2D
var state: Node
var here: Vector2i
var hammer: RefCounted
var plans: RefCounted
var drag: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _run() -> void:
	SaveSystem.base = "user://test_plans_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://plans_test_settings.cfg"
	Totals.path = "user://plans_test_totals.json"
	Drops.instant = true
	Blueprint.folder = "user://test_plans_blueprints"
	_forget_all()
	state = root.get_node("GameState")
	await _start()
	here = w.world_to_cell(w.player.position)
	_twelve()
	_paying()
	_turning()
	_where()
	_own()
	_strange()
	_bar()
	_forget_all()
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
	plans = hammer.plans
	drag = w.building.drag


func _forget_all() -> void:
	if DirAccess.dir_exists_absolute(Blueprint.folder):
		for file in DirAccess.get_files_at(Blueprint.folder):
			DirAccess.remove_absolute(Blueprint.folder.path_join(file))


## Open grass, only a hammer and these things in the bag, and the plans page open.
func _clear(items: Dictionary = {}) -> void:
	for all: Dictionary in [state.roofs, state.hung, state.turned]:
		all.clear()
	w.roofs.changed()
	w.player.position = w.cell_to_world(here)
	w.player.facing = Vector2i.UP
	var lawn := [w.T.GRASS, WorldData.NOTHING, WorldData.NOTHING]
	w.change_together(func() -> void:
		for x in range(-16, 17):
			for y in range(-16, 17):
				if w.data.at(here + Vector2i(x, y)) != lawn:   # only what changed: it is quicker
					w.set_place(here + Vector2i(x, y), lawn))
	for id: String in w.inventory.all().keys():
		w.inventory.remove(id, w.inventory.count(id))
	w.inventory.add("hammer", 1)
	w.inventory.select(0)
	for id: String in items:
		w.inventory.add(id, items[id])
	drag.cancel()
	drag._steps.clear()
	drag._house_for = []
	hammer._chosen = false
	hammer.turn_page(2)


## A right click with the plan in hand.
func _click() -> int:
	drag._house_for = []
	return drag.finish() if drag.start(w.controls.held_piece(), w.target_cell()) else -1


func _bag() -> Dictionary:
	return w.inventory.all().duplicate()


func _grass() -> bool:
	for x in range(-16, 17):
		for y in range(-16, 17):
			if w.get_tile(here + Vector2i(x, y)) != w.T.GRASS:
				return false
	return state.roofs.is_empty() and state.hung.is_empty()


func _twelve() -> void:
	print("The twelve")
	var old: Array = plans.ready_made().keys().filter(func(id: String) -> bool: return plans.ready_made()[id].has("found"))
	_check(plans.ready_made().size() == 18 and old.size() == 6, "twelve plans, and six old ones")
	_check(old.all(func(id: String) -> bool: return not id in plans.names()), "which you don't know yet")
	for id: String in old:
		state.plans[id] = true
	_check(old.all(func(id: String) -> bool: return id in plans.names()), "until you find them")
	Crafting.costless = true
	var rooms := {"hut": "bedroom", "cottage": "bedroom", "kitchen": "kitchen", "workshop": "workshop", "longhouse": "bedroom", "inn": "bedroom", "hall": "hall"}
	var of := ["", "granite", "brick", "birch"]
	for named: String in plans.ready_made():
		_clear()
		plans.pick(named)
		hammer.pick_kind(of[plans.names().find(named) % of.size()])
		var plan = plans.now()
		var size: Vector2i = plan.size
		var right: bool = drag.plan_problem() == "" and _click() > 0
		var from: Vector2i = plans.corner(here + Vector2i.UP, plan)
		for at: Vector2i in plan.things:
			if w.building.piece_at(from + at) != plan.things[at]:
				right = false
		for wall: Vector2i in plan.hung:
			if w.hangings.at(from + wall) != plan.hung[wall][0]:
				right = false
		var words := "%d x %d" % [size.x, size.y]
		for room: Array in plan.rooms():
			if not w.building.is_enclosed(from + room[0]) or not w.roofs.covers(from + room[0]) or not _can_leave(plan, room):
				right = false
		if rooms.has(named):
			var kinds: Array = w.rooms.look(from + plan.rooms()[0][0]).kinds
			words += ", a " + ", ".join(kinds)
			right = right and rooms[named] in kinds
		right = right and state.collected.has("blueprints:" + named)   # in the collection book
		_check(right, "%s (%s)" % [plan.title, words])
		w.building.drag.undo()
		if not _grass():
			_check(false, "undo leaves nothing of it")
	Crafting.costless = false
	state.plans.clear()
	plans.refresh()


## From every open tile of a room you can walk to a door.
func _can_leave(plan: RefCounted, room: Array) -> bool:
	var free := room.filter(func(at: Vector2i) -> bool: return not plan.things.has(at))
	var seen := {free[0]: true}
	var todo := [free[0]]
	var door := false
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for step: Vector2i in w.DIRS4:
			door = door or plan.kind_at(at + step) == "door"
			if at + step in free and not seen.has(at + step):
				seen[at + step] = true
				todo.append(at + step)
	return door and seen.size() == free.size()


func _paying() -> void:
	print("Paying")
	_clear({"wood": 99})
	plans.pick("hut")
	var price: int = plans.price(plans.now())["wood"]
	_check(plans.missing(plans.now()) == "bed", "it says that a bed would fit")
	var before := _bag()
	_check(_click() > 0 and w.inventory.count("wood") == 99 - price, "for the price it said (%d wood)" % price)
	_check(w.building.piece_at(here + Vector2i(-1, -3)) == "floor" and w.building.is_enclosed(here + Vector2i(0, -2)), "without the bed")
	_check(drag.undo() and _bag() == before and _grass(), "Ctrl+Z gives all of it back")
	w.inventory.add("bed", 2)
	state.bed = state.NO_BED
	before = _bag()
	_check(_click() > 0 and w.building.piece_at(here + Vector2i(-1, -3)) == "bed" and w.inventory.count("bed") == 1, "with a bed in your bag it is placed too")
	_check(state.bed == here + Vector2i(-1, -3), "and you will wake there")
	_check(drag.undo() and _bag() == before and state.bed == state.NO_BED, "and comes back")
	_clear({"stone": 99})
	plans.pick("cottage")
	_check(drag.plan_problem().begins_with("Needs") and drag.plan_problem().contains("log"), "stone alone doesn't make furniture (%s)" % drag.plan_problem())
	before = _bag()
	_check(_click() == 0 and _bag() == before and _grass(), "nothing half built")
	w.inventory.add("birch_log", 40)
	_check(_click() > 0 and w.building.piece_at(here + Vector2i(1, -5)) == "birch_bookshelf" and w.building.piece_at(here + Vector2i(0, -1)) == "granite_door", "stone walls, birch furniture")


func _turning() -> void:
	print("Turning")
	Crafting.costless = true
	for turns in 4:
		_clear()
		plans.pick("longhouse")
		hammer.pick_kind("")
		for i in turns:
			_check(w.furniture.turn(here + Vector2i.UP), "R") if i == 9 else w.furniture.turn(here + Vector2i.UP)
		var plan = plans.now()
		var many := _click()
		var from: Vector2i = plans.corner(here + Vector2i.UP, plan)
		var good: bool = many > 0 and plan.rooms().size() == 2
		for at: Vector2i in plan.things:
			good = good and w.building.piece_at(from + at) == plan.things[at]
			if w.furniture.turns(w.get_tile(from + at)) and w.furniture.way_of(from + at) != plan.way_of(at):
				good = false   # the preview showed something else
		_check(good, "%d times: %d x %d, as in the preview" % [turns, plan.size.x, plan.size.y])
	Crafting.costless = false


func _where() -> void:
	print("Where it goes")
	Crafting.costless = true
	for way: Vector2i in w.DIRS4:
		_clear()
		plans.pick("cottage")
		w.player.facing = way
		var plan = plans.now()
		var box := Rect2i(plans.corner(here + way, plan), plan.size)
		_check(box.has_point(here + way) and not box.has_point(here) and _click() > 0, "beyond the tile you point at, %s" % way)
	_clear()
	w.set_tile(here + Vector2i(1, -3), w.T.WATER)
	_check(drag.plan_problem() == "Not on water" and _click() == 0, "not in water")
	Crafting.costless = false


func _own() -> void:
	print("Your own")
	_clear({"stone": 99, "birch_log": 99, "torch": 3, "bed": 1, "storage": 1})
	plans.pick("cottage")
	hammer.pick_kind("granite")
	_click()
	var corner := here + Vector2i(-3, -6)
	w.furniture.face(here + Vector2i(-1, -2), 2)
	state.storage[here + Vector2i(2, -5)] = ChestSlots.empty()
	ChestSlots.add(state.storage[here + Vector2i(2, -5)], "berries", 5, 0)
	plans.pick("copy")
	_check(w.controls.held_piece() == "copy", "the copy tool")
	drag.start("copy", corner + Vector2i(-2, -3))
	drag.move(corner + Vector2i(9, 5))   # more than the house: the grass is left out
	drag.finish()
	_check(plans.chosen == "own:My building 1" and plans.names().size() == 14, "is on the bar, and chosen")
	var plan = plans.now()
	_check(plan.size == Vector2i(7, 6) and plan.roof == "granite_roof" and plan.hung.size() == 1 and plan.ways == {Vector2i(2, 4): 2}, "with its roof, its torch and the chair you turned")
	state.storage.clear()
	_clear({"stone": 99, "birch_log": 99, "bed": 1, "storage": 1, "torch": 1})
	plans.pick("own:My building 1")
	var before := _bag()
	_check(_click() > 0, "it can be built again")
	_check(w.furniture.way_of(here + Vector2i(-1, -2)) == 2 and w.hangings.at(here + Vector2i(-1, -1)) == "torch" and state.roofs.size() == 42 and state.storage.is_empty(), "the same in every way, but what was in the chest")
	_check(before["stone"] - w.inventory.count("stone") > 40 and w.inventory.count("bed") == 0, "and it costs as much")
	_check(drag.undo() and _bag() == before and _grass(), "undo")
	plans.pick("copy")
	drag.start("copy", here + Vector2i(1, 1))
	drag.finish()
	_check(plans.names().size() == 14, "one tile of grass is no building")
	plans.forget("own:My building 1")
	_check(plans.names().size() == 13 and Blueprint.own().is_empty() and plans.chosen in plans.names(), "thrown away")


func _strange() -> void:
	print("Files of others")
	_clear({"wood": 99})
	DirAccess.make_dir_recursive_absolute(Blueprint.folder)
	var good := {"version": 1, "name": "Odd", "size": [3, 1], "levels": [{"object": ["WALL", "TREE", "LADDER"], "ground": ["WATER", "", ""]}],
		"roof": ["wood", 7], "ways": [[0, 0, 99], ["x"], 5], "hung": [[0, 0, "sword", 1], [9, 9, "banner", 1], [0, 0, "banner", 77], {}]}
	var file := FileAccess.open(Blueprint.folder + "/odd.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(good))
	file.close()
	hammer.turn_page(2)
	_check(plans.names().has("own:Odd"), "one with odd things in it can be used")
	plans.pick("own:Odd")
	var plan = plans.now()
	_check(plan.things == {Vector2i.ZERO: "wall"} and plan.floors.is_empty() and plan.roof == "" and plan.hung == {Vector2i.ZERO: ["banner", 5]}, "only what a hammer can build")
	_check(_click() == 1 and w.get_tile(here + Vector2i.UP) == w.T.GRASS or w.inventory.count("wood") == 98, "no free water or trees")


func _bar() -> void:
	print("The bar")
	_clear({"wood": 50, "stone": 20})
	w.hud.quiet = false
	var bar: Control = null
	for child: Node in w.hud.find_children("*", "VBoxContainer", true, false):
		if child.get_script() == load("res://hammer_bar.gd"):
			bar = child
	plans.pick("hut")
	bar._process(0.0)
	_check(bar._plan_slots.size() == plans.names().size() and bar._plan_row.is_visible_in_tree() and not bar._shape_row.is_visible_in_tree(), "a picture for each")
	_check("32 oak log (50)" in bar._title.text and bar._lacks.visible and "bed" in bar._lacks.text, "%s | %s" % [bar._title.text, bar._lacks.text])
	bar._plan_slots["hall"].pressed.emit()
	bar._shown = []
	bar.refresh()
	_check(plans.chosen == "hall" and "Great hall" in bar._title.text, "click one")
	var widest := 0.0
	for named: String in plans.names():
		plans.pick(named)
		bar.refresh()
		bar.reset_size()
		widest = maxf(widest, bar.get_combined_minimum_size().x)
	_check(widest < 480.0, "it fits the smallest view (%d)" % widest)
	hammer.pick_shape("house")
	var seen := []
	for i in 3:
		hammer.turn_page()
		seen.append(hammer.page_of(hammer.shape))
	_check(seen == [1, 2, 0] and hammer.shape == "house", "V goes round the three pages")
	hammer.turn_page(2)
	plans.pick("hut")
	hammer.next_shape(-1)
	_check(plans.chosen == plans.names()[-1], "T goes through them")
