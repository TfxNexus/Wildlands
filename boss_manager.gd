class_name BossManager
extends Node
## Summons bosses with their lure item, one at a time, and hands out the reward. The lure
## is only used up when the boss dies, so running away, dying or quitting costs nothing.

const PATH := "res://data/bosses.json"
const LEASH := 420.0   # px: run this far and the boss gives up

var boss: Boss

var _world: Node2D
var _defs := {}  # id -> entry of bosses.json


func _init(world: Node2D) -> void:
	_world = world
	for entry: Dictionary in ItemDefs.load_json(PATH):
		_defs[entry["id"]] = entry


func ids() -> Array:
	return _defs.keys()


func display_name(id: String) -> String:
	return String(_defs.get(id, {}).get("name", id.capitalize()))


func alive() -> bool:
	return is_instance_valid(boss) and not boss.is_queued_for_deletion()


## What a swing or an arrow can hit.
func targets() -> Array:
	return boss.targets() if alive() else []


## One that lives in the sea comes only there, to someone in a boat.
func is_of_sea(id: String) -> bool:
	return _defs.get(id, {}).has("sea")


## Is this the deep sea, with room around for the kraken?
func at_sea() -> bool:
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	return _world.map != null and _world.player.boating and not GameState.diving and _world.level == 0 and _world.seabed.is_sea(here) \
		and BuildTools.filled(Rect2i(-1, -1, 3, 3)).all(func(step: Vector2i) -> bool: return Kraken.is_deep(_world, here + step * 5))


## Calls a boss near the player. Returns true if it came.
func summon(id: String) -> bool:
	if not _defs.has(id) or _world.is_over():
		return false
	if alive():
		_world.hud.toast("One boss at a time")
		return false
	if is_of_sea(id):
		if not at_sea():
			_world.hud.toast("It lives in the deep. Call it from a boat, far out on the sea", 3.0)
			return false
		_spawn(id, _world.player.position)
		return true
	if _world.player.boating or _world.level > 0 or _world.survival.near_fire() or _world.survival.is_indoors():
		_world.hud.toast("Summon it out in the open, away from fires", 2.0)
		return false
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	for reach in range(4, 9):
		for x in range(-reach, reach + 1):
			for y: int in [-reach, reach]:
				var cell := here + Vector2i(x, y)
				if _world.can_spawn_at(cell):
					_spawn(id, _world.cell_to_world(cell))
					return true
	_world.hud.toast("No room for it here")
	return false


func _spawn(id: String, pos: Vector2) -> void:
	boss = Kraken.new() if is_of_sea(id) else Boss.new()
	boss.setup(_world, _defs[id])
	boss.damage *= Difficulty.damage_scale(_world.difficulty_level())
	boss.position = pos
	boss.level = _world.level
	boss.touched_player.connect(_world._on_boss_touched)
	boss.half_health.connect(_call_minions.bind(boss))
	boss.died.connect(_on_died.bind(boss))
	_world.add_child(boss)
	_world.hud.toast("%s appears!" % display_name(id), 2.5)


func _call_minions(who: Boss) -> void:
	var left := int(who.def.get("minions", 0))
	var here: Vector2i = _world.cell_of(who)
	for x in range(-2, 3):
		for y in range(-2, 3):
			if left > 0 and Vector2i(x, y) != Vector2i.ZERO and _world.spawner.spawn_at(here + Vector2i(x, y)) != null:
				left -= 1


func _on_died(who: Boss) -> void:
	boss = null
	var id: String = who.def["id"]
	_world.inventory.remove(String(who.def["lure"]), 1)
	GameState.count("bosses")
	_world._gathering.give(DropTables.roll(id), who.position)
	_world.hud.toast("%s is defeated!" % display_name(id), 3.0)
	_world.audio.play("craft")


## Sends the boss away without a reward.
func dismiss() -> void:
	if alive():
		boss.leave()
	boss = null


func _process(_delta: float) -> void:
	if alive() and boss is Kraken and (boss as Kraken).gone:
		_world.hud.toast("The %s lets you go" % display_name(boss.def["id"]).to_lower(), 2.5)
		dismiss()
	if alive() and boss.position.distance_to(_world.player.position) > LEASH:
		_world.hud.toast("%s lost interest" % display_name(boss.def["id"]), 2.0)
		dismiss()
	if not alive() and _world.raids.is_on():
		_world.hud.set_boss("Raiders: %d left" % _world.raids.left(), float(_world.raids.left()) / GameState.raid["size"])
		return
	_world.hud.set_boss(display_name(boss.def["id"]) if alive() else "",
		float(boss.hp) / boss.max_hp if alive() else 0.0)
