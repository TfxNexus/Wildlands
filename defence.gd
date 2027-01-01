class_name Defence
extends Node2D
## What defends your land by itself (3.0, D-142): guard towers that shoot at enemies, spike traps
## that hurt them, sticky traps that hold them up, and shock traps that run on power (D-154). You, your people and your animals walk over
## traps unharmed. Numbers: "defence" in data/balance.json; reach and room for arrows of a tower
## are in data/tiles.json. Raids are in raids.gd.
##
## GameState.towers: cell -> arrows left. A tower on your land fetches more from your chests.

const TICK := 1.0             # seconds between two looks for arrows
const TOP := 46.0             # px over the ground where its arrows start
const EMPTY := 1              # column of guard_tower.png
const SPIKES_OUT := 0.6       # seconds
const SHOCK_REACH := 24.0     # px: it jumps to others this near

var _world: Node2D
var _wait := 0.0
var _reload := {}             # tower -> seconds until it can shoot again
var _hurt := {}               # id of a creature -> seconds until spikes hurt it again
var _was := {}                # id of a creature -> where it stood a moment ago
var _out := {}                # spike trap -> seconds its spikes stay out. Or a shock trap its flash
var _charge := {}             # shock trap -> seconds at full power until it is ready again
var _stunned := {}            # id of a creature -> seconds it can't move


func _init(world: Node2D) -> void:
	_world = world
	_world.tile_changed.connect(_on_tile_changed)


static func room(tile: int) -> int:
	return int(TileDefs.get_def(tile).get("tower", 0))


static func trap(tile: int) -> String:
	return TileDefs.get_def(tile).get("trap", "")


## For chunk_renderer.gd: a tower without arrows, spikes that are out.
func column(cell: Vector2i) -> int:
	if room(_world.get_tile(cell)) > 0:
		return 0 if int(GameState.towers.get(cell, 0)) > 0 else EMPTY
	var left := float(_out.get(cell, 0.0))
	if trap(_world.get_tile(cell)) == "shock":
		return 2 if left > 0.0 else int(_world.power != null and not is_charging(cell) and _world.power.runs(cell))
	return 0 if left <= 0.0 else 2 if left > SPIKES_OUT * 0.3 else 1


func _on_tile_changed(cell: Vector2i, _old: int, new: int) -> void:
	if room(new) > 0:
		if not GameState.towers.has(cell):
			GameState.towers[cell] = 0
	elif GameState.towers.has(cell):
		var left := int(GameState.towers[cell])
		GameState.towers.erase(cell)
		if left > 0:
			_world.drops.spawn("arrow", left, 0, _world.cell_to_world(cell))


func is_charging(cell: Vector2i) -> bool:
	return _charge.has(cell)


# --- Your hands -------------------------------------------------------------------------------

## Right click or the use key: your arrows go into the tower. False if there is none here.
func use(cell: Vector2i) -> bool:
	var most := room(_world.get_tile(cell))
	if _world.player.boating or most == 0:
		return false
	var there := int(GameState.towers.get(cell, 0))
	var gives := most - there if Crafting.costless else mini(most - there, _world.inventory.count("arrow"))
	if gives > 0:
		if not Crafting.costless:
			_world.inventory.remove("arrow", gives)
		load_up(cell, gives)
		_world.audio.play("craft")
	_world.hud.toast(status(cell), 3.0)
	return true


func load_up(cell: Vector2i, arrows: int) -> void:
	var before := int(GameState.towers.get(cell, 0))
	GameState.towers[cell] = clampi(before + arrows, 0, room(_world.get_tile(cell)))
	if (before == 0) != (GameState.towers[cell] == 0):
		_world.redraw(cell)


func status(cell: Vector2i) -> String:
	var there := int(GameState.towers.get(cell, 0))
	var fetches := " It takes more from your chests" if Settlement.owns(cell) else ""
	if there == 0:
		return "No arrows in the tower. Bring some and right click it"
	return "%d of %d arrows.%s" % [there, room(_world.get_tile(cell)), fetches]


# --- What it does -------------------------------------------------------------------------------

## Everything that is after you or your things.
func foes() -> Array:
	return _world.spawner.enemies().filter(func(one: Enemy) -> bool: return not one.below) + _world.animals.animals().filter(func(one: Animal) -> bool: return one.hunts() and not one.is_dying())


func _physics_process(delta: float) -> void:
	if not _world.is_over():
		advance(delta)


func advance(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = TICK
		_fetch_arrows()
	for cell: Vector2i in _out.keys():
		_out[cell] -= delta
		if not _show(cell) or _out[cell] <= 0.0:
			_out.erase(cell)
	for cell: Vector2i in _charge.keys():
		_charge[cell] -= delta * _world.power.share(cell)
		if _charge[cell] <= 0.0:
			_charge.erase(cell)
			_show(cell)
	var all := foes()
	if all.is_empty():
		_was.clear()
		_stunned.clear()
		_hurt.clear()
		return
	_trap(all, delta)
	for cell: Vector2i in GameState.towers:
		_reload[cell] = float(_reload.get(cell, 0.0)) - delta
		if _reload[cell] <= 0.0 and int(GameState.towers[cell]) > 0:
			var one := target(cell, all)
			if one != null:
				_reload[cell] = Balance.num("defence", "every")
				_shoot(cell, one)


## The nearest one in reach of a tower, or null.
func target(cell: Vector2i, all: Array) -> Creature:
	var at: Vector2 = _world.cell_to_world(cell)
	var reach := FieldThings.reach_on(_world.get_tile(cell)) * 16.0 + 8.0
	var best: Creature = null
	var least := INF
	for one: Creature in all:
		var way: Vector2 = (one.position - at).abs()
		if not is_instance_valid(one) or one.is_dying() or one.hp <= 0 or maxf(way.x, way.y) > reach or mini(one.level, 0) != Levels.layer(cell):
			continue
		if way.length() < least:
			least = way.length()
			best = one
	return best


func _shoot(cell: Vector2i, one: Creature) -> void:
	load_up(cell, -1)
	var arrow := Projectile.new(_world)
	arrow.position = _world.cell_to_world(cell)
	arrow.only = one
	arrow.homing = true
	arrow.rise = TOP
	arrow.damage = int(Balance.num("defence", "damage"))
	arrow.velocity = (one.position - arrow.position).normalized() * Balance.num("defence", "speed")
	arrow.lifetime = 1.5
	_world.add_child(arrow)
	_world.audio.play("chop", 1.5)


func _trap(all: Array, delta: float) -> void:
	for id: int in _hurt.keys():
		_hurt[id] -= delta
		if _hurt[id] <= 0.0:
			_hurt.erase(id)
	for id: int in _stunned.keys():
		_stunned[id] -= delta
		if _stunned[id] <= 0.0:
			_stunned.erase(id)
	var now := {}
	for one: Creature in all:
		if one.is_dying():
			continue
		var id := one.get_instance_id()
		var cell: Vector2i = _world.cell_of(one)
		var kind := trap(_world.get_tile(cell))
		if kind == "shock" and not _charge.has(cell) and _world.power.runs(cell):
			_shock(cell, one, all)
		if _stunned.has(id) and _was.has(id):
			one.position = _was[id]
		elif kind == "sticky" and _was.has(id):
			one.position = (_was[id] as Vector2).lerp(one.position, Balance.num("defence", "sticky"))
		elif kind == "spikes" and not _hurt.has(id):
			_hurt[id] = Balance.num("defence", "spikes_every")
			_out[cell] = SPIKES_OUT
			_show(cell)
			_world.audio.play("mine", 1.4)
			one.hurt(int(Balance.num("defence", "spikes")))
		now[id] = one.position
	_was = now


## Everyone near the one who stepped on it gets the shock too, and stands still for a moment.
func _shock(cell: Vector2i, first: Creature, all: Array) -> void:
	_charge[cell] = Balance.num("defence", "shock_charge")
	_out[cell] = SPIKES_OUT
	_show(cell)
	_world.audio.play("mine", 1.8)
	for one: Creature in all:
		if not one.is_dying() and one.level == first.level and one.position.distance_to(first.position) <= SHOCK_REACH:
			_stunned[one.get_instance_id()] = Balance.num("defence", "stun")
			one.hurt(int(Balance.num("defence", "shock")))


## The picture of a spike or shock trap. False if it is gone.
func _show(cell: Vector2i) -> bool:
	var sprite: Sprite2D = _world._chunks.objects.get(cell)
	if sprite == null or not trap(_world.get_tile(cell)) in ["spikes", "shock"]:
		return false
	sprite.region_rect.position.x = column(cell) * sprite.region_rect.size.x
	return true


## Towers that run low take arrows out of the chests of their settlement.
func _fetch_arrows() -> void:
	for cell: Vector2i in GameState.towers:
		if int(GameState.towers[cell]) >= Balance.num("defence", "low"):
			continue
		var town := Settlement.at(cell)
		if town == Settlement.NONE:
			continue
		var takes := mini(int(_world.settlers.stock(town).get("arrow", 0)), int(Balance.num("defence", "refill")))
		if takes > 0 and _world.settlers.fetch(town, "arrow", takes):
			load_up(cell, takes)


# --- Creative mode ------------------------------------------------------------------------------

## Two loaded towers with traps in front of them. Returns how many pieces found room.
func make(around: Vector2i) -> int:
	var things := {Vector2i(-4, 3): "guard_tower", Vector2i(4, 3): "guard_tower"}
	for x in [-6, -5, -3, -2, 2, 3, 5, 6]:
		things[Vector2i(x, 5)] = "spike_trap"
		things[Vector2i(x, 6)] = "sticky_trap"
	var made := 0
	for step: Vector2i in things:
		var cell := around + step
		if _world.building.can_place(things[step], cell):
			_world.building.put(things[step], cell)
			made += 1
			if things[step] == "guard_tower":
				load_up(cell, 1000)
	return made


# --- Saving -------------------------------------------------------------------------------------

## `places` are the changed tiles of the same save: every tower in them gets an entry.
static func from_rows(rows: Array, places: Dictionary) -> Dictionary:
	var out := {}
	for cell: Vector2i in places:
		if room(int(places[cell][WorldData.OBJECT])) > 0:
			out[cell] = 0
	for row: Array in rows:
		var cell := Levels.from_row(row)
		if out.has(cell):
			out[cell] = clampi(int(row[3]), 0, room(int(places[cell][WorldData.OBJECT])))
	return out
