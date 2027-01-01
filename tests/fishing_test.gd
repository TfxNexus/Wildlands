extends SceneTree
## Fishing (3.1, D-151): the wait, the bite, and the fight on the line.
## Run: godot --headless --path . -s tests/fishing_test.gd

const STEP := 1.0 / 30.0
const FIGHTS := 60

var _failed := 0
var _ended := []
var w: Node
var f: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  ok    " + what if ok else "  FAIL  " + what)
	if not ok:
		_failed += 1


func _run() -> void:
	SaveSystem.base = "user://fishing_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://fishing_test_settings.cfg"
	Totals.path = "user://fishing_test_totals.json"
	Drops.instant = true
	w = load("res://main.tscn").instantiate()
	w.world_seed = 12345
	root.add_child(w)
	await process_frame
	w.spawner.enabled = false
	w.animals.enabled = false
	w.water_life.enabled = false
	for c in w.water_life.all():
		c.free()
	f = w.fishing
	f.set_process(false)   # time only passes here
	f.finished.connect(func(caught: bool) -> void: _ended.append(caught))

	# a pond to fish in
	var here: Vector2i = w.world_to_cell(w.player.position)
	for x in range(-3, 9):
		for y in range(-3, 4):
			w.set_tile(here + Vector2i(x, y), w.T.WATER if x > 0 else w.T.GRASS)
	w.player.position = w.cell_to_world(here)
	w.player.facing = Vector2i.RIGHT
	w.controls.mouse_aim = false
	w.inventory.add("rod", 1)
	_hold("rod")

	print("Waiting")
	_cast()
	_check(f.active and f.phase == Fishing.Phase.WAIT and f.fish == "", "the use key casts, nothing bites yet")
	_key(KEY_SPACE)
	_check(f.active, "a second click while the float flies does nothing")
	f.advance(0.5)
	_key(KEY_SPACE)
	_check(not f.active and _ended.is_empty(), "a click with no bite pulls the line in")
	_cast()
	_until(func() -> bool: return f.is_nibbling())
	_check(f.is_nibbling(), "first it only twitches")
	f.press()
	_check(not f.active and _ended.is_empty(), "too early: the fish is gone")

	print("The bite")
	_cast()
	_until(func() -> bool: return f.phase == Fishing.Phase.BITE)
	_check(f.phase == Fishing.Phase.BITE and f.fish != "" and w.audio.last_sfx == "bite", "the float goes under, with a sound (%s)" % f.fish)
	_check(f.bobber_point().y > f._bobber.position.y + 1.0, "and lies lower")
	f.advance(1.2)
	_check(f.active and f.phase == Fishing.Phase.WAIT and _ended.is_empty(), "too late: you can wait for the next one")
	_until(func() -> bool: return f.phase == Fishing.Phase.BITE)
	_click(MOUSE_BUTTON_LEFT)
	_check(f.phase == Fishing.Phase.FIGHT, "left click hooks it")
	w.player.locked = true
	var was: float = f.line
	f._process(0.5)
	_check(f.line == was, "in a menu the fish waits")
	w.player.locked = false
	f.cancel()
	for button: int in [MOUSE_BUTTON_RIGHT, KEY_F, KEY_SPACE]:
		_hook_one()
		f.phase = Fishing.Phase.BITE
		if button == MOUSE_BUTTON_RIGHT:
			_click(button)
		else:
			_key(button)
		_check(f.phase == Fishing.Phase.FIGHT, "so does %s" % ("right click" if button == MOUSE_BUTTON_RIGHT else OS.get_keycode_string(button)))
		f.cancel()

	print("The fight")
	_hook_one()
	f.pulling = true
	f.advance(0.3)
	var tight: float = f.line
	f.pulling = false
	for i in 20:
		f.advance(STEP)
	_check(tight > 0.5 and f.line < tight, "holding pulls the line tight, letting go gives line")
	f.cancel()
	_check(_fights("trout", 20, func() -> bool: return false)[0] <= 0.05, "a fish you leave alone gets away")
	var got: int = w.inventory.count("trout")
	_ended.clear()
	while not _ended.has(true):
		_fights("trout", 1, _by_hand.bind(0.15))
	_check(w.inventory.count("trout") == got + 1, "landed: the fish on the hook is the one you get")
	_hook_one()
	w.player.position += Vector2(-20, 0)
	w._process(0.0)
	_check(not f.active, "walking away lets go of the line")
	w.player.position = w.cell_to_world(here)

	print("How hard it is (%d fights each)" % FIGHTS)
	var shares := {}
	for rod: bool in [false, true]:
		for fish: String in ["sardine", "fish", "trout", "cave_fish", "catfish", "tuna"]:
			var one := _fights(fish, FIGHTS, _by_hand.bind(0.22), rod)
			shares[[fish, rod]] = one[0]
			print("  %-10s %-8s landed %3d %%, %.1f s" % [fish, "good rod" if rod else "rod", one[0] * 100.0, one[1]])
	_check(shares[["sardine", false]] > 0.9 and shares[["fish", false]] > 0.9, "small fish are easy for a careful hand")
	_check(shares[["tuna", false]] > 0.25 and shares[["tuna", false]] < shares[["fish", false]], "a tuna is hard with a plain rod, but it can be done")
	_check(shares[["tuna", true]] > shares[["tuna", false]] + 0.05, "a good rod helps")
	_check(_fights("tuna", FIGHTS, func() -> bool: return true)[0] < 0.1 and _fights("fish", FIGHTS, func() -> bool: return true)[0] < 0.3, "just holding the button doesn't work")
	_check(Catches.table().all(func(e: Dictionary) -> bool: return e.has("pull")), "every fish has its strength")

	print("Rods and shoals")
	for entry: Dictionary in Catches.table():   # room in the bag
		w.inventory.remove(entry["item"], w.inventory.count(entry["item"]))
	w.inventory.add("iron_rod", 1)
	_hold("iron_rod")
	f.start(here + Vector2i(1, 0), w.player.position)
	var wide: float = f.half()
	_hold("rod")
	f.start(here + Vector2i(1, 0), w.player.position)
	_check(wide > f.half(), "the iron rod has more green")
	f.cancel()
	var shoal: WaterCreature = w.water_life.spawn_at(here + Vector2i(2, 0), "shoal")
	f.start(here + Vector2i(1, 0), w.player.position)
	_check(shoal != null and is_equal_approx(f._time_left, Fishing.number("wait_min")), "at a shoal they bite soon")
	f.cancel()

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


func _hold(id: String) -> void:
	for i in Inventory.HOTBAR:
		w.inventory.select(i)
		if w.inventory.held() == id:
			return
	_check(false, "%s is in the hotbar" % id)


func _key(code: int) -> void:
	w.player.fishing = f.active   # hand_effects.gd does this every frame
	var key := InputEventKey.new()
	key.keycode = code as Key
	key.physical_keycode = code as Key
	key.pressed = true
	w.player._unhandled_input(key)


func _click(button: int) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = button as MouseButton
	click.pressed = true
	w.controls._unhandled_input(click)
	w.controls.mouse_aim = false


func _cast() -> void:
	f.cancel()
	_key(KEY_F)
	if not f.active:
		_check(false, "the cast")


func _until(done: Callable) -> void:
	for i in 600:
		if done.call():
			return
		f.advance(STEP)


func _hook_one() -> void:
	f.cancel()
	f.start(w.world_to_cell(w.player.position) + Vector2i(1, 0), w.player.position)
	f.advance(0.5)
	f._bite()
	f.press()


## Someone who looks at the bar and answers `late` seconds after what they see: [share landed, seconds].
func _by_hand(late: float) -> bool:
	_seen.append(f.line + f._speed * 0.15 < f.green)
	return _seen[maxi(0, _seen.size() - 1 - roundi(late / STEP))]


var _seen: Array[bool] = []


func _fights(fish: String, times: int, hand: Callable, rod: bool = false) -> Array:
	var landed := 0
	var seconds := 0.0
	for i in times:
		f.start(w.world_to_cell(w.player.position) + Vector2i(1, 0), w.player.position)
		f.good_rod = rod
		f.advance(0.5)
		f._bite()
		f.fish = fish
		f._pull = Catches.pull(fish)
		f.press()
		_seen.clear()
		var before := _ended.size()
		for step in 1800:
			f.pulling = hand.call()
			f.advance(STEP)
			seconds += STEP
			if _ended.size() > before:
				break
		landed += int(_ended.size() > before and _ended.back())
	return [landed / float(times), seconds / times]
