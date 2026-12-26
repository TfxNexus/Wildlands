class_name HandEffects
extends Node2D
## What your hands do: the tool swing, and cracks and a bar on trees and rocks being broken.

## Seconds each motion takes. All stay under HandControls.REPEAT, so holding the button
## never cuts one off.
const MOTIONS := {"swing": 0.22, "chop": 0.28, "mine": 0.3, "punch": 0.18}
const WIND_UP := 0.3    # share of a chop or mine spent raising the tool (hits count at once)
const SKIN := Color("e8b088")
const FORGET := 6.0     # a half-broken block heals after this long

var damage := {}        # cell -> {"hits", "need", "age"}

var _world: Node2D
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
	_swing_dir = Vector2(way)
	_motion = motion_for(id)
	_swing_time = MOTIONS[_motion]
	_swing_left = _swing_time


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
	if _motion == "swing":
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
	_swing_left = maxf(0.0, _swing_left - delta)
	for cell: Vector2i in damage.keys():
		damage[cell]["age"] += delta
		if damage[cell]["age"] > FORGET:
			clear(cell)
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
	if _swing_left <= 0.0:
		return
	var t := 1.0 - _swing_left / _swing_time
	var center: Vector2 = _world.player.position + Vector2(0, -4)
	match _motion:
		"punch":
			_draw_punch(center, t)
		"chop", "mine":
			_draw_tool_swing(center, t)
		_:
			var angle := _swing_dir.angle() + lerpf(-1.4, 1.2, t)
			draw_arc(center, 13.0, _swing_dir.angle() - 1.4, angle, 10, Color(1, 1, 1, 0.55), 2.0)
			_draw_tool(center + Vector2.from_angle(angle) * 11.0, angle, 1.0)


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
