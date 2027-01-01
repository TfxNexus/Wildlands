class_name Enemy
extends Creature
## A night slime. Chases the player, hurts on contact, keeps away from campfires. Later on it
## gnaws at the wood that stops it (siege.gd).
## The world (parent) provides bodies, in_safe_zone() and `player`.

signal touched_player(amount: float, from: Vector2)
signal died

const SPEED := 28.0              # the player walks at 80
const DAMAGE := 10.0             # on day 1; see Difficulty
const HIT_COOLDOWN := 1.0
const NOTHING := Vector2i.MAX
const STUCK_CHECK_SECONDS := 1.0  # every second, check whether a wall is holding us
const STUCK_MOVE_MIN := 3.0       # moved less than this (px) while blocked = stuck
const STUCK_DETOUR_SECONDS := 1.2
const STUCK_LIMIT := 5            # this many stuck checks in a row: give up and despawn

var speed := SPEED
var pack: Array = []          # those it came with, itself too

var _hit_cd := 0.0
var _wall_hit := false
var _gnawed := NOTHING        # the piece of wood that stops it
var _bites := false              # this attack is for that, not for the player
var _check_timer := 0.0
var _last_pos := Vector2.ZERO
var _stuck := 0
var _detour_dir := Vector2.ZERO
var _detour_time := 0.0


func setup(world) -> void:
	_world = world
	hp = 3  # the spawner sets these from the difficulty level
	damage = DAMAGE
	night = true


## Its name in assets/art/creatures/.
func look() -> String:
	return "slime"


## What it does in a pack (families.gd).
func role_name() -> String:
	return Families.role(look())


## Where a saved one comes back.
func rests_at() -> Vector2:
	return position


func _ready() -> void:
	_dress(look())
	add_child(ContactShadow.new(14, 1.0))
	add_child(_sprite)
	_last_pos = global_position


func _physics_process(delta: float) -> void:
	if _dying:
		return
	if _world.in_safe_zone(global_position):
		despawn()  # a campfire was placed on top of us: the slime flees
		return
	_hit_cd = maxf(0.0, _hit_cd - delta)
	var player: Node2D = _world.player
	var to_player: Vector2 = player.global_position - global_position
	var dist := to_player.length()
	var dir := Vector2.ZERO
	if is_attacking():
		pass   # it stands still for it
	elif _detour_time > 0.0:
		_detour_time -= delta
		dir = _detour_dir
	elif not player.dead and dist <= ViewZoom.hunt_range() * _world.weather.here("sight"):
		dir = _heading(to_player)
	if dir != Vector2.ZERO:
		var from := global_position
		_move(dir * speed * delta)
		_gnawed = NOTHING
		if _detour_time <= 0.0 and global_position.distance_to(from) < speed * dir.length() * delta * 0.3:
			_gnawed = _world.siege.ahead(self, to_player)
	elif not is_attacking():
		_gnawed = NOTHING   # it lost sight of you
	if not player.dead and dist <= CONTACT_RANGE and _hit_cd <= 0.0:
		_hit_cd = HIT_COOLDOWN
		_face(to_player)
		_bites = false
		_start_attack()
	elif _gnawed != NOTHING and _hit_cd <= 0.0 and not is_attacking():
		_hit_cd = HIT_COOLDOWN
		_face(_world.cell_to_world(_gnawed) - global_position)
		_bites = true
		_start_attack()
	var waiting := not _landed
	var hits := _attack_lands(delta, dist, CONTACT_RANGE)
	if _bites and is_attacking() and waiting and _landed:
		_world.siege.bite(_gnawed, int(Balance.num("siege", "elite_bite")) if elite else 1)
	elif hits and not _bites and not player.dead:
		touched_player.emit(damage, global_position)
	_face(dir)
	_pose(delta, dir != Vector2.ZERO)
	_check_stuck(delta, dir != Vector2.ZERO)


## Which way to hop: straight at the player.
func _heading(to_player: Vector2) -> Vector2:
	var dist := to_player.length()
	return to_player / dist if dist > CONTACT_RANGE * 0.6 else Vector2.ZERO


## Moves one axis at a time (so it slides along walls). Walls count as "stuck",
## campfire safe zones just stop the slime at the edge.
func _move(step: Vector2) -> void:
	for axis in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		if axis == Vector2.ZERO:
			continue
		var target: Vector2 = _world.bodies.carry(global_position, axis, null, level)
		if not _world.bodies.creature_can_go(self, target):
			_wall_hit = true
		elif not _world.in_safe_zone(target):
			step_to(target)


func _check_stuck(delta: float, wanted_to_move: bool) -> void:
	_check_timer += delta
	if _check_timer < STUCK_CHECK_SECONDS:
		return
	_check_timer = 0.0
	var moved := global_position.distance_to(_last_pos)
	_last_pos = global_position
	if _gnawed != NOTHING:
		_stuck = 0
	elif _wall_hit and wanted_to_move and moved < STUCK_MOVE_MIN:
		_stuck += 1
		if _stuck >= STUCK_LIMIT:
			despawn()
			return
		_detour_dir = Vector2.from_angle(randf() * TAU)  # wander off in a random direction
		_detour_time = STUCK_DETOUR_SECONDS
	else:
		_stuck = 0
	_wall_hit = false


func _die() -> void:
	died.emit()
	_collapse()


## Fades out and disappears (used at dawn and when the slime is hopelessly stuck).
func despawn() -> void:
	if _dying:
		return
	_dying = true
	_fade(1.0)


func _fade(seconds: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, seconds)
	tw.tween_callback(queue_free)
