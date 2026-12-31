class_name Raider
extends Enemy
## Someone who robs your settlement (3.0, D-142). Walks to a chest, hacks through a wooden door
## that is in the way, grabs a handful and runs. Fights you if you come near. Fire doesn't scare
## them. What they do as a group is in raids.gd. (It must not name Settlement or GameState: the tests
## load enemy_spawner.gd before those are there.)

const RUN := 44.0             # px a second
const LOADED := 36.0          # with something of yours in the sack
const SEES := 88.0            # px: then you matter more than the chest
const BOLD := 220.0           # when there is nothing to take
const RUMMAGE := 2.0          # seconds at a chest
const HACK := 0.9             # seconds between two blows at a door
const NEXT_TO := 3.0          # px: there
const REST := 1.5             # seconds before they try something else
const TOUGH := 1.4            # times as much health as a slime

var chief := false
var town := NOTHING           # the settlement they came for, or NOTHING
var sack := []                # [item, how many, how good]

var _path: Array[Vector2i] = []
var _goal := NOTHING
var _rummage := 0.0
var _rest := 0.0
var _aside := Vector2.ZERO     # so that a group doesn't walk in one spot
var _loot := Sprite2D.new()
var _bitten := NOTHING
var _held_up := 0.0           # seconds


func look() -> String:
	return "raid_chief" if chief else "raider"


func _ready() -> void:
	hp = roundi(hp * TOUGH)
	max_hp = hp
	if chief:
		_tint = Color.WHITE   # has a look of their own
	_aside = Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))
	super()
	_loot.position = Vector2(0, bar_y - 6.0)
	_loot.scale = Vector2(0.75, 0.75)
	_loot.z_index = 5
	add_child(_loot)


func _physics_process(delta: float) -> void:
	if _dying:
		return
	_hit_cd = maxf(0.0, _hit_cd - delta)
	_rest = maxf(0.0, _rest - delta)
	var player: Node2D = _world.player
	var to_player: Vector2 = player.global_position - global_position
	var dist := to_player.length()
	var angry: bool = not player.dead and sack.is_empty() and not _world.apart(level, global_position) \
		and dist <= (SEES if _goal != NOTHING else BOLD if town != NOTHING else ViewZoom.hunt_range())
	var dir := Vector2.ZERO
	_gnawed = NOTHING
	if is_attacking():
		pass
	elif angry and dist <= CONTACT_RANGE * 0.8:
		pass
	elif angry and (town == NOTHING or _is_clear(to_player)):
		dir = to_player / dist
		_path.clear()
	else:
		dir = _errand(delta, _world.world_to_cell(player.position) if angry else NOTHING)
	var from := global_position
	if dir != Vector2.ZERO:
		_move(dir * (LOADED if not sack.is_empty() else RUN) * delta)
	if angry and dist <= CONTACT_RANGE and _hit_cd <= 0.0:
		_hit_cd = HIT_COOLDOWN
		_face(to_player)
		_bites = false
		_start_attack()
	elif _gnawed != NOTHING and _hit_cd <= 0.0 and not is_attacking():
		_hit_cd = HACK
		_face(_world.cell_to_world(_gnawed) - global_position)
		_bites = true
		_start_attack()
		_bitten = _gnawed
	var waiting := not _landed
	var hits := _attack_lands(delta, dist, CONTACT_RANGE)
	if _bites and is_attacking() and waiting and _landed:
		_world.siege.bite(_bitten, 3 if chief else 2)
	elif hits and not _bites and not player.dead:
		touched_player.emit(damage, global_position)
	_face(dir)
	_pose(delta, dir != Vector2.ZERO)
	if _rummage > 0.0:
		_show("windup", fmod(_rummage * 2.0, 1.0))
	_watch(delta, dir != Vector2.ZERO and global_position.distance_to(from) < RUN * delta * 0.3)


## Held up by something small for a while: look for another way.
func _watch(delta: float, stands: bool) -> void:
	_held_up = _held_up + delta if stands else 0.0
	if _held_up > 0.6:
		_held_up = 0.0
		_path.clear()
		_aside = Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))
		_rest = randf_range(0.1, 0.4)


## Nothing solid between them and you.
func _is_clear(to_player: Vector2) -> bool:
	var steps := ceili(to_player.length() / 6.0)
	for i in range(1, steps):
		if not _world.raids.is_free(_world.cell_on(global_position + to_player * i / steps, 0)):
			return false
	return true


## The next step to the chest, to you or away. ZERO: they stand.
func _errand(delta: float, prey: Vector2i) -> Vector2:
	if _rummage > 0.0:
		_rummage -= delta
		if _rummage <= 0.0:
			_fill_sack()
		return Vector2.ZERO
	if town == NOTHING or _rest > 0.0:
		return Vector2.ZERO
	var here: Vector2i = _world.cell_on(global_position, 0)
	if _path.is_empty():
		_rest = REST
		_choose(here, prey)
		if _path.is_empty():
			return Vector2.ZERO
	var next := _path[0]
	var to: Vector2 = _world.cell_to_world(next) + _aside - global_position
	if next != here and not _world.raids.is_free(next):
		if _world.raids.is_breakable(next):
			if to.length() < 20.0:
				_gnawed = next
				return Vector2.ZERO
		else:
			_path.clear()   # a new wall
			return Vector2.ZERO
	if to.length() <= NEXT_TO:
		_path.pop_front()
		if _path.is_empty():
			_arrive(here)
		return Vector2.ZERO if _path.is_empty() else (_world.cell_to_world(_path[0]) + _aside - global_position).normalized()
	return to.normalized()


func _choose(here: Vector2i, prey: Vector2i) -> void:
	_goal = NOTHING
	if not sack.is_empty():
		_path = _world.raids.way(here, _world.raids.way_out())
		return
	if prey != NOTHING:
		_path = _world.raids.way(here, prey)
		return
	var chests: Array = _world.raids.chests(town)
	chests.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (Levels.flat(a) - here).length_squared() < (Levels.flat(b) - here).length_squared())
	for chest: Vector2i in chests.slice(0, 3):
		if Levels.of(chest) != 0:
			continue
		var path: Array[Vector2i] = _world.raids.way(here, chest)
		var end: Vector2i = path[-1] if not path.is_empty() else here
		if (end - chest).length() < 1.6:
			_goal = chest
			_path = path
			if path.size() <= 1:
				_path.clear()
				_arrive(here)
			return
	# nothing to take, or no way to it: about the banner, or in front of the wall
	_path = _world.raids.way(here, Levels.flat(town) + Vector2i(randi_range(-5, 5), randi_range(-5, 5)))


func _arrive(here: Vector2i) -> void:
	if not sack.is_empty():
		if _world.raids.is_outside(town, here) or here == _world.raids.way_out():
			_world.raids.on_gone(self)
			despawn()
	elif _goal != NOTHING:
		_rummage = RUMMAGE
		_face(_world.cell_to_world(_goal) - global_position)
		_world.audio.play("chop", 0.8)


func _fill_sack() -> void:
	sack = _world.raids.steal(_goal)
	_goal = NOTHING
	_rest = 0.0
	if not sack.is_empty():
		_loot.texture = Icons.texture(sack[0])
		_world.audio.play("craft", 0.8)


## Fire doesn't stop them.
func _move(step: Vector2) -> void:
	for axis in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		if axis == Vector2.ZERO:
			continue
		var target: Vector2 = _world.bodies.carry(global_position, axis, null, level)
		if _world.bodies.creature_can_go(self, target):
			step_to(target)


func _die() -> void:
	_loot.hide()
	super()
