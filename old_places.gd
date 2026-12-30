class_name OldPlaces
extends RefCounted
## What old places are for (2.8, D-129). Four rune stones stand around a ruin: wake them all and it
## gives an old building plan and treasure. Wrecks give salvage and ship fittings. Wrecks and old
## chests have something again after many days. Which puzzle a ruin has comes from the seed; only
## the day a place was emptied is saved (GameState.opened_chests), and the plans you know.

const GEN := 16                 # worlds from here on have rune stones; older ruins open at once
const SHEET := "res://assets/art/rune_stones.png"
const CELL := Vector2i(24, 36)
const FOOT := 31                # px: where a stone touches the ground in its cell
const STONE := "rune stone"
const COUNT := 4
## Where the stones may stand, seen from the foot of the ruin and going round it.
const RINGS := [
	[Vector2i(-4, -1), Vector2i(-2, 2), Vector2i(2, 2), Vector2i(4, -1)],
	[Vector2i(-4, 1), Vector2i(-2, 3), Vector2i(2, 3), Vector2i(4, 1)],
	[Vector2i(-3, 2), Vector2i(-1, 2), Vector2i(1, 2), Vector2i(3, 2)],
	[Vector2i(-3, 3), Vector2i(-1, 3), Vector2i(1, 3), Vector2i(3, 3)],
]
const PRESSES: Array[int] = [3, 5, 6, 7, 9, 10, 11, 12, 13, 14, 15]   # which stones untangle it: two or more
const ORDER := 5                # flashes to repeat
const FLASH := 0.42             # seconds
const NOTES: Array[float] = [1.0, 1.125, 1.25, 1.5]
const GLOW := Color(0.55, 1.0, 0.95)
const TICK := 0.9
const NEAR := 14.0              # tiles


## A glint on something that is still worth a look.
class Glint extends Node2D:
	const LIFE := 0.7
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age > LIFE:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var size := roundi(3.0 * sin(clampf(_age / LIFE, 0.0, 1.0) * PI))
		draw_rect(Rect2(-size, 0, size * 2 + 1, 1), Color(1.0, 0.96, 0.75, 0.9))
		draw_rect(Rect2(0, -size, 1, size * 2 + 1), Color(1.0, 0.96, 0.75, 0.9))


var _world: Node2D
var _marks: Landmarks
var _stones := {}      # cell -> its Sprite2D
var _lit := {}         # ruin -> Array of 4 bools
var _heard := {}       # ruin -> how many of its flashes you have repeated
var _busy := {}        # ruins whose stones are flashing
var _wait := 0.0


func _init(world: Node2D, marks: Landmarks) -> void:
	_world = world
	_marks = marks


# --- Emptied and full again ---------------------------------------------------------------

## Days until there is something here again; 0 when there is something now, -1 for never.
func days_left(site: Dictionary) -> int:
	if site.has("place"):
		return _marks.places.days_left(site)
	if not GameState.opened_chests.has(site["cell"]):
		return 0
	if site["type"] == "ruin":
		return -1
	return maxi(0, int(GameState.opened_chests[site["cell"]]) + int(Balance.num("old_places", "refill_days")) - _today())


func _today() -> int:
	return _world.clock.day if _world.clock != null else GameState.day   # chests are drawn before there is a clock


func empty(site: Dictionary) -> void:
	GameState.opened_chests[site["cell"]] = _today()


func say_empty(site: Dictionary, what: String) -> void:
	var left := days_left(site)
	_world.hud.toast("%s. Look again in %d %s" % [what, left, "day" if left == 1 else "days"], 2.0)


# --- Wrecks and ruins ----------------------------------------------------------------------

func search_wreck(site: Dictionary) -> void:
	if days_left(site) > 0:
		say_empty(site, "Picked clean, but the sea brings more")
		return
	empty(site)
	_take(site, "wreck")
	_world.hud.toast("You salvage what is left of the ship", 2.0)


func look_at_ruin(site: Dictionary) -> void:
	if is_solved(site["cell"]):
		_world.hud.toast("The stones are awake. This ruin has told you all it knows", 2.5)
	elif not site.has("stones"):
		_reward(site)
	else:
		_world.hud.toast(_hint(site["cell"]), 5.0)


func is_solved(ruin: Vector2i) -> bool:
	return GameState.opened_chests.has(ruin)


func _reward(site: Dictionary) -> void:
	empty(site)
	_take(site, "ruin")
	var plan := _plan_for(site["biome"])
	if plan == "":
		_take(site, "ruin")   # you know them all: twice the treasure
		_world.hud.toast("The ruin opens. You know all the old plans, so it gives more treasure", 4.0)
		return
	GameState.plans[plan] = true
	_world.building.hammer.plans.refresh()
	_world.hud.toast("The ruin opens. You learn an old plan: %s. Hold a hammer to build it" % Plans.ready_made()[plan]["name"], 6.0)


## The plan of this land, or another one you don't know yet.
func _plan_for(land: String) -> String:
	var found := ""
	for named: String in Plans.ready_made():
		var of: String = Plans.ready_made()[named].get("found", "")
		if of != "" and not GameState.plans.has(named):
			if of == land:
				return named
			if found == "":
				found = named
	return found


func _take(site: Dictionary, table: String) -> void:
	_world.audio.play("craft")
	_world.effects.puff(site["cell"])
	_world.give_loot(DropTables.roll(table), _world.cell_to_world(site["cell"] + Vector2i.DOWN))


# --- The stones ----------------------------------------------------------------------------

## Finds room for four stones around a ruin that was just decided.
func set_stones(ruin: Dictionary) -> void:
	if GameState.world_gen < GEN or _world.map == null:
		return
	for ring: Array in RINGS:
		if ring.all(func(step: Vector2i) -> bool: return _has_room(ruin["cell"], ruin["cell"] + step)):
			ruin["stones"] = ring.map(func(step: Vector2i) -> Vector2i: return ruin["cell"] + step)
			for n in COUNT:
				_marks.add_small({"type": STONE, "cell": ruin["stones"][n], "biome": ruin["biome"], "ruin": ruin, "n": n})
			return


func _has_room(ruin: Vector2i, at: Vector2i) -> bool:
	var heights: Heights = _world.map.generator.heights
	if heights.at(at) != heights.at(ruin) or not heights.is_level(Rect2i(at - Vector2i.ONE, Vector2i.ONE * 3)):
		return false
	for x in range(-1, 2):
		for y in range(-1, 2):
			if _marks.blocks(at + Vector2i(x, y)) or _world.map.generator.tile_at(at + Vector2i(x, y)) == _world.T.WATER:
				return false
	return true


func add_picture(site: Dictionary) -> void:
	var s := Sprite2D.new()
	s.texture = load(SHEET)
	s.region_enabled = true
	s.position = _world.cell_to_world(site["cell"]) + Vector2(0, 5)
	s.offset = Vector2(0, CELL.y / 2.0 - FOOT)
	s.visible = _world.level == 0
	_world.add_child(s)
	s.add_child(ContactShadow.new(16, 0.0))
	_stones[site["cell"]] = s
	_marks.stand_small(s, site, Rect2(s.position + Vector2(-7, -6), Vector2(14, 7)))
	_show(site["ruin"])


## "lights" (a stone turns its neighbours too) or "echo" (repeat what the stones show).
func kind_of(ruin: Vector2i) -> String:
	return ["lights", "echo"][WorldGenerator.cell_rand(_world.world_seed, ruin, 61) % 2]


func _hint(ruin: Vector2i) -> String:
	return "Four stones stand around it. Touching one turns its two neighbours as well. Make all four shine" if kind_of(ruin) == "lights" \
		else "Four stones stand around it. Touch one to see them shine in turn, then touch them in the same order"


## The stones as they stand now, from the first to the last around the ruin.
func lit(ruin: Vector2i) -> Array:
	if is_solved(ruin):
		return [true, true, true, true]
	if not _lit.has(ruin):
		var now := [false, false, false, false]
		if kind_of(ruin) == "lights":
			now = [true, true, true, true]
			var way := PRESSES[WorldGenerator.cell_rand(_world.world_seed, ruin, 62) % PRESSES.size()]
			for n in COUNT:
				if way & (1 << n):
					_turn(now, n)
		_lit[ruin] = now
	return _lit[ruin]


static func _turn(stones: Array, n: int) -> void:
	for step: int in [-1, 0, 1]:
		var at := posmod(n + step, COUNT)
		stones[at] = not stones[at]


func order(ruin: Vector2i) -> Array[int]:
	var out: Array[int] = []
	for i in ORDER:
		var roll := WorldGenerator.cell_rand(_world.world_seed, ruin, 70 + i)
		out.append(roll % COUNT if i == 0 else (out[-1] + 1 + roll % (COUNT - 1)) % COUNT)   # never twice the same
	return out


func touch(site: Dictionary) -> void:
	var ruin: Dictionary = site["ruin"]
	var cell: Vector2i = ruin["cell"]
	if is_solved(cell):
		_world.hud.toast("It shines softly", 1.5)
	elif not _busy.has(cell):
		var n: int = site["n"]
		if kind_of(cell) == "lights":
			if not _lit.has(cell) or not _heard.has(cell):
				_heard[cell] = 0
				_world.hud.toast(_hint(cell), 5.0)
			_turn(lit(cell), n)
			_note(ruin, n)
			for step: int in [-1, 0, 1]:
				_world.effects.pop(_stones.get(ruin["stones"][posmod(n + step, COUNT)]))
			_show(ruin)
			if not lit(cell).has(false):
				_reward(ruin)
		elif not _heard.has(cell):
			_flash(ruin)
		else:
			_repeat(ruin, n)


func _repeat(ruin: Dictionary, n: int) -> void:
	var cell: Vector2i = ruin["cell"]
	var right := order(cell)
	if right[_heard[cell]] != n:
		_heard.erase(cell)
		_lit.erase(cell)
		_show(ruin)
		_world.audio.play("hurt")
		_world.hud.toast("Not that one. Touch a stone to see the order again", 3.0)
		return
	_heard[cell] += 1
	_blink(ruin, n)
	if _heard[cell] == ORDER:
		_reward(ruin)
		_show(ruin)
	else:
		_world.hud.toast("%d of %d" % [_heard[cell], ORDER], 1.2)


## The stones shine one after the other.
func _flash(ruin: Dictionary) -> void:
	var cell: Vector2i = ruin["cell"]
	_busy[cell] = true
	_world.hud.toast("Watch the stones, then touch them in the same order", 4.0)
	var show := _world.create_tween()
	show.tween_interval(FLASH)
	for n in order(cell):
		show.tween_callback(_blink.bind(ruin, n))
		show.tween_interval(FLASH * 1.5)
	show.tween_callback(func() -> void:
		_busy.erase(cell)
		_heard[cell] = 0
		_world.hud.toast("Now you", 1.5))


func _blink(ruin: Dictionary, n: int) -> void:
	_note(ruin, n)
	_look(ruin, n, true)
	var stone: Sprite2D = _stones.get(ruin["stones"][n])
	if stone != null:
		stone.create_tween().tween_callback(func() -> void: _show(ruin)).set_delay(FLASH)


func _note(_ruin: Dictionary, n: int) -> void:
	_world.audio.play("chime", NOTES[n])


func _show(ruin: Dictionary) -> void:
	var now := lit(ruin["cell"])
	for n in COUNT:
		_look(ruin, n, now[n])


func _look(ruin: Dictionary, n: int, shines: bool) -> void:
	var s: Sprite2D = _stones.get(ruin["stones"][n])
	if s == null:
		return
	s.region_rect = Rect2((n + (COUNT if shines else 0)) * CELL.x, Landmarks.RUIN_COLUMNS.find(ruin["biome"]) * CELL.y, CELL.x, CELL.y)
	var glow: PointLight2D = s.get_node_or_null("Glow")
	if glow == null and shines and _world.lights != null:
		glow = _world.lights.make_light(34.0, 0.0, GLOW)
		glow.name = "Glow"
		glow.position = Vector2(0, -14)
		s.add_child(glow)
	if glow != null:
		glow.visible = shines
		glow.energy = 0.0 if _world.clock == null else 0.9 * CampfireLights.darkness(_world.clock.color)


## Solves the nearest ruin (creative mode). False if there is none nearby.
func solve_near(from: Vector2i) -> bool:
	for site: Dictionary in _marks.sites:
		if site["type"] == "ruin" and Vector2(site["cell"] - from).length() < NEAR and not is_solved(site["cell"]):
			_reward(site)
			if site.has("stones"):
				_show(site)
			return true
	return false


# --- Every frame ---------------------------------------------------------------------------

## Is there something to find on this place?
func is_waiting(site: Dictionary) -> bool:
	if site.has("place"):
		return _marks.places.is_usable(site) and site["place"]["use"] == "search"
	return site["type"] in ["ruin", "wreck", "chest"] and days_left(site) == 0


func update(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = TICK
	_marks.refill()
	if _world.level != 0:
		return
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	for site: Dictionary in _marks.sites:
		if Vector2(site["cell"] - here).length() > NEAR:
			continue
		if site["type"] == "ruin" and site.has("stones") and not _busy.has(site["cell"]) and _heard.get(site["cell"], 0) == 0:
			_show(site)   # the glow follows the light of the day
		if site["type"] != "chest" and is_waiting(site):
			var glint := Glint.new()
			glint.position = _world.cell_to_world(site["cell"]) + Vector2(randi_range(-30, 30), randi_range(-52, -6))
			glint.z_index = 1
			_world.add_child(glint)
