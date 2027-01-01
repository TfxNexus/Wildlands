class_name Kraken
extends Boss
## The boss of the open sea (3.1, D-150). You call it from a boat with a bait. Its arms come up
## beside you and slam down: foam shows where, so sail on. An arm stays up for a while, and hitting
## it hurts the kraken. After a few arms the head comes up further off and spits ink. Below half
## its health the arms come two at a time. It can't follow you into shallow water or ashore.

const ARMS := 3                 # before the head comes up
const ARM_EVERY := [2.5, 1.9]   # seconds between two, at first and below half its health
const REST := 1.6               # seconds under water before the first arm and after the head
const RISE := 0.6
const UP := 6.0                 # seconds the head stays
const INK_EVERY := 1.5
const INK := Color("5a3a78")
const INK_SHARE := 0.5          # of its damage
const INK_REACH := 220.0
const HEAD_FAR := [74.0, 104.0] # px from you
const BITE := 30.0              # px from its middle to your boat
const SHALLOW_SECONDS := 4.0    # then it lets you go
const DEPTH := 3                # tiles from land: no less for it

var arms := []                  # of KrakenArm
var gone := false               # it gave up

var _sent := 0
var _inked := 0.0
var _safe := 0.0


func _ready() -> void:
	_dress("kraken")
	_sprite.visible = false
	add_child(_sprite)
	_phase = "under"


func is_up() -> bool:
	return _phase == "head" and _clock > RISE * 0.5


## What you can hit of it now.
func targets() -> Array:
	var out: Array = arms.filter(func(arm: Variant) -> bool: return is_instance_valid(arm) and arm.is_up())
	if is_up():
		out.append(self)
	return out


static func is_deep(world: Node2D, cell: Vector2i) -> bool:
	return Levels.of(cell) == 0 and world.get_tile(cell) == world.T.WATER and int(world.water_depth(cell)) > DEPTH


func _physics_process(delta: float) -> void:
	if _dying or gone:
		return
	var player: Node2D = _world.player
	arms = arms.filter(func(arm: Variant) -> bool: return is_instance_valid(arm))
	_clock += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	var away: bool = player.dead or not player.boating or player.diving or not is_deep(_world, _world.world_to_cell(player.position))
	_safe = _safe + delta if away else 0.0
	if _safe >= SHALLOW_SECONDS:
		gone = true
		return
	match _phase:
		"under":
			global_position = player.global_position   # it follows below you
			if not away and _clock >= (REST if _sent == 0 else ARM_EVERY[int(_halved)]):
				if _sent >= ARMS:
					_come_up()
				else:
					_send()
					if _halved:
						_send()
					_sent += 1
					_clock = 0.0
		"head":
			_head(delta, player)
		"down":
			_show("die", _clock / RISE)
			if _clock >= RISE:
				_sprite.visible = false
				_sent = 0
				_enter("under")
	queue_redraw()


## Deep enough, and not over a pale bank.
func _has_room(at: Vector2) -> bool:
	var cell: Vector2i = _world.world_to_cell(at)
	return is_deep(_world, cell) and not _world.seabed.is_bank(cell)


## One arm beside the boat, or ahead of a fast one.
func _send() -> void:
	var player: Node2D = _world.player
	var hull: Vector2 = player.hull
	for i in 10:
		var way := Vector2.from_angle(randf() * TAU)
		var at: Vector2 = player.global_position + way * (hull + Vector2(17, 15))
		if _has_room(at) and arms.all(func(arm: KrakenArm) -> bool: return arm.position.distance_to(at) > 22.0):
			var arm := KrakenArm.new()
			arm.setup(_world, self, -way)
			arm.position = at
			arms.append(arm)
			_world.add_child(arm)
			return


func _come_up() -> void:
	for i in 24:   # never south of you: it looks you in the eye
		var at: Vector2 = _world.player.global_position + Vector2.from_angle(randf_range(PI - 0.25, TAU + 0.25)) * randf_range(HEAD_FAR[0], HEAD_FAR[1])
		if _has_room(at):
			global_position = at
			_inked = 0.0
			_sprite.visible = true
			_enter("head")
			_world.audio.play("splash", 0.7)
			return
	_sent = 0   # no room here: more arms instead
	_clock = 0.0


func _head(delta: float, player: Node2D) -> void:
	var to: Vector2 = player.global_position - global_position
	_face(to)
	if _clock < RISE:
		_show("die", 1.0 - _clock / RISE)
		return
	_pose(delta, false)
	_inked += delta
	var left := INK_EVERY - _inked
	if left < 0.35:
		_show("windup", 1.0 - left / 0.35)
	if _inked >= INK_EVERY:
		_inked = 0.0
		_touch = TOUCH_SECONDS
		_shoot(damage * INK_SHARE, INK_REACH, INK)
	_touch = maxf(0.0, _touch - delta)
	if ((to.abs() - player.hull).max(Vector2.ZERO)).length() < BITE and _cooldown <= 0.0:
		_cooldown = HIT_COOLDOWN * 1.5
		_touch = TOUCH_SECONDS
		touched_player.emit(damage, global_position)
	if _touch > 0.0:
		_show("strike", 0.0)
	if _clock >= RISE + UP:
		_enter("down")
		_world.audio.play("splash", 0.7)


## A hit on one of its arms.
func wound(amount: int, at: Vector2) -> void:
	if _dying or hp <= 0:
		return
	if hp > amount:
		hp -= amount
		_on_hurt()
		return
	if not is_up():
		global_position = at   # it comes up here for the last time
	hp = 1
	hurt(1)


func _die() -> void:
	for arm: Variant in arms:
		if is_instance_valid(arm):
			arm.sink()
	_sprite.visible = true
	_world.audio.play("splash", 0.6)
	super()


## Takes its arms along.
func leave() -> void:
	for arm: Variant in arms:
		if is_instance_valid(arm):
			arm.sink()
	queue_free()


func _draw() -> void:
	if _sprite.visible and not _dying:
		KrakenArm.foam(self, 27.0, minf(1.0, _clock / RISE) if _phase == "head" else 1.0 - _clock / RISE, _anim)
