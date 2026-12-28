class_name HandEffects
extends Node2D
## What your hands do: the tool swing, and cracks and a bar on trees and rocks being broken.

## Seconds each motion takes. All stay under HandControls.REPEAT, so holding the button
## never cuts one off.
const MOTIONS := {"swing": 0.22, "chop": 0.28, "mine": 0.3, "punch": 0.18,
	"eat": 0.55, "drink": 0.6, "heal": 0.6, "wear": 0.5, "craft": 0.6,
	"pick": 0.3, "toss": 0.22, "reel": 0.45, "sleep": 1.6}
const PUFF := 0.3       # seconds of dust where something is put down or broken
const WEAR_HEIGHT := {"head": -15.0, "body": -4.0, "feet": 3.0}   # from the player node
const WIND_UP := 0.3    # share of a chop or mine spent raising the tool (hits count at once)
const SKIN := Color("e8b088")
const FORGET := 6.0     # a half-broken block heals after this long

var damage := {}        # cell -> {"hits", "need", "age"}

var _world: Node2D
var _puffs: Array[Dictionary] = []   # {"at", "age"}
var _gained: Array[Dictionary] = []  # {"id", "age"}: loot that just reached your bag
var _door: Sprite2D                 # the door being walked through
var _swing_left := 0.0
var _swing_time := 0.22
var _motion := "swing"
var _swing_dir := Vector2.DOWN
var _tool := ""
var _icons: Texture2D = load(Hud.ICONS_PATH)


func _init(world: Node2D) -> void:
	_world = world
	z_index = 20


func swing(id: String, way: Vector2i) -> void:
	_tool = id
	_swing_dir = Vector2(way).normalized()
	_motion = motion_for(id)
	_swing_time = MOTIONS[_motion]
	_swing_left = _swing_time


## Eating, drinking, healing or putting something on: the item is shown being used.
func use(motion: String, id: String, way: Vector2 = Vector2.ZERO) -> void:
	_tool = id
	_swing_dir = way.normalized() if way != Vector2.ZERO else Vector2(_world.player.facing)
	_motion = motion
	_swing_time = MOTIONS[motion]
	_swing_left = _swing_time


## A small icon that hops over your head when loot reaches your bag.
func gained(id: String) -> void:
	_gained.append({"id": id, "age": 0.0})
	if _gained.size() > 3:
		_gained.pop_front()


## Dust around the foot of a tile.
func puff(cell: Vector2i) -> void:
	_puffs.append({"at": _world.ground.map_to_local(cell), "age": 0.0})


## A quick squash and spring back: something landing, or a chest lid.
func pop(sprite: Sprite2D) -> void:
	if sprite == null:
		return
	sprite.scale = Vector2(1.3, 0.65)
	var bounce := sprite.create_tween()
	bounce.tween_interval(0.1)   # hold the squash long enough to see
	bounce.tween_property(sprite, "scale", Vector2.ONE, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A door folds aside while you stand in it and shuts behind you.
func _update_door(delta: float) -> void:
	var cell: Vector2i = _world.world_to_cell(_world.player.position)
	var here: Sprite2D = null
	if _world.get_tile(cell) == _world.T.DOOR:
		here = _world._chunks.objects.get(cell)
	if here != _door:
		if is_instance_valid(_door):
			_door.create_tween().tween_property(_door, "scale:x", 1.0, 0.15)
		_door = here
	if is_instance_valid(_door):
		_door.scale.x = move_toward(_door.scale.x, 0.25, delta * 6.0)


## Bare hands punch, axes chop, pickaxes mine, anything else keeps the plain swing.
static func motion_for(id: String) -> String:
	if id == "":
		return "punch"
	var kind := ItemDefs.tool_kind(id)
	return kind if kind == "chop" or kind == "mine" else "swing"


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


## How far the character leans, so the body moves with the arm.
func _lean(t: float) -> Vector2:
	if _motion == "pick":
		return _swing_dir * roundf(2.0 * sin(t * PI)) + Vector2(0, roundf(2.0 * sin(t * PI)))
	if _motion == "toss":
		return _swing_dir * roundf(2.0 * sin(t * PI))
	if _motion != "punch" and _motion != "chop" and _motion != "mine":
		return Vector2.ZERO
	if _motion == "punch":
		return _swing_dir * roundf(3.0 * sin(t * PI))
	if t < WIND_UP:
		return -_swing_dir
	return _swing_dir * 2.0 if t < 0.8 else Vector2.ZERO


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
		var home: float = _world.ground.map_to_local(cell).x
		var shake := sprite.create_tween()
		shake.tween_property(sprite, "position:x", home + 2.0 * signf(_swing_dir.x + 0.1), 0.05)
		shake.tween_property(sprite, "position:x", home, 0.08)
	return false


func clear(cell: Vector2i) -> void:
	damage.erase(cell)
	var sprite: Sprite2D = _world._chunks.objects.get(cell)
	if sprite != null:
		sprite.self_modulate = Color.WHITE


func _process(delta: float) -> void:
	_world.player.held_item = _world.inventory.held()
	_world.player.equipment = GameState.equipment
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
	_update_door(delta)
	var t := 1.0 - _swing_left / _swing_time
	_world.player.lean(_lean(t) if _swing_left > 0.0 else Vector2.ZERO)
	queue_redraw()


func _draw() -> void:
	for cell: Vector2i in damage:
		var done: float = damage[cell]["hits"] / float(damage[cell]["need"])
		var at: Vector2 = _world.ground.map_to_local(cell)
		# more cracks as it takes more damage
		var cracks := [[0, -6, -3, -2], [-3, -2, -1, 1], [1, -5, 4, -1], [-1, 1, -5, 3], [4, -1, 2, 4], [-1, 1, 1, 6]]
		for i in ceili(done * cracks.size()):
			var c: Array = cracks[i]
			var from := at + Vector2(c[0], c[1])
			var to := at + Vector2(c[2], c[3])
			draw_line(from, to, Color(0.08, 0.05, 0.08, 0.95), 2.5)
			draw_line(from, to, Color(1.0, 0.95, 0.8, 0.95), 1.0)
		var bar := Rect2(at + Vector2(-9, -20), Vector2(18, 4))
		draw_rect(bar, Color(0.07, 0.04, 0.12, 0.9))
		draw_rect(Rect2(bar.position + Vector2.ONE, Vector2(16.0 * (1.0 - done), 2)), Color("ffd23c"))
	for dust in _puffs:
		var done: float = dust["age"] / PUFF
		for i in 8:
			var way := Vector2.from_angle(i * TAU / 8.0) * Vector2(1.0, 0.5)
			var bit: Vector2 = (dust["at"] + Vector2(0, 4) + way * (6.0 + 9.0 * done)).round()
			draw_rect(Rect2(bit, Vector2(3, 3)), Color(0.93, 0.87, 0.74, 1.0 - done))
	_draw_line_out()
	for got in _gained:
		var done: float = got["age"] / 0.5
		var at: Vector2 = (_world.player.position + Vector2(0, -16.0 - 10.0 * sin(done * PI / 2.0))).round()
		draw_texture_rect_region(_icons, Rect2(at - Vector2(5, 5), Vector2(10, 10)),
			Rect2(ItemDefs.icon_index(got["id"]) * 16, 0, 16, 16), Color(1, 1, 1, minf(1.0, 3.0 * (1.0 - done))))
	if _swing_left <= 0.0:
		return
	var t := 1.0 - _swing_left / _swing_time
	var center: Vector2 = _world.player.position + Vector2(0, -4)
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
		"pick":
			_draw_hand(center + Vector2(0, 5) + _swing_dir * (4.0 + 7.0 * sin(t * PI)))
		"toss":
			_draw_hand(center + _swing_dir * (4.0 + 7.0 * minf(1.0, t * 2.0)) + Vector2(0, -5.0 * sin(t * PI)))
		"reel":
			_draw_reel(t)
		"sleep":
			_draw_sleep(t)
		_:
			var angle := _swing_dir.angle() + lerpf(-1.4, 1.2, t)
			draw_arc(center, 13.0, _swing_dir.angle() - 1.4, angle, 10, Color(1, 1, 1, 0.55), 2.0)
			_draw_tool(center + Vector2.from_angle(angle) * 11.0, angle, 1.0)


## Food or a drink lifted to the mouth: food gets smaller with each bite and drops
## crumbs, a drink tips up and drips.
func _draw_mouthful(t: float) -> void:
	var face: Vector2 = _world.player.position + Vector2(_face_side() * 5.0, -8.0)
	var at := (face + Vector2(0, 7.0 * (1.0 - minf(1.0, t / 0.25)))).round()
	var eating := _motion == "eat"
	var size := 12.0 if not eating or t < 0.45 else (9.0 if t < 0.75 else 6.0)
	var tip := 0.0 if eating or t < 0.25 else -0.9 * _face_side()
	draw_set_transform(at, tip)
	draw_texture_rect_region(_icons, Rect2(-size / 2.0, -size / 2.0, size, size), _icon_region())
	draw_set_transform(Vector2.ZERO)
	if t < 0.3:
		return
	var color := Color("e8b45c") if eating else Color("7ccaff")
	for i in 3:
		var fall := fmod(t * 3.0 + i / 3.0, 1.0)
		var bit := (face + Vector2((i - 1) * 3.0, 2.0 + 9.0 * fall)).round()
		draw_rect(Rect2(bit, Vector2(2, 2)), Color(color, 1.0 - fall))


## The remedy held to the chest, then green crosses rising.
func _draw_heal(t: float) -> void:
	var here: Vector2 = _world.player.position
	if t < 0.45:
		var at := (here + Vector2(_face_side() * 6.0, -3.0)).round()
		draw_texture_rect_region(_icons, Rect2(at - Vector2(6, 6), Vector2(12, 12)), _icon_region())
	for i in 3:
		var rise := clampf((t - 0.2 - i * 0.12) / 0.5, 0.0, 1.0)
		if rise <= 0.0 or rise >= 1.0:
			continue
		var at := (here + Vector2([-8.0, 8.0, 1.0][i], -2.0 - 16.0 * rise)).round()
		draw_rect(Rect2(at + Vector2(-2, -1), Vector2(5, 3)), Color(0.05, 0.16, 0.08))
		draw_rect(Rect2(at + Vector2(-1, -2), Vector2(3, 5)), Color(0.05, 0.16, 0.08))
		draw_rect(Rect2(at + Vector2(-1, 0), Vector2(3, 1)), Color("7dff8a"))
		draw_rect(Rect2(at + Vector2(0, -1), Vector2(1, 3)), Color("7dff8a"))


## The piece comes down onto the head, body or feet, then glints.
func _draw_wear(t: float) -> void:
	var on: Vector2 = _world.player.position + Vector2(0, WEAR_HEIGHT.get(ItemDefs.slot(_tool), -3.0))
	if t < 0.6:
		var at := (on + Vector2(0, -14.0 * (1.0 - t / 0.6))).round()
		draw_texture_rect_region(_icons, Rect2(at - Vector2(6, 6), Vector2(12, 12)), _icon_region())
		return
	var out := 5.0 + 8.0 * (t - 0.6) / 0.4
	for i in 4:
		var way := Vector2.from_angle(PI / 4.0 + i * PI / 2.0)
		draw_line(on + way * out, on + way * (out + 3.0), Color("fff4b0"), 1.0)


## What you made rises over your head in a ring of sparks.
func _draw_craft(t: float) -> void:
	var at: Vector2 = (_world.player.position + Vector2(0, -18.0 - 9.0 * minf(1.0, t / 0.4))).round()
	if t > 0.3 and t < 0.85:
		var out := 9.0 + 5.0 * (t - 0.3) / 0.55
		for i in 8:
			var way := Vector2.from_angle(i * TAU / 8.0)
			draw_line(at + way * out, at + way * (out + 3.0), Color("ffd23c"), 1.0)
	draw_texture_rect_region(_icons, Rect2(at - Vector2(7, 7), Vector2(14, 14)), _icon_region())


## Which side of the body things are held on: the way you face, or your right.
func _face_side() -> float:
	return -1.0 if _world.player.facing.x < 0 else 1.0


func _icon_region() -> Rect2:
	return Rect2(ItemDefs.icon_index(_tool) * 16, 0, 16, 16)


func _draw_hand(at: Vector2) -> void:
	var pos := at.round()
	draw_rect(Rect2(pos - Vector2(3, 3), Vector2(6, 6)), Color(0.07, 0.04, 0.12))
	draw_rect(Rect2(pos - Vector2(2, 2), Vector2(4, 4)), SKIN)


## Where the rod's tip is, out towards the water.
func _rod_tip(to: Vector2, raise: float) -> Vector2:
	var hand: Vector2 = _world.player.position + Vector2(0, -4)
	return hand + (to - hand).normalized() * 9.0 + Vector2(0, -7.0 - raise)


func _draw_rod(tip: Vector2) -> void:
	var hand: Vector2 = _world.player.position + Vector2(0, -3)
	draw_line(hand, tip, Color(0.07, 0.04, 0.12), 3.0)
	draw_line(hand, tip, Color("b8803f"), 1.0)


## The rod and line while you cast and wait.
func _draw_line_out() -> void:
	var fishing: Fishing = _world.fishing
	if not fishing.active:
		return
	var float_at := fishing.bobber_point()
	var tip := _rod_tip(float_at, 5.0 * (1.0 - fishing.cast_share()))
	_draw_rod(tip)
	draw_line(tip, float_at, Color(1, 1, 1, 0.8), 1.0)


## The rod whips up, the line comes back and the water splashes.
func _draw_reel(t: float) -> void:
	var water: Vector2 = _world.ground.map_to_local(_world.fishing.cell)
	var tip := _rod_tip(water, 7.0 * sin(t * PI))
	_draw_rod(tip)
	var end := water.lerp(tip, ease(t, 2.0))
	draw_line(tip, end, Color(1, 1, 1, 0.8), 1.0)
	for i in 6:
		var way := Vector2.from_angle(PI + i * PI / 5.0)
		draw_rect(Rect2((water + way * (3.0 + 9.0 * t)).round(), Vector2(2, 2)), Color(0.75, 0.9, 1.0, 1.0 - t))


## Z's drifting up from the bed.
func _draw_sleep(t: float) -> void:
	var bed: Vector2 = _world.ground.map_to_local(GameState.bed)
	for i in 3:
		var rise := t * 1.5 - i * 0.25
		if rise <= 0.0 or rise >= 1.0:
			continue
		var at := (bed + Vector2(2.0 + 8.0 * rise, -6.0 - 18.0 * rise)).round()
		var size := 4.0 + 3.0 * rise
		var z := PackedVector2Array([at, at + Vector2(size, 0), at + Vector2(0, size), at + Vector2(size, size)])
		draw_polyline(z, Color(0.07, 0.04, 0.12, 1.0 - rise * 0.5), 3.0)
		draw_polyline(z, Color(0.85, 0.92, 1.0, 1.0 - rise * 0.5), 1.0)


## A fist jabbing out and back, with a small burst at full reach.
func _draw_punch(center: Vector2, t: float) -> void:
	var at := (center + Vector2(0, 2) + _swing_dir * (5.0 + 9.0 * sin(t * PI))).round()
	draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), Color(0.07, 0.04, 0.12))
	draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), SKIN)
	if t > 0.35 and t < 0.75:
		for spread: float in [-0.8, 0.0, 0.8]:
			var way := _swing_dir.rotated(spread)
			draw_line(at + way * 5.0, at + way * 8.0, Color(1, 1, 1, 0.9), 1.0)


func _draw_tool_swing(center: Vector2, t: float) -> void:
	var angle := tool_angle(_motion, _swing_dir, t)
	# a trail only while the tool is coming down
	if t > WIND_UP and t < 0.75:
		var back := tool_angle(_motion, _swing_dir, maxf(WIND_UP, t - 0.2))
		draw_arc(center, 13.0, back, back + angle_difference(back, angle), 10, Color(1, 1, 1, 0.6), 2.0)
	var turn := signf(angle_difference(tool_angle(_motion, _swing_dir, WIND_UP), tool_angle(_motion, _swing_dir, 1.0)))
	_draw_tool(center + Vector2.from_angle(angle) * 11.0, angle, -turn)


## The held item's icon, head pointing along `angle`. `side` -1 mirrors it, so an axe
## blade can face the way it is travelling.
func _draw_tool(at: Vector2, angle: float, side: float) -> void:
	if _tool == "":
		return
	draw_set_transform_matrix(Transform2D(angle, at) * Transform2D.FLIP_Y.scaled(Vector2(1, -side)) \
		* Transform2D(PI / 4.0, Vector2.ZERO))
	draw_texture_rect_region(_icons, Rect2(-8, -8, 16, 16), Rect2(ItemDefs.icon_index(_tool) * 16, 0, 16, 16))
	draw_set_transform(Vector2.ZERO)
