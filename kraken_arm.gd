class_name KrakenArm
extends Creature
## One arm of the kraken (kraken.gd). Foam boils where it will come up; then it rises, draws back
## and slams down ahead of it, once. It stays up for a while, and every hit on it hurts the kraken.

const WARN := 1.0
const RISE := 0.35
const DRAW_BACK := 0.45
const SLAM := 0.3
const STAY := 3.2
const SINK := 0.4
const REACH := 19.0          # px ahead of it where it lands
const WIDE := 13.0           # px around that, as well as half your boat

var kraken: Boss            # a Kraken; naming it here would make a circle
var _way := Vector2.DOWN
var _clock := 0.0
var _hit := false


func setup(world, owner_: Boss, way: Vector2) -> void:
	_world = world
	kraken = owner_
	_way = way
	knockback = 0.0
	hp = 1


func _ready() -> void:
	_dress("kraken_arm")
	hit_radius = 15.0
	_sprite.visible = false
	add_child(_sprite)
	_face(_way)


func is_up() -> bool:
	return not _dying and _clock > WARN + RISE * 0.5 and _clock < WARN + RISE + DRAW_BACK + SLAM + STAY


func _physics_process(delta: float) -> void:
	if _dying:
		return
	_clock += delta
	_anim += delta
	_hurt_left = maxf(0.0, _hurt_left - delta)
	queue_redraw()
	var t := _clock - WARN
	if t < 0.0:
		return
	if not _sprite.visible:
		_sprite.visible = true
		_world.audio.play("splash", 1.2)
	if t < RISE:
		_show("die", 1.0 - t / RISE)
		return
	t -= RISE
	if t < DRAW_BACK:
		_show("windup", t / DRAW_BACK)
		return
	t -= DRAW_BACK
	if t < SLAM:
		_show("strike", 0.0)
		if not _hit:
			_hit = true
			_slam()
		return
	t -= SLAM
	if t < STAY:
		_pose(0.0, true)
	else:
		sink()


func _slam() -> void:
	_world.audio.play("splash", 0.85)
	var gap: Vector2 = ((_world.player.global_position - (global_position + _way * REACH)).abs() - _world.player.hull).max(Vector2.ZERO)
	if gap.length() <= WIDE and not _world.player.diving and is_instance_valid(kraken):
		kraken.touched_player.emit(kraken.damage, global_position)


## Hits go to the kraken.
func hurt(amount: int, push: Vector2 = Vector2.ZERO) -> void:
	if not is_up() or not is_instance_valid(kraken):
		return
	_hurt_left = HURT_SECONDS
	_sprite.modulate = Color(2, 2, 2)
	create_tween().tween_property(_sprite, "modulate", _tint, 0.15)
	_world.impacts.hit_creature(global_position, push, false)
	(kraken as Variant).wound(amount, global_position)


func sink() -> void:
	if _dying:
		return
	_dying = true
	queue_redraw()
	if not _sprite.visible:
		queue_free()
		return
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void: _show("die", t), 0.0, 1.0, SINK)
	tw.tween_callback(queue_free)


func _shows_bar() -> bool:
	return false


func _draw() -> void:
	if _dying:
		return
	if _clock < WARN:   # a dark shape below, and foam that closes in
		var t := _clock / WARN
		_ring(self, 9.0 + 5.0 * t, Color(0.05, 0.08, 0.2, 0.45 * t), true, 0.0)
		_ring(self, 24.0 - 10.0 * t, Color(0.92, 0.98, 1.0, 0.35 + 0.5 * t), false, _anim * 2.0)
	foam(self, 11.0, clampf(_clock / WARN, 0.0, 1.0), _anim)


## Broken white rings on the water, half as deep as wide.
static func foam(on: CanvasItem, radius: float, share: float, time: float) -> void:
	_ring(on, radius + sin(time * 4.0) * 0.8, Color(0.92, 0.98, 1.0, 0.75 * share), false, time * 0.7)
	_ring(on, radius + 4.5 + sin(time * 3.0 + 1.0), Color(0.75, 0.9, 1.0, 0.4 * share), false, -time * 0.5)


static func _ring(on: CanvasItem, radius: float, colour: Color, full: bool, turn: float) -> void:
	if full:
		var shape := PackedVector2Array()
		for i in 24:
			shape.append(Vector2.from_angle(TAU * i / 24.0) * Vector2(radius, radius * 0.55))
		on.draw_colored_polygon(shape, colour)
		return
	for i in 40:
		if (i * 7 + int(radius)) % 10 < 7:
			var at := (Vector2.from_angle(TAU * i / 40.0 + turn) * Vector2(radius, radius * 0.55)).round()
			on.draw_rect(Rect2(at, Vector2(2, 1)), colour)
