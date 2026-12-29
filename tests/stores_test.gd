extends SceneTree
## Building with what is in chests near you (2.6, D-114): what counts, what pays first, and undo.
## Run: godot --headless --path . -s tests/stores_test.gd

var _failed := 0
var w: Node2D
var state: Node
var here: Vector2i
var hammer: RefCounted
var drag: RefCounted
var stores: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _run() -> void:
	SaveSystem.base = "user://test_stores_save"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://stores_test_settings.cfg"
	Totals.path = "user://stores_test_totals.json"
	Drops.instant = true
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	for i in 3:
		await process_frame
	w.animals.set_process(false)
	w.spawner.set_process(false)
	w.creative.clear_enemies()
	w.survival.set_process(false)
	w.controls.mouse_aim = false
	state = root.get_node("GameState")
	hammer = w.building.hammer
	drag = w.building.drag
	stores = w.building.stores
	here = w.world_to_cell(w.player.position)
	_counting()
	_paying()
	_undoing()
	_houses()
	_floors()
	_bar()
	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


## Open grass, a hammer and these things in the bag, no chests.
func _clear(items: Dictionary = {}) -> void:
	for all: Dictionary in [state.roofs, state.hung, state.turned, state.storage]:
		all.clear()
	w.roofs.changed()
	w.player.position = w.cell_to_world(here)
	w.player.facing = Vector2i.UP
	var lawn := [w.T.GRASS, WorldData.NOTHING, WorldData.NOTHING]
	w.change_together(func() -> void:
		for x in range(-12, 13):
			for y in range(-12, 13):
				if w.data.at(here + Vector2i(x, y)) != lawn:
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
	hammer.turn_page(0)


func _chest(at: Vector2i, items: Dictionary, piece: String = "storage") -> Vector2i:
	w.set_tile(at, TileDefs.id_of(w.building.PIECES[piece]))
	state.storage[at] = ChestSlots.empty()
	for id: String in items:
		ChestSlots.add(state.storage[at], id, items[id], 0)
	return at


func _in(chest: Vector2i, id: String) -> int:
	return int(ChestSlots.totals(state.storage.get(chest, [])).get(id, 0))


func _build(piece: String, at: Vector2i, to: Vector2i = Vector2i.MAX) -> int:
	hammer.pick_shape(piece)
	if not drag.start(w.controls.held_piece(), at):
		return -1
	if to != Vector2i.MAX:
		drag.move(to)
	return drag.finish()


func _counting() -> void:
	print("What counts")
	_clear({"wood": 5})
	_chest(here + Vector2i(8, 0), {"wood": 40})
	_chest(here + Vector2i(-8, 8), {"wood": 7}, "birch_barrel")
	_chest(here + Vector2i(9, 0), {"wood": 100})
	_check(stores.count("wood") == 52, "chests and barrels within 8 tiles (%d)" % stores.count("wood"))
	w.player.position += Vector2(16, 0)
	_check(stores.count("wood") == 145, "one step on it is another lot")
	w.player.position = w.cell_to_world(here)
	w.inventory.select(3)
	_check(stores.count("wood") == 5 and hammer.stock("wood") == 5, "without the hammer in hand only your bag")
	w.inventory.select(0)
	_check(hammer.stock("wall") == 52, "enough for 52 walls")
	_chest(here + Vector2i(3, 3), {"stone": 400})
	_check(hammer.kind() == "", "the hammer begins with what you carry, not with the fullest chest")
	w.inventory.remove("wood", 5)
	_check(hammer.kind() == "granite" and hammer.kinds() == (["", "granite"] as Array[String]), "with an empty bag it takes what the chests have most of")


func _paying() -> void:
	print("Paying")
	_clear({"wood": 2})
	var one := _chest(here + Vector2i(4, 4), {"wood": 3, "berries": 6})
	var two := _chest(here + Vector2i(5, 4), {"wood": 3})
	_check(_build("wall", here + Vector2i(-2, -3), here + Vector2i(-1, -3)) == 2 and w.inventory.count("wood") == 0 and _in(one, "wood") == 3, "your bag pays first")
	_check(_build("wall", here + Vector2i(-2, -5), here + Vector2i(1, -5)) == 4 and _in(one, "wood") + _in(two, "wood") == 2 and _in(one, "berries") == 6, "then the chests")
	_check(_build("wall", here + Vector2i(-3, -7), here + Vector2i(3, -7)) == 2, "and not more than there is")
	_check(stores.count("wood") == 0 and not state.storage.has(two) and state.storage.has(one), "an empty chest is as good as new")
	_check(_build("wall", here + Vector2i(0, -9)) <= 0, "then there is none")


func _undoing() -> void:
	print("Undo")
	_clear({"wood": 2})
	var one := _chest(here + Vector2i(4, 4), {"wood": 5})
	_build("wall", here + Vector2i(-3, -3), here + Vector2i(3, -3))
	_check(not state.storage.has(one) and w.inventory.count("wood") == 0, "all used up")
	_check(drag.undo() and _in(one, "wood") == 5 and w.inventory.count("wood") == 2, "Ctrl+Z puts it back in the chest and the bag it came from")
	_build("wall", here + Vector2i(-3, -3), here + Vector2i(3, -3))
	w.set_tile(one, w.T.GRASS)
	_check(drag.undo() and w.inventory.count("wood") == 7 and not state.storage.has(one), "is the chest gone, then you get it")
	_clear()
	_chest(one, {"wood": 5})
	_build("wall", here + Vector2i(-3, -3), here + Vector2i(1, -3))
	state.storage[one] = ChestSlots.empty()
	ChestSlots.add(state.storage[one], "stone", 99 * 27, 0)
	_check(drag.undo() and w.inventory.count("wood") == 5 and _in(one, "stone") == 99 * 27, "is it full, then too")


func _houses() -> void:
	print("Houses, plans and roofs")
	_clear({"wood": 10})
	var one := _chest(here + Vector2i(6, 6), {"wood": 200, "bed": 1})
	drag._house_for = []
	hammer.pick_shape("house")
	var price: int = load("res://hammer.gd").house_price(drag.house_box(), "")["wood"]
	_check(hammer.house_problem(drag.house_box(), "") == "" and _build("house", w.target_cell()) > 0, "a house from a chest")
	_check(w.inventory.count("wood") == 0 and _in(one, "wood") == 210 - price, "for its price (%d)" % price)
	_check(drag.undo() and _in(one, "wood") == 200 and w.inventory.count("wood") == 10 and state.roofs.is_empty(), "and back, with the roof")
	hammer.turn_page(2)
	hammer.plans.pick("hut")
	_check(hammer.plans.missing(hammer.plans.now()) == "", "the bed in the chest will do")
	drag._house_for = []
	drag.start("plan", w.target_cell())
	_check(drag.finish() > 0 and _in(one, "bed") == 0 and w.building.piece_at(here + Vector2i(-1, -3)) == "bed", "a plan takes that too")
	_check(drag.undo() and _in(one, "bed") == 1 and _in(one, "wood") == 200, "and it goes back to bed in there")


func _floors() -> void:
	print("Upstairs and below")
	_clear()
	var one := _chest(here + Vector2i(7, 0), {"wood": 900})
	hammer.pick_shape("house")
	drag._house_for = []
	_build("house", here + Vector2i(0, -1))
	var had := _in(one, "wood")
	hammer.pick_shape("storey")
	var up: RefCounted = w.storeys.plan_of("storey", here + Vector2i(0, -3), "")
	_check(up.why == "" and w.storeys.build(here + Vector2i(0, -3), ""), "one more floor %s" % up.why)
	_check(_in(one, "wood") == had - int(up.price["wood"]), "from the chest (%d)" % up.price["wood"])
	_check(drag.undo() and _in(one, "wood") == had, "and back")
	hammer.pick_shape("cellar")
	var low: RefCounted = w.storeys.plan_of("cellar", here + Vector2i(0, -3), "")
	_check(low.why != "" and not low.why.begins_with("Needs"), "a cellar needs more than wood (%s)" % low.why)
	_chest(Levels.on(here + Vector2i(1, -3), 1), {"stone": 30})
	_check(stores.in_chests("stone") == 30, "a chest upstairs counts too")


func _bar() -> void:
	print("The bar")
	_clear({"wood": 5})
	_chest(here + Vector2i(4, 4), {"wood": 1400})
	w.hud.quiet = false
	var bar: Control = null
	for child: Node in w.hud.find_children("*", "VBoxContainer", true, false):
		if child.get_script() == load("res://hammer_bar.gd"):
			bar = child
	hammer.pick_shape("wall")
	bar._process(0.0)
	_check(bar._title.text == "Wall: 1 oak log, you have 5 + 1400 in chests", bar._title.text)
	_check((bar._kinds[""].get_node("Count") as Label).text == "999", "a number that fits its slot")
	state.storage.clear()
	bar._process(0.0)
	_check(bar._title.text == "Wall: 1 oak log, you have 5", bar._title.text)
