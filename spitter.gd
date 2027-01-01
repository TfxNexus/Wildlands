class_name Spitter
extends Enemy
## A night slime that shoots (1.8). Keeps its distance, swells for a moment, then spits.
## Walls, rocks and trees give cover, and a shield facing the glob blocks it.

var _cooldown := 1.0
var _windup := 0.0  # seconds left before the glob leaves


func look() -> String:
	return "spitter"


## Back off when crowded, close in when too far or without a clear shot, otherwise hold.
func _heading(to_player: Vector2) -> Vector2:
	var dist := to_player.length()
	if _windup > 0.0:
		return Vector2.ZERO
	if dist < Balance.num("spitter", "keep_away"):
		return -to_player / dist
	if dist > Balance.num("spitter", "range") or not _clear_shot():
		return super._heading(to_player)
	return Vector2.ZERO


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not _dying:
		think(delta)


## Cooldown, wind-up and shot (also used by the tests).
func think(delta: float) -> void:
	var player: Player = _world.player
	_cooldown = maxf(0.0, _cooldown - delta)
	if _windup > 0.0:
		_windup -= delta
		if _windup <= 0.0:
			_spit()
		return
	if _cooldown > 0.0 or player.dead or _world.in_safe_zone(player.global_position) \
			or global_position.distance_to(player.global_position) > Balance.num("spitter", "range") \
			or not _clear_shot():
		return
	_windup = Balance.num("spitter", "windup")
	_face(_world.player.global_position - global_position)


## It flattens before it spits, and gapes as the glob leaves.
func _pose(delta: float, moving: bool) -> void:
	super._pose(delta, moving)
	if _windup > 0.0:
		_show("windup", 1.0 - _windup / Balance.num("spitter", "windup"))
	elif _cooldown > Balance.num("spitter", "cooldown") - Balance.num("attack", "strike"):
		_show("strike", 0.0)


func _spit() -> void:
	_cooldown = Balance.num("spitter", "cooldown")
	_shoot(damage * Balance.num("spitter", "shot_damage"), Balance.num("spitter", "range"), Color(Families.family(look())["glob"]))
