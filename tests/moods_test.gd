extends SceneTree
## How settlers feel, what they wish for, and leaving (3.0, D-141).
## Run: godot --headless --path . -s tests/moods_test.gd

const DAY := 240.0

var _failures := 0
var _world
var _state: Node
var _folk
var _moods: GDScript
var _town: Vector2i
var _here: Vector2i
var _bed: Vector2i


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


func _run() -> void:
	_state = root.get_node("GameState")
	_moods = load("res://moods.gd")
	SaveSystem.base = "user://moods_test"
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://moods_test.cfg"
	Totals.path = "user://moods_test_totals.json"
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
	_bed = _here + Vector2i(6, 0)
	_put(_bed, "BED")
	_put(_here + Vector2i(-6, 4), "STORAGE")
	_world.settlement.look(_town)
	_data()
	_feeling()
	_wishes()
	_eating()
	await _leaving()
	await _pages()
	_saving()
	SaveSystem.delete()
	print("RESULT: " + ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(_failures)


func _settler(person: String = "farmer") -> Dictionary:
	_state.folk.clear()
	_folk.homes.clear()
	_folk._enter(Vector2i(900000, 900000), person, "Ada", load("res://homes.gd").someone(load("res://homes.gd").person(person), func(salt: int) -> int: return salt * 7919)["look"], _town)
	_folk.look(_town)
	var one: Dictionary = _state.folk.values()[0]
	one["safe"] = true
	one["food"] = 100000.0
	one["job"] = "rest"
	return one


func _data() -> void:
	print("Data")
	var data: Dictionary = _moods.data()
	_check(data["wishes"].all(func(wish: Dictionary) -> bool: return Icons.has(wish["icon"]) and wish.has("say")), "every wish has a picture and words")
	var kinds: Array = load("res://homes.gd").people()["people"].map(func(one: Dictionary) -> String: return one["id"])
	_check(kinds.all(func(id: String) -> bool: return data["of"][id].all(func(wish: String) -> bool: return not _moods.wish(wish).is_empty())), "every kind of person wishes for something that exists")
	var names := TileDefs.names()
	_check(data["wishes"].all(func(wish: Dictionary) -> bool: return wish.get("tiles", []).all(func(tile: String) -> bool: return tile in names)), "made of real tiles")


func _feeling() -> void:
	print("Feeling")
	var one := _settler()
	_check(one["mood"] == 60.0 and _moods.face(one)["id"] == "fine", "someone new is content")
	_check(_moods.aim(one) == 50.0, "with bed, food and safety they stay so")
	one["job"] = "farm"
	one["meal"] = true
	_check(_moods.aim(one) == 75.0, "meals and the right job make them happy")
	_moods.feel(one, DAY, 3)
	_check(one["mood"] == 75.0 and _moods.is_happy(one), "within a day")
	var fast: float = _folk.speed(one)
	one["mood"] = 60.0
	_check(is_equal_approx(fast, _folk.speed(one) * 1.25), "and then work a quarter faster")
	one["food"] = 0.0
	one["bed"] = _folk.NONE
	_check(_moods.troubles(one) == "no bed and nothing to eat", "they say what is wrong: %s" % _moods.sum_of(one))


func _wishes() -> void:
	print("Wishes")
	var one := _settler()
	var near := _bed + Vector2i(3, 2)
	for want: Array in [["flowers", "BIRCH_PLANTER"], ["books", "BOOKSHELF"], ["light", "PINE_LAMP"], ["fire", "OVEN"], ["table", "PALM_TABLE"], ["animals", "HIVE"]]:
		one["wish"] = want[0]
		var before: bool = _moods.has_wish(one)
		_put(near, want[1])
		_check(not before and _moods.has_wish(one), "%s near the bed" % want[0])
		_put(near, "GRASS")
	one["wish"] = "wall"
	_state.hung[near] = ["wolf_trophy", 0]
	_check(_moods.has_wish(one), "a trophy on the wall")
	_state.hung.erase(near)
	one["wish"] = "flowers"
	_put(near, "TILLED")
	_world.farm.sow("tulip", near)
	_check(_moods.has_wish(one), "flowers in the soil count too")
	_folk.advance(2.0)
	_check(one["liked"] and _moods.aim(one) >= 70.0, "it is noticed by itself")
	_put(near, "GRASS")
	_put(_bed + Vector2i(6, 0), "PLANTER")
	_check(not _moods.has_wish(one), "too far away doesn't count")
	_put(_bed + Vector2i(6, 0), "GRASS")
	_check(_moods.wish_for(Vector2i(3, 4), "smith") == _moods.wish_for(Vector2i(3, 4), "smith"), "a person keeps their wish")


func _eating() -> void:
	print("Eating")
	var one := _settler()
	one["food"] = 0.0
	_folk.store(_town, "apple", 3)
	_folk._live(one, 1.0, 0.9)
	_check(not one["meal"] and one["food"] > 0.0, "an apple fills, but is no meal")
	one["food"] = 0.0
	_folk.store(_town, "stew", 1)
	_folk._live(one, 1.0, 0.9)
	_check(one["meal"] and not _folk.stock(_town).has("stew"), "a stew is")
	_state.storage.clear()


func _leaving() -> void:
	print("Leaving")
	var one := _settler()
	_put(_bed, "GRASS")
	_folk.look(_town)
	one["safe"] = false
	one["food"] = 0.0
	for i in 2:
		_folk._live(one, DAY, 0.9)
	_check(one["leaves"] == _world.clock.day + 2, "with nothing they want to leave after some days, and say so")
	_check(_folk.words_of(one, 0) in _moods.data()["say"]["leave"], "also when you talk to them")
	_put(_bed, "BED")
	_folk.look(_town)
	one["safe"] = true
	one["food"] = 100000.0
	_folk._live(one, DAY, 0.9)
	_check(one["leaves"] == 0 and _state.folk.size() == 1, "help them and they stay")
	one["mood"] = 10.0
	one["leaves"] = _world.clock.day + 1
	_moods.lift(one, 25)
	_folk._live(one, 1.0, 0.9)
	_check(one["leaves"] == 0, "a gift can do it too")
	one["food"] = 0.0
	one["bed"] = _folk.NONE
	one["mood"] = 5.0
	_folk._live(one, 1.0, 0.9)
	var day: int = _world.clock.day
	_world.clock.set_clock(day + 1, 0.3)
	await _frames(3)
	_check(_state.folk.size() == 1, "they wait two days")
	one["mood"] = 5.0
	_world.clock.set_clock(day + 2, 0.3)
	await _frames(3)
	_check(_state.folk.is_empty(), "then they are gone")


func _pages() -> void:
	print("Pages")
	_state.folk.clear()
	_folk.bring(4, _town, true)
	_world.settlement.look(_town)
	var menu = _world.settlement_menu
	_world.player.position = _world.cell_to_world(_town + Vector2i(0, 1))
	var one: Dictionary = _state.folk.values()[0]
	one["mood"] = 90.0
	_state.folk.values()[1]["mood"] = 20.0
	menu.open(_town)
	menu.show_page(1)
	_check(menu._about.text.contains("4 settlers: 1 happy, 1 unhappy"), "the banner says how they feel")
	var card = menu._card
	_check(card._chips["mood"].words.text == "Happy", "the card shows a face")
	card._chips["mood"].mouse_entered.emit()
	_check(card._says.text.contains("90 of 100"), "pointing at it tells why: %s" % card._says.text)
	card._chips["mood"].mouse_exited.emit()
	card._chips["wish"].mouse_entered.emit()
	_check(card._says.text.contains("near the bed"), "and what they wish for: %s" % card._says.text)
	card._chips["wish"].mouse_exited.emit()
	await _frames(2)
	menu.set_open(false)
	_world.people.look_around(true)
	var them: Array = _world.people.all().filter(func(p: Node2D) -> bool: return p.has_method("job"))
	_check(not them.is_empty(), "they are about")
	if not them.is_empty():
		var before: float = _state.folk[them[0].home["area"]]["mood"]
		_world.favors._please(them[0], 12)
		_check(_state.folk[them[0].home["area"]]["mood"] == minf(100.0, before + 12), "what you do for them cheers them up")
		them[0].asleep = false
		_world.player.position = them[0].position + Vector2(20, 0)
		them[0]._show_mood()
		_check(them[0]._feels.visible, "a face over their head when you are close")
	_check(_folk.next_mood() == "happy" and _folk.next_mood() == "content", "creative mode changes it")


func _saving() -> void:
	print("Saving")
	var one: Dictionary = _state.folk.values()[0]
	one["mood"] = 33.0
	one["meal"] = true
	one["leaves"] = 40
	var wish: String = one["wish"]
	_state.save_game()
	_check(_state.load_game() == "", "saved")
	one = _state.folk.values()[0]
	_check(one["mood"] == 33.0 and one["meal"] and one["leaves"] == 40 and one["wish"] == wish, "and all is as it was")
	var rows: Array = _folk.to_rows()
	for part: String in ["mood", "meal", "liked", "leaves"]:
		rows[0].erase(part)
	_check(SaveSystem._is_folk(rows), "saves from before still work")
	_folk.from_rows(rows)
	_check(_state.folk.values()[0]["mood"] == 60.0, "and begin content")
	rows[0]["mood"] = "x"
	_check(not SaveSystem._is_folk(rows), "a damaged one is noticed")
