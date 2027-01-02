class_name EnemySpawner
extends Node
## Spawns slimes just outside the view while `active` (night), keeps the list, resolves player attacks.

signal enemy_touched_player(amount: float, from: Vector2)
signal enemy_slain(elite: bool, at: Vector2, loot: String)

const SPAWN_TRIES := 12
const ATTACK_REACH := 12.0      # px in front of the player
const ATTACK_RADIUS := 14.0

## Turn on at night, off at dawn.
var active := false
var enabled := true  # creative mode can stop new ones from coming
## Slimes live in the dark at any hour.
var underground := false

var _world
var _enemies: Array[Enemy] = []
var _timer := 0.0


func setup(world) -> void:
	_world = world


func _process(delta: float) -> void:
	_prune()
	if not enabled or _world.level == Levels.DUNGEONS or not (active or underground) or _world.player.dead:
		return
	if _world.seasons.is_feast_of("summer") and _world.level == 0:
		return   # Midsummer: a quiet night
	_timer += delta * (2.0 if _world.seasons.is_feast_of("winter") else 1.0) * (_world.events.value("slimes", "rush") if _world.level == 0 else 1.0)
	var level: int = _world.difficulty_level()
	if _timer >= Difficulty.spawn_seconds(level):
		_timer = 0.0
		if _enemies.size() < _most(level):
			_try_spawn()
	for e in _enemies:
		if not e is Raider and e.global_position.distance_to(_world.player.global_position) > ViewZoom.far_distance():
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
		if is_instance_valid(e) and not e.is_dying():
			alive.append(e)
	_enemies = alive


## Tries a few random spots in a ring around the view. Needs open ground outside any safe zone.
func _try_spawn() -> void:
	var centre := ViewZoom.centre_of(_world)
	for i in SPAWN_TRIES:
		var pos := ViewZoom.outside(centre)
		var cell: Vector2i = _world.open_air(pos)
		if _world.lights.torch_lit(pos):
			continue  # slimes don't appear in torchlight
		if _world.settlement.owns(cell):
			continue  # nor on your own land
		var level: int = _world.difficulty_level()
		var size := mini(Families.pack_size(level), maxi(1, _most(level) - _enemies.size()))
		if not spawn_pack(cell, Families.of_biome("grassland") if _world.level == 0 and _world.events.is_on("slimes") else Families.pick(_world.biome_at(cell)), Families.pack(size, level)).is_empty():
			return


## How many there can be: more on a night of slimes.
func _most(level: int) -> int:
	return ceili(Difficulty.max_slimes(level) * (_world.events.value("slimes", "crowd") if _world.level == 0 else 1.0))


## Some of one family that come together and help each other. Returns those that found room.
func spawn_pack(cell: Vector2i, family: Dictionary, roles: Array) -> Array[Enemy]:
	var out: Array[Enemy] = []
	var unseen := not _in_view(cell)
	for role: String in roles:
		for attempt in 6:
			var at := cell if out.is_empty() and attempt == 0 else cell + Vector2i(randi_range(-2, 2), randi_range(-2, 2))
			if out.any(func(one: Enemy) -> bool: return _world.cell_of(one) == at) or not _world.settlement.owns(cell) and _world.settlement.owns(at):
				continue
			if unseen and _in_view(at):
				continue   # nobody pops up before your eyes
			var one := spawn_kind(at, Families.id_of(family, role), Creature.roll_elite(_world.difficulty_level()))
			if one != null:
				out.append(one)
				break
	for one in out:
		one.pack = out
	return out


func _in_view(cell: Vector2i) -> bool:
	var away: Vector2 = (_world.cell_to_world(cell) - ViewZoom.centre_of(_world)).abs()
	var half := ViewZoom.half_view()
	return away.x <= half.x and away.y <= half.y


## One of a kind from families.gd, where spawn_at() would put a slime.
func spawn_kind(cell: Vector2i, id: String, elite: bool = false) -> Enemy:
	if not _world.can_spawn_at(cell):
		return null
	return _add(_world.cell_to_world(cell), elite, false, Levels.of(_world.heights.real(cell)), make(id))


static func make(id: String) -> Enemy:
	if id == "slime" or not Families.has(id):
		return Enemy.new()
	if id == "spitter":
		return Spitter.new()
	var one := Foe.new()
	one.id = id
	return one


## Spawns a slime on a cell if it is open ground, outdoors and not in a safe zone. Returns it, or null.
func spawn_at(cell: Vector2i, elite: bool = false, spits: bool = false, id: String = "") -> Enemy:
	var pos: Vector2 = _world.cell_to_world(cell)
	if not _world.can_spawn_at(cell):
		return null
	return _add(pos, elite, spits, Levels.of(_world.heights.real(cell)), make(id) if id != "" else null)


## Puts a saved slime back exactly where it was.
func restore(pos: Vector2, hp: int, elite: bool = false, spits: bool = false, level: int = _world.level, id: String = "") -> Enemy:
	var e := _add(pos, elite, spits, level, make(id) if id != "" else null)
	e.max_hp = e.hp
	e.hp = clampi(hp, 1, e.hp)
	return e


## Someone who comes to rob a settlement (raids.gd), or just you.
func add_raider(cell: Vector2i, chief: bool = false) -> Raider:
	var one := Raider.new()
	one.chief = chief
	_add(_world.cell_to_world(cell), chief, false, Levels.of(_world.heights.real(cell)), one)
	return one


func _add(pos: Vector2, elite: bool, spits: bool = false, on_level: int = 0, made: Enemy = null) -> Enemy:
	var e: Enemy = made if made != null else Spitter.new() if spits else Enemy.new()
	e.setup(_world)
	e.position = pos
	e.level = on_level
	var level: int = _world.difficulty_level()
	e.hp = Difficulty.slime_hp(level)
	e.damage = Enemy.DAMAGE * Difficulty.damage_scale(level)
	if e is Foe:
		e.suit_role()
	if elite:
		e.make_elite()
	_world.add_child(e)
	e.touched_player.connect(func(amount: float, from: Vector2) -> void: enemy_touched_player.emit(amount, from))
	if e is Raider:
		e.died.connect(func() -> void: _world.raids.on_slain(e))
	else:
		e.died.connect(func() -> void: enemy_slain.emit(e.elite, e.position, Families.family(e.look())["loot"]))
	_enemies.append(e)
	return e


## Everything fades away (called at dawn).
func despawn_all() -> void:
	for e in enemies():
		e.despawn()


## Hits every slime in front of `origin`. Returns how many were hit.
func attack(origin: Vector2, facing: Vector2i, damage: int) -> int:
	return Creature.hit_all(enemies(), origin, origin + Vector2(facing).normalized() * ATTACK_REACH, ATTACK_RADIUS, damage)
