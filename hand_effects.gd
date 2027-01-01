class_name HandEffects
extends Node2D
## What your hands do: the tool swing, and cracks and a bar on trees and rocks being broken.

## Seconds each motion takes. All stay under HandControls.REPEAT, so holding the button
## never cuts one off.
const MOTIONS := {"swing": 0.22, "chop": 0.28, "mine": 0.3, "dig": 0.3, "fill": 0.6, "pour": 0.4, "punch": 0.24,
	"eat": 0.55, "drink": 0.6, "heal": 0.6, "wear": 0.5, "craft": 0.6,
	"thrust": 0.26, "stab": 0.17, "smash": 0.42, "shoot": 0.26, "throw": 0.22, "whirl": 0.36,
	"pick": 0.3, "toss": 0.22, "reel": 0.45, "sleep": 1.6}
const PUFF := 0.3       # seconds of dust where something is put down or broken
const WEAR_HEIGHT := {"head": -23.0, "body": -8.0, "feet": 1.0}   # from the player node
const WIND_UP := 0.3    # share of a chop or mine spent raising the tool (hits count at once)
## What the character does meanwhile (Player.act). Resting and the rest keep still.
const POSES := {"thrust": "punch", "stab": "punch", "smash": "mine", "shoot": "punch", "throw": "punch", "whirl": "punch", "swing": "punch", "chop": "chop", "mine": "mine", "dig": "dig", "fill": "fill", "pour": "fill", "punch": "punch", "eat": "eat",
	"drink": "drink", "heal": "heal", "wear": "cheer", "craft": "cheer", "pick": "pick", "toss": "punch", "reel": "fish"}
const FORGET := 6.0     # a half-broken block heals after this long

var damage := {}        # cell -> {"hits", "need", "age"}

var _world: Node2D
var _puffs: Array[Dictionary] = []   # {"at", "age"}
var _gained: Array[Dictionary] = []  # {"id", "age"}: loot that just reached your bag
var _swing_left := 0.0
var _swing_time := 0.22
var _motion := "swing"
var _swing_dir := Vector2.DOWN
var _tool := ""
var _wetted := Vector2i.ZERO   # the field that was watered last
var _icons: Texture2D = load(Icons.PATH)
var _held: Texture2D = load(PlayerLook.HELD_PATH)


func _init(world: Node2D) -> void:
	_world = world
	z_index = 20


## `exactly`: where you aim, for weapons that don't swing in eight directions.
func swing(id: String, way: Vector2i, exactly: Vector2 = Vector2.ZERO) -> void:
	_motion = motion_for(id)
	_tool = id
	_swing_dir = exactly.normalized() if _motion in ["thrust", "stab"] and exactly != Vector2.ZERO else Vector2(way).normalized()
	_start()


## A weapon moves towards `way` (weapons.gd).
func wield(id: String, way: Vector2, motion: String) -> void:
	_tool = id
	_motion = motion
	_swing_dir = way.normalized()
	_start()


## How the weapon points at this moment, as Player.wielding.
func _wielding() -> Dictionary:
	var t := 1.0 - _swing_left / _swing_time
	if _swing_left > 0.0:
		var angle := _swing_dir.angle()
		match _motion:
			"thrust":
				return {"angle": angle, "out": lerpf(-7.0, 9.0, ease(t / 0.35, 0.5)) if t < 0.35 else lerpf(9.0, 0.0, (t - 0.35) / 0.65)}
			"stab":
				return {"angle": angle, "out": lerpf(-3.0, 7.0, t / 0.4) if t < 0.4 else lerpf(7.0, 0.0, (t - 0.4) / 0.6)}
			"smash":
				return {"angle": tool_angle("mine", Vector2(Aim.eight(_swing_dir)), t), "out": 2.0}
			"shoot":
				return {"angle": angle, "out": -4.0 * (1.0 - t)}
			"whirl":
				return {"angle": angle + TAU * t, "out": 3.0}
		return {}
	var weapons: Weapons = _world.weapons
	if not weapons.charging or weapons.power() <= 0.0:
		return {}
	var to := weapons.aim_way().normalized()
	var side := -1.0 if to.x < 0.0 else 1.0
	var shiver := 0.0 if weapons.power() < 1.0 else signf(sin(Time.get_ticks_msec() * 0.03)) * 0.5
	match WeaponDefs.kind(weapons.held()):
		"spear":
			return {"angle": to.angle(), "out": -8.0 * weapons.power() + shiver}
		"dagger":
			return {"angle": to.angle() + 2.6 * side, "out": shiver}   # held back along the arm
		"crossbow", "staff":
			return {"angle": to.angle(), "out": -2.0 * weapons.power() + shiver}
		"throwing":
			return {}
	return {"angle": to.angle() - (1.2 + 1.2 * weapons.power()) * side, "out": shiver}   # raised


## Eating, drinking, healing or putting something on: the item is shown being used.
func use(motion: String, id: String, way: Vector2 = Vector2.ZERO) -> void:
	_tool = id
	_swing_dir = way.normalized() if way != Vector2.ZERO else Vector2(_world.player.facing)
	_motion = motion
	_start()


## The watering can over a field.
func pour(id: String, cell: Vector2i) -> void:
	_wetted = cell
	use("pour", id, _world.cell_to_world(cell) - _world.player.position)


func _start() -> void:
	_swing_time = MOTIONS[_motion]
	_swing_left = _swing_time
	if POSES.has(_motion):
		_world.player.act(POSES[_motion], _swing_time)


## A small icon that hops over your head when loot reaches your bag.
func gained(id: String) -> void:
	_gained.append({"id": id, "age": 0.0})
	if _gained.size() > 3:
		_gained.pop_front()


## Dust around the foot of a tile.
func puff(cell: Vector2i) -> void:
	_puffs.append({"at": _world.cell_to_world(cell), "age": 0.0})


## A quick squash and spring back: something landing, or a chest lid.
func pop(sprite: Sprite2D) -> void:
	if sprite == null:
		return
	sprite.scale = Vector2(1.3, 0.65)
	var bounce := sprite.create_tween()
	bounce.tween_interval(0.1)   # hold the squash long enough to see
	bounce.tween_property(sprite, "scale", Vector2.ONE, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Bare hands punch, axes chop, pickaxes mine, shovels dig, anything else keeps the plain swing.
static func motion_for(id: String) -> String:
	if id == "":
		return "punch"
	if WeaponDefs.kind(id) != "":
		return WeaponDefs.word(id, "motion")
	var kind := ItemDefs.tool_kind(id)
	if kind == "build":
		return "chop"
	if kind == "till":
		return "mine"
	return kind if kind in ["chop", "mine", "dig"] else "swing"


## Where the tool points, `t` of the way through a chop or mine. Worked out facing
## right, down or up, then mirrored for left.
static func tool_angle(motion: String, way: Vector2, t: float) -> float:
	var side := way.x != 0.0
	var from: float
	var to: float
	if motion == "chop":    # a wide, flat sweep
		from = -2.3 if side else way.angle() - 1.9
		to = 0.6 if side else way.angle() + 0.9
	else:                   # mine: up over the head, then straight down
		from = -2.0 if side else (-1.6 if way.y > 0.0 else 0.6)
		to = 0.8 if side else (1.6 if way.y > 0.0 else -1.6)
	var angle: float
	if t < WIND_UP:         # ease back from halfway to the top of the raise
		angle = lerpf(lerpf(from, to, 0.35), from, ease(t / WIND_UP, 0.5))
	else:                   # fast strike, then hold on the target
		angle = lerpf(from, to, ease(minf(1.0, (t - WIND_UP) / 0.4), 2.0))
	return PI - angle if way.x < 0.0 else angle


## Counts a hit. Returns true when the block breaks.
func strike(cell: Vector2i, need: int) -> bool:
	var block: Dictionary = damage.get(cell, {"hits": 0, "need": need, "age": 0.0})
	block["hits"] += 1
	block["need"] = need
	block["age"] = 0.0
	_world.impacts.hit_cell(cell, block["hits"] >= need)
	if block["hits"] >= need:
		clear(cell)
		return true
	damage[cell] = block
	var sprite: Sprite2D = _world._chunks.objects.get(cell)
	if sprite != null:
		sprite.self_modulate = Color.WHITE.darkened(0.45 * block["hits"] / need)
		shake(cell, signf(_swing_dir.x + 0.1))
	return false


## What stands on a cell jolts to the right (1) or left (-1).
func shake(cell: Vector2i, way: float) -> void:
	var sprite: Sprite2D = _world._chunks.objects.get(cell)
	if sprite == null:
		return
	var art: Dictionary = TileDefs.get_def(_world.get_tile(cell)).get("object", {})
	var home: float = _world._chunks.foot_of(cell, art.get("sheet", "")).x  # its own nudged place (A-10)
	var jolt := sprite.create_tween()
	jolt.tween_property(sprite, "position:x", home + 2.0 * way, 0.05)
	jolt.tween_property(sprite, "position:x", home, 0.08)


func clear(cell: Vector2i) -> void:
	damage.erase(cell)
	var sprite: Sprite2D = _world._chunks.objects.get(cell)
	if sprite != null:
		sprite.self_modulate = Color.WHITE


func _process(delta: float) -> void:
	_world.player.held_item = _world.inventory.held()
	_world.player.equipment = GameState.equipment
	_world.player.look = GameState.look
	_world.player.hands_busy = _swing_left > 0.0 or _world.fishing.active
	_swing_left = maxf(0.0, _swing_left - delta)
	for cell: Vector2i in damage.keys():
		damage[cell]["age"] += delta
		if damage[cell]["age"] > FORGET:
			clear(cell)
	for i in range(_puffs.size() - 1, -1, -1):
		_puffs[i]["age"] += delta
		if _puffs[i]["age"] >= PUFF:
			_puffs.remove_at(i)
	for i in range(_gained.size() - 1, -1, -1):
		_gained[i]["age"] += delta
		if _gained[i]["age"] >= 0.5:
			_gained.remove_at(i)
	_world.player.fishing = _world.fishing.active
	_world.player.wielding = _wielding()
	queue_redraw()


func _draw_bar(cell: Vector2i, block: Dictionary) -> void:
	var bar := Rect2(_world.cell_to_world(cell) + Vector2(-9, -20), Vector2(18, 4))
	draw_rect(bar, Color(0.07, 0.04, 0.12, 0.9))
	draw_rect(Rect2(bar.position + Vector2.ONE, Vector2(16.0 * (1.0 - block["hits"] / float(block["need"])), 2)), Color("ffd23c"))


func _draw() -> void:
	for cell: Vector2i in _world.siege.bitten():
		_draw_bar(cell, _world.siege.worn[cell])
	for cell: Vector2i in damage:
		if Levels.is_cave(cell) != (_world.level < 0):
			continue
		var done: float = damage[cell]["hits"] / float(damage[cell]["need"])
		var at: Vector2 = _world.cell_to_world(cell)
		# more cracks as it takes more damage
		var cracks := [[0, -6, -3, -2], [-3, -2, -1, 1], [1, -5, 4, -1], [-1, 1, -5, 3], [4, -1, 2, 4], [-1, 1, 1, 6]]
		for i in ceili(done * cracks.size()):
			var c: Array = cracks[i]
			var from := at + Vector2(c[0], c[1])
			var to := at + Vector2(c[2], c[3])
			draw_line(from, to, Color(0.08, 0.05, 0.08, 0.95), 2.5)
			draw_line(from, to, Color(1.0, 0.95, 0.8, 0.95), 1.0)
		_draw_bar(cell, damage[cell])
	for dust in _puffs:
		var done: float = dust["age"] / PUFF
		for i in 8:
			var way := Vector2.from_angle(i * TAU / 8.0) * Vector2(1.0, 0.5)
			var bit: Vector2 = (dust["at"] + Vector2(0, 4) + way * (6.0 + 9.0 * done)).round()
			draw_rect(Rect2(bit, Vector2(3, 3)), Color(0.93, 0.87, 0.74, 1.0 - done))
	_draw_line_out()
	for got in _gained:
		var done: float = got["age"] / 0.5
		var at: Vector2 = (_world.player.position + Vector2(0, -28.0 - 10.0 * sin(done * PI / 2.0))).round()
		draw_texture_rect_region(_icons, Rect2(at - Vector2(8, 8), Vector2(16, 16)),
			Icons.region(got["id"]), Color(1, 1, 1, minf(1.0, 3.0 * (1.0 - done))))
	if _swing_left <= 0.0:
		return
	var t := 1.0 - _swing_left / _swing_time
	var center: Vector2 = _world.player.position + Player.CHEST
	match _motion:
		"punch":
			_draw_punch(center, t)
		"chop", "mine":
			_draw_tool_swing(center, t)
		"eat", "drink":
			_draw_mouthful(t)
		"heal":
			_draw_heal(t)
		"wear":
			_draw_wear(t)
		"craft":
			_draw_craft(t)
		"fill":
			_draw_fill(t)
		"pour":
			_draw_pour(t)
		"pick", "toss", "dig", "thrust", "stab", "smash", "shoot", "throw", "whirl":
			pass   # the character's own pose shows it
		"reel":
			_draw_reel(t)
		"sleep":
			_draw_sleep(t)
		_:
			var angle := _swing_dir.angle() + lerpf(-1.4, 1.2, t)
			draw_arc(center, 16.0, _swing_dir.angle() - 1.4, angle, 10, Color(1, 1, 1, 0.55), 2.0)


## Food or a drink in the hand that goes to the mouth: food gets smaller with each bite and
## drops crumbs, a drink tips over and drips.
func _draw_mouthful(t: float) -> void:
	var eating := _motion == "eat"
	var hand: Vector2 = _world.player.position + _world.player.hand_point()
	if _world.player.facing.y >= 0:   # facing away, your head is in front of it
		_draw_in_hand(hand, 1.0 if not eating or t < 0.45 else (0.7 if t < 0.75 else 0.4), _world.player.is_tipping())
	if t < 0.3:
		return
	var color := Color("e8b45c") if eating else Color("7ccaff")
	var mouth: Vector2 = _world.player.position + Vector2(5.0 * _world.player.facing.x, -8.0)
	for i in 3:
		var fall := fmod(t * 3.0 + i / 3.0, 1.0)
		var bit := (mouth + Vector2((i - 1) * 3.0, 9.0 * fall)).round()
		draw_rect(Rect2(bit, Vector2(1, 1) if eating else Vector2(1, 2)), Color(color, 1.0 - fall))


## The used item held in the fist at `hand`, at its drawn size. `left`: how much of it is
## not eaten yet. `tipped`: on its side, a drink being poured.
func _draw_in_hand(hand: Vector2, left: float, tipped: bool) -> void:
	var cell := PlayerLook.held_region(_tool)
	var size := PlayerLook.HELD_CELL
	var bitten := roundf(12.0 * (1.0 - left))   # eaten from the top
	var part := Rect2(cell.position + Vector2(0, 5.0 + bitten), Vector2(size, size - 5.0 - bitten))
	# facing you the hand is left of the mouth, facing sideways it is in front of it
	var side := 1.0 if _world.player.facing.x == 0 else -_face_side()
	draw_set_transform(hand.round(), PI / 2.0 * side if tipped else 0.0, Vector2(side, 1.0))
	draw_texture_rect_region(_held, Rect2(Vector2(-18, -11.0 + bitten), part.size), part)
	draw_set_transform(Vector2.ZERO)
	var fist: Rect2 = _world.player.fist_region()
	draw_set_transform(hand.round(), 0.0, Vector2(_face_side(), 1.0))
	draw_texture_rect_region(_world.player.sheet(), Rect2(-fist.size / 2.0, fist.size), fist)
	draw_set_transform(Vector2.ZERO)


## The waterskin goes into the water and comes out dripping.
func _draw_fill(t: float) -> void:
	var hand: Vector2 = _world.player.position + _world.player.hand_point()
	if _world.player.facing.y >= 0:
		_draw_in_hand(hand, 1.0, false)
	for i in 4:
		var fall := fmod(t * 2.0 + i / 4.0, 1.0)
		var bit := hand + (Vector2((i - 1.5) * 4.0, 5.0 - 6.0 * sin(fall * PI)) if t < 0.66 else Vector2((i - 1.5) * 2.0, 5.0 + 8.0 * fall))
		draw_rect(Rect2(bit.round(), Vector2(1, 2)), Color(Color("7ccaff"), 1.0 - fall))


## The can tips and a shower falls on the soil.
func _draw_pour(t: float) -> void:
	var hand: Vector2 = _world.player.position + _world.player.hand_point()
	if _world.player.facing.y >= 0:
		_draw_in_hand(hand, 1.0, false)
	var on: Vector2 = _world.cell_to_world(_wetted)
	for i in 14:
		var fall := t * 1.7 - (i % 7) * 0.1
		if fall <= 0.0 or fall >= 1.0:
			continue
		var ends := on + Vector2((i * 5) % 14 - 6.5, (i * 3) % 11 - 4.5)
		var starts := hand.lerp(on, 0.55) + Vector2((i * 5) % 14 - 6.5, 0) * 0.35 + Vector2(0, -7)
		var bit := starts.lerp(ends, fall) + Vector2(0, -5.0 * sin(fall * PI))
		draw_rect(Rect2(bit.round(), Vector2(1, 2)), Color("a4dcff" if i % 3 == 0 else "52a0ea"))


## The remedy held to the chest, then green crosses rising.
func _draw_heal(t: float) -> void:
	var here: Vector2 = _world.player.position
	if t < 0.6 and _world.player.facing.y >= 0:
		_draw_in_hand(here + _world.player.hand_point(), 1.0, false)
	for i in 3:
		var rise := clampf((t - 0.2 - i * 0.12) / 0.5, 0.0, 1.0)
		if rise <= 0.0 or rise >= 1.0:
			continue
		var at := (here + Vector2([-8.0, 8.0, 1.0][i], -6.0 - 18.0 * rise)).round()
		draw_rect(Rect2(at + Vector2(-2, -1), Vector2(5, 3)), Color(0.05, 0.16, 0.08))
		draw_rect(Rect2(at + Vector2(-1, -2), Vector2(3, 5)), Color(0.05, 0.16, 0.08))
		draw_rect(Rect2(at + Vector2(-1, 0), Vector2(3, 1)), Color("7dff8a"))
		draw_rect(Rect2(at + Vector2(0, -1), Vector2(1, 3)), Color("7dff8a"))


## The piece comes down onto the head, body or feet, then glints.
func _draw_wear(t: float) -> void:
	var on: Vector2 = _world.player.position + Vector2(0, WEAR_HEIGHT.get(ItemDefs.slot(_tool), -3.0))
	if t < 0.6:
		var at := (on + Vector2(0, -14.0 * (1.0 - t / 0.6))).round()
		draw_texture_rect_region(_icons, Rect2(at - Vector2(8, 8), Vector2(16, 16)), _icon_region())
		return
	var out := 5.0 + 8.0 * (t - 0.6) / 0.4
	for i in 4:
		var way := Vector2.from_angle(PI / 4.0 + i * PI / 2.0)
		draw_line(on + way * out, on + way * (out + 3.0), Color("fff4b0"), 1.0)


## What you made rises over your head in a ring of sparks.
func _draw_craft(t: float) -> void:
	var at: Vector2 = (_world.player.position + Vector2(0, -29.0 - 8.0 * minf(1.0, t / 0.4))).round()
	if t > 0.3 and t < 0.85:
		var out := 9.0 + 5.0 * (t - 0.3) / 0.55
		for i in 8:
			var way := Vector2.from_angle(i * TAU / 8.0)
			draw_line(at + way * out, at + way * (out + 3.0), Color("ffd23c"), 1.0)
	draw_texture_rect_region(_icons, Rect2(at - Vector2(8, 8), Vector2(16, 16)), _icon_region())


## Which side of the body things are held on: the way you face, or your right.
func _face_side() -> float:
	return -1.0 if _world.player.facing.x < 0 else 1.0


func _icon_region() -> Rect2:
	return Icons.region(_tool)


## Where the rod's tip is, out towards the water.
func _rod_tip(to: Vector2, raise: float) -> Vector2:
	var hand: Vector2 = _world.player.position + Player.CHEST
	return hand + (to - hand).normalized() * 15.0 + Vector2(0, -9.0 - raise)


func _draw_rod(tip: Vector2) -> void:
	var hand: Vector2 = _world.player.position + Player.CHEST + Vector2(0, 2)
	draw_line(hand, tip, Color(0.07, 0.04, 0.12), 3.0)
	draw_line(hand, tip, Color("b8803f"), 1.0)


## The rod and line while you cast and wait.
func _draw_line_out() -> void:
	var fishing: Fishing = _world.fishing
	if not fishing.active:
		return
	var float_at := fishing.bobber_point()
	var fight := fishing.phase == Fishing.Phase.FIGHT
	var tip := _rod_tip(float_at, 2.0 + 5.0 * fishing.line if fight else 5.0 * (1.0 - fishing.cast_share()))
	_draw_rod(tip)
	draw_line(tip, float_at, Color(1, 1, 1, 0.8) if not fight or fishing.in_green() else Color("ff8a94"), 1.0)


## The rod whips up, the line comes back and the water splashes.
func _draw_reel(t: float) -> void:
	var water: Vector2 = _world.fishing.water()
	var tip := _rod_tip(water, 7.0 * sin(t * PI))
	_draw_rod(tip)
	var end := water.lerp(tip, ease(t, 2.0))
	draw_line(tip, end, Color(1, 1, 1, 0.8), 1.0)
	for i in 6:
		var way := Vector2.from_angle(PI + i * PI / 5.0)
		draw_rect(Rect2((water + way * (3.0 + 9.0 * t)).round(), Vector2(2, 2)), Color(0.75, 0.9, 1.0, 1.0 - t))


## Z's drifting up from the bed.
func _draw_sleep(t: float) -> void:
	var bed: Vector2 = _world.cell_to_world(GameState.bed)
	for i in 3:
		var rise := t * 1.5 - i * 0.25
		if rise <= 0.0 or rise >= 1.0:
			continue
		var at := (bed + Vector2(2.0 + 8.0 * rise, -6.0 - 18.0 * rise)).round()
		var size := 4.0 + 3.0 * rise
		var z := PackedVector2Array([at, at + Vector2(size, 0), at + Vector2(0, size), at + Vector2(size, size)])
		draw_polyline(z, Color(0.07, 0.04, 0.12, 1.0 - rise * 0.5), 3.0)
		draw_polyline(z, Color(0.85, 0.92, 1.0, 1.0 - rise * 0.5), 1.0)


## A burst where the fist lands. The punch itself is the character's own pose.
func _draw_punch(center: Vector2, t: float) -> void:
	if t < 0.3 or t > 0.8:
		return
	var at := (center + _swing_dir * Vector2(18, 14)).round()
	for spread: float in [-0.9, 0.0, 0.9]:
		var way := _swing_dir.rotated(spread)
		draw_line(at + way * 2.0, at + way * (4.0 + 6.0 * (t - 0.3)), Color(1, 1, 1, 0.9), 1.0)


func _draw_tool_swing(center: Vector2, t: float) -> void:
	var angle := tool_angle(_motion, _swing_dir, t)
	# a trail only while the tool is coming down
	if t > WIND_UP and t < 0.75:
		var back := tool_angle(_motion, _swing_dir, maxf(WIND_UP, t - 0.2))
		draw_arc(center, 18.0, back, back + angle_difference(back, angle), 10, Color(1, 1, 1, 0.6), 2.0)
