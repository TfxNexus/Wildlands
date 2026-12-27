class_name EnemySpawner
extends Node
## Spawns slimes just off-screen while `active` (night), keeps the list, resolves player attacks.

signal enemy_touched_player(amount: float, from: Vector2)
signal enemy_slain(elite: bool, at: Vector2)

const SPAWN_MIN_DIST := 140.0   # px from the player (the screen is 480 wide)
const SPAWN_MAX_DIST := 190.0
const SPAWN_TRIES := 12
const FAR_DISTANCE := 360.0     # slimes this far from the player are removed
const ATTACK_REACH := 12.0      # px in front of the player
const ATTACK_RADIUS := 14.0

## Turn on at night, off at dawn.
var active := false
## Slimes live in the dark at any hour.
var underground := false

var _world
var _enemies: Array[Enemy] = []
var _timer := 0.0


func setup(world) -> void:
	_world = world


func _process(delta: float) -> void:
	_prune()
	if not (active or underground) or _world.player.dead:
		return
	_timer += delta
	var level: int = _world.difficulty_level()
	if _timer >= Difficulty.spawn_seconds(level):
		_timer = 0.0
		if _enemies.size() < Difficulty.max_slimes(level):
			_try_spawn()
	for e in _enemies:
		if e.global_position.distance_to(_world.player.global_position) > FAR_DISTANCE:
			e.despawn()


func count() -> int:
	_prune()
	return _enemies.size()


func enemies() -> Array[Enemy]:
	_prune()
	return _enemies


func _prune() -> void:
	var alive: Array[Enemy] = []
	for e in _enemies:
		if is_instance_valid(e):
			alive.append(e)
	_enemies = alive


## Tries a few random spots in a ring around the player. Needs open ground outside any safe zone.
func _try_spawn() -> void:
	var origin: Vector2 = _world.player.global_position
	for i in SPAWN_TRIES:
		var pos := origin + Vector2.from_angle(randf() * TAU) * randf_range(SPAWN_MIN_DIST, SPAWN_MAX_DIST)
		var cell: Vector2i = _world.world_to_cell(pos)
		if _world.lights.torch_lit(pos):
			continue  # slimes don't appear in torchlight
		var spits := randf() < Balance.num("spitter", "share")
		if spawn_at(cell, Creature.roll_elite(_world.difficulty_level()), spits) != null:
			return


## Spawns a slime on a cell if it is open ground, outdoors and not in a safe zone. Returns it, or null.
func spawn_at(cell: Vector2i, elite: bool = false, spits: bool = false) -> Enemy:
	var pos: Vector2 = _world.ground.map_to_local(cell)
	if not _world.can_spawn_at(cell):
		return null
	return _add(pos, elite, spits)


## Puts a saved slime back exactly where it was.
func restore(pos: Vector2, hp: int, elite: bool = false, spits: bool = false) -> void:
	var e := _add(pos, elite, spits)
	e.max_hp = e.hp
	e.hp = clampi(hp, 1, e.hp)


func _add(pos: Vector2, elite: bool, spits: bool = false) -> Enemy:
	var e: Enemy = Spitter.new() if spits else Enemy.new()
	e.setup(_world)
	e.position = pos
	var level: int = _world.difficulty_level()
	e.hp = Difficulty.slime_hp(level)
	e.damage = Enemy.DAMAGE * Difficulty.damage_scale(level)
	if elite:
		e.make_elite()
	_world.add_child(e)
	e.touched_player.connect(func(amount: float, from: Vector2) -> void: enemy_touched_player.emit(amount, from))
	e.died.connect(func() -> void: enemy_slain.emit(e.elite, e.position))
	_enemies.append(e)
	return e


## Everything fades away (called at dawn).
func despawn_all() -> void:
	for e in enemies():
		e.despawn()


## Hits every slime in front of `origin`. Returns how many were hit.
func attack(origin: Vector2, facing: Vector2i, damage: int) -> int:
	return Creature.hit_all(enemies(), origin, origin + Vector2(facing) * ATTACK_REACH, ATTACK_RADIUS, damage)
