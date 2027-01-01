class_name Foe
extends Spitter
## One of an enemy family (families.gd) with a role of its own (3.3, D-157). Shooters do what a
## spitter does. Guards stop blows from the front, healers mend the others, diggers go under
## the ground and come up beside you. They help each other: see _heading(). (Like raider.gd, this
## must not name GameState or anything that does.)

enum Way { UP, SINKING, UNDER, RISING }

const SINK := 0.35            # seconds
const MOUND := preload("res://assets/art/mound.png")
const MOUND_CELL := 32
const GREEN := Color("7dff8a")
const CLANG := Color("fff4c0")

var id := "thorn_rusher"
var role := "rusher"

var _dash := 1.5              # seconds until the next dash
var _crouch := 0.0            # seconds left of getting ready for it
var _dashing := 0.0           # seconds left of it
var _dash_way := Vector2.ZERO
var _turn_left := 0.0         # a guard turns slowly: get round it
var _mend := 2.0              # seconds until the next healing
var _mending := 0.0           # seconds left of one
var _dig := 2.0               # seconds until the next dive
var _way := Way.UP
var _way_left := 0.0
var _last_open := Vector2.ZERO


func look() -> String:
	return id


func setup(world) -> void:
	super(world)
	role = Families.role(id)
	speed = Families.num(role, "speed")


## After the spawner has set health and damage.
func suit_role() -> void:
	hp = maxi(1, roundi(hp * Families.num(role, "hp")))
	max_hp = hp
	damage *= Families.num(role, "damage")


func _rule(key: String) -> float:
	return Families.num(role, key)


# --- Together ---------------------------------------------------------------------------------

## The others of its pack that are alive and near.
func _mates(reach: float) -> Array:
	return pack.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one != self and not one.is_dying() and one.global_position.distance_to(global_position) <= reach)


## Rushers wait for the slow ones. Shooters and healers stay behind a guard, and a guard goes
## between you and whoever needs it.
func _heading(to_player: Vector2) -> Vector2:
	var dist := maxf(1.0, to_player.length())
	match role:
		"rusher":
			if _crouch > 0.0 or _dashing > 0.0:
				return Vector2.ZERO
		"shooter":
			return _behind_guard(to_player) if _windup <= 0.0 and dist > Balance.num("spitter", "keep_away") and dist <= Balance.num("spitter", "range") else super(to_player)
		"healer":
			if _mending > 0.0:
				return Vector2.ZERO
			if dist < _rule("keep_away"):
				return -to_player / dist
			if _mates(INF).is_empty():
				return _closer(to_player)   # alone, it fights
			var hurt := _worst_hurt(INF)
			if hurt != null and hurt.global_position.distance_to(global_position) > _rule("reach") * 0.8:
				return (hurt.global_position - global_position).normalized()
			return _behind_guard(to_player)
		"guard":
			for mate: Enemy in _mates(90.0):
				if mate.role_name() in ["shooter", "healer"] and dist > CONTACT_RANGE * 2.5:
					var post: Vector2 = mate.global_position + (_world.player.global_position - mate.global_position).limit_length(_rule("stands_before"))
					if post.distance_to(global_position) > 6.0:
						return (post - global_position).normalized()
					if dist > 60.0:
						return Vector2.ZERO
					break
	var go := _closer(to_player)
	var rule: Dictionary = Families.data()["pack"]
	if role == "rusher" and dist > float(rule["wait_from"]) and not _mates(200.0).is_empty() and _mates(float(rule["wait_from"])).is_empty():
		go *= float(rule["wait_speed"])
	return go


func _closer(to_player: Vector2) -> Vector2:
	return to_player.normalized() if to_player.length() > CONTACT_RANGE * 0.6 else Vector2.ZERO


func _behind_guard(to_player: Vector2) -> Vector2:
	for mate: Enemy in _mates(120.0):
		if mate.role_name() == "guard":
			var spot: Vector2 = mate.global_position - (_world.player.global_position - mate.global_position).normalized() * float(Families.data()["pack"]["behind"])
			return (spot - global_position).normalized() if spot.distance_to(global_position) > 8.0 else Vector2.ZERO
	return super._heading(to_player) if role == "shooter" else (_closer(to_player) if to_player.length() > _rule("keep_away") * 1.6 else Vector2.ZERO)


## The one of the pack that lacks the largest share of its health.
func _worst_hurt(reach: float) -> Enemy:
	var worst: Enemy = null
	var left := 0.95
	for mate: Enemy in _mates(reach):
		var share := float(mate.hp) / maxi(1, mate.max_hp)
		if share < left and not mate.below:
			left = share
			worst = mate
	return worst


# --- Each frame -------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _dying:
		return
	_turn_left = maxf(0.0, _turn_left - delta)
	if _way != Way.UP:
		_tunnel(delta)
	else:
		super(delta)


func think(delta: float) -> void:
	match role:
		"shooter":
			super(delta)
		"rusher":
			_rush(delta)
		"healer":
			_care(delta)
		"digger":
			_dig -= delta
			if _dig <= 0.0 and not is_attacking():
				_try_dive()


## Crouches, then shoots forward in a straight line: step aside.
func _rush(delta: float) -> void:
	var to: Vector2 = _world.player.global_position - global_position
	_dash -= delta
	if _dashing > 0.0:
		_dashing -= delta
		_move(_dash_way * _rule("dash_speed") * delta)
		if to.length() <= CONTACT_RANGE and not _world.player.dead and not _world.apart(level, global_position):
			_dashing = 0.0
			_hit_cd = HIT_COOLDOWN
			touched_player.emit(damage, global_position)
	elif _crouch > 0.0:
		_crouch -= delta
		if _crouch <= 0.0:
			_dashing = _rule("dash")
	elif _dash <= 0.0 and not is_attacking() and to.length() >= _rule("from_px") and to.length() <= _rule("to_px") \
			and not _world.player.dead and not _world.in_safe_zone(_world.player.global_position) and _clear_shot():
		_dash = _rule("every")
		_crouch = _rule("windup")
		_dash_way = to.normalized()
		_face(to)


## Calls a light into its staff, then everyone hurt near it gets some health back.
func _care(delta: float) -> void:
	_mend -= delta
	if _mending > 0.0:
		_mending -= delta
		if _mending <= 0.0:
			mend()
	elif _mend <= 0.0 and _worst_hurt(_rule("reach")) != null:
		_mending = _rule("windup")
		_face(_worst_hurt(_rule("reach")).global_position - global_position)


## Returns how many it healed.
func mend() -> int:
	_mend = _rule("every")
	_world.weapons.mark("ring", global_position + Vector2(0, -4), _rule("reach") * 0.5, GREEN)
	var healed := 0
	for mate: Enemy in _mates(_rule("reach")):
		if mate.hp < mate.max_hp and not mate.below:
			mate.hp = mini(mate.max_hp, mate.hp + maxi(1, ceili(mate.max_hp * _rule("share"))))
			mate.queue_redraw()
			_world.weapons.mark("plus", mate.global_position + Vector2(0, mate.bar_y * 0.5), 8.0, GREEN)
			healed += 1
	return healed


func _pose(delta: float, moving: bool) -> void:
	super(delta, moving)
	if _mending > 0.0:
		_show("windup", 1.0 - _mending / _rule("windup"))
	elif _crouch > 0.0:
		_show("windup", 1.0 - _crouch / _rule("windup"))
	elif _dashing > 0.0:
		_show("strike", 0.0)


func daze() -> void:
	_crouch = 0.0
	_dashing = 0.0
	_windup = 0.0
	_on_hurt()
	super()


## Where to put it when the game is loaded: not inside a tree it was digging under.
func rests_at() -> Vector2:
	return _last_open if below else position


## A blow breaks off the healing.
func _on_hurt() -> void:
	if _mending > 0.0:
		_mending = 0.0
		_mend = _rule("every") * 0.5


# --- The shield ----------------------------------------------------------------------------------

func _face(way: Vector2) -> void:
	if role == "guard" and _turn_left > 0.0:
		return
	var was := [_row, _sprite.flip_h]
	super(way)
	if was != [_row, _sprite.flip_h]:
		_turn_left = Families.num("guard", "turn") if role == "guard" else 0.0


## Is the shield up, and between it and where a blow with this `push` comes from? Not while it
## hits out itself, and not when it is dazed.
func blocks(push: Vector2) -> bool:
	return role == "guard" and push != Vector2.ZERO and not is_attacking() and not _world.weapons.is_stunned(self) and looks_away(-push, _rule("front"))


func hurt(amount: int, push: Vector2 = Vector2.ZERO) -> void:
	if below:
		return
	if blocks(push):
		amount = maxi(1, roundi(amount * (1.0 - _rule("blocked"))))
		_world.weapons.mark("cross", global_position - push.normalized() * 8.0 + Vector2(0, -7), 6.0, CLANG)
		_world.audio.play("mine", 1.5)
		var shove := knockback
		knockback = 0.0   # it stands its ground
		super(amount, push)
		knockback = shove
		return
	super(amount, push)


# --- Under the ground -----------------------------------------------------------------------------

## Earth it can dig through: no water, no rock, nothing built, no other height.
func _soft(at: Vector2) -> bool:
	var cell: Vector2i = _world.cell_on(at, level)
	var type: int = _world.get_tile(cell)
	if _world.heights.at(cell) != _world.heights.at(_world.cell_on(global_position, level)) or _world.building.piece_at(cell) != "" \
			or _world.cover_at(cell) >= 0 or _world.building.is_enclosed(cell):
		return false
	return TileDefs.is_walkable(type) or TileDefs.harvest(type).get("sound", "") == "chop"


func _try_dive() -> void:
	var dist := global_position.distance_to(_world.player.global_position)
	if dist < _rule("from_px") or dist > _rule("to_px") or _world.player.dead or _world.apart(level, global_position) \
			or _world.in_safe_zone(_world.player.global_position) or not _soft(global_position):
		return
	_way = Way.SINKING
	_way_left = SINK
	_last_open = global_position
	_world.audio.play("mine", 0.8)


func _tunnel(delta: float) -> void:
	_way_left -= delta
	_anim += delta
	queue_redraw()
	match _way:
		Way.SINKING:
			_sprite.scale = Vector2(1.0 + 0.2 * (1.0 - _way_left / SINK), maxf(0.05, _way_left / SINK))
			if _way_left <= 0.0:
				_way = Way.UNDER
				_way_left = _rule("longest")
				below = true
				_sprite.hide()
		Way.UNDER:
			var to: Vector2 = _world.player.global_position - global_position
			var next := global_position + to.normalized() * _rule("under_speed") * delta
			if _soft(next) and not _world.in_safe_zone(next):
				global_position = next
				if _world.bodies.creature_can_go(self, next):
					_last_open = next
			else:
				_way_left = 0.0
			if _way_left <= 0.0 or to.length() <= CONTACT_RANGE:
				global_position = _last_open
				_way = Way.RISING
				_way_left = _rule("warning")
				_world.audio.play("mine", 1.1)
		Way.RISING:
			if _way_left <= 0.0:
				_come_up()


func _come_up() -> void:
	_way = Way.UP
	below = false
	_dig = _rule("every")
	_hit_cd = 0.6
	_sprite.show()
	_sprite.scale = Vector2(0.8, 1.35)
	create_tween().tween_property(_sprite, "scale", Vector2.ONE, 0.2)
	_last_pos = global_position
	var to: Vector2 = _world.player.global_position - global_position
	_face(to)
	_world.effects.puff(_world.cell_on(global_position, level))
	if to.length() <= _rule("reach") and not _world.player.dead and not _world.apart(level, global_position):
		touched_player.emit(damage, global_position)


func _shows_bar() -> bool:
	return not below


func _draw() -> void:
	super()
	if _way == Way.UP or _dying:
		return
	var step := int(_anim * (16.0 if _way == Way.RISING else 9.0)) % 4
	var shake := Vector2(roundf(sin(_anim * 50.0)), 0) if _way == Way.RISING else Vector2.ZERO
	draw_texture_rect_region(MOUND, Rect2(Vector2(-16, -24) + shake, Vector2(MOUND_CELL, MOUND_CELL)),
		Rect2(step * MOUND_CELL, int(Families.family(id)["mound"]) * MOUND_CELL, MOUND_CELL, MOUND_CELL))
