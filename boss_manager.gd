class_name BossManager
extends Node
## Summons bosses, one at a time, and hands out the reward. Some come to a lure item that you make.
## Every boss of the land has a home (surface_places.json, "boss"; the spider queen's is the giant
## nest in the caves), and a calling stone that you build calls the boss of the land it stands in
## (3.3, D-160). There you lay down an offering. Lure and offering are only used up when the boss
## dies, so running away, dying or quitting costs nothing.

signal beaten(id: String)

const PATH := "res://data/bosses.json"
const LEASH := 420.0   # px: run this far and the boss gives up
const SURE := 6.0      # seconds to use the place again, which calls it

var boss: Boss

var _world: Node2D
var _defs := {}  # id -> entry of bosses.json
var _asked := ""      # the boss you were asked about last
var _asked_at := -1000.0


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


# --- Its home, or a calling stone ----------------------------------------------------------------

func def_of(id: String) -> Dictionary:
	return _defs.get(id, {})


## The boss of a kind of land, or "".
func of_land(biome: String) -> String:
	for id: String in _defs:
		if biome != "" and _defs[id].get("biome", "") == biome:
			return id
	return ""


## What it wants to come: {item: how many}.
func offering(id: String) -> Dictionary:
	var def := def_of(id)
	return def["offering"] if def.has("offering") else {def["lure"]: 1} if def.has("lure") else {}   # one of a dungeon wants nothing


func _words(things: Dictionary) -> String:
	var out := PackedStringArray()
	for item: String in things:
		out.append(("%d %s" % [things[item], ItemDefs.display_name(item).to_lower()]) if things[item] > 1 else ItemDefs.display_name(item).to_lower())
	return " and ".join(out)


## Use on a calling stone or the giant nest. Returns true if this was one.
func use(cell: Vector2i) -> bool:
	var calls: String = TileDefs.get_def(_world.get_tile(cell)).get("calls", "")
	if calls == "":
		return false
	if calls == "land":
		calls = of_land(_world.biome_at(cell))
	if calls == "":
		_world.hud.toast("Nothing answers here. Stand the stone on the bare ground of a land", 3.0)
	else:
		offer(calls)
	return true


## First it says what the boss wants; used again with all of it in your bag, the boss comes.
func offer(id: String) -> void:
	if alive():
		_world.hud.toast("One boss at a time")
		return
	var wants := offering(id)
	var has_all: bool = Crafting.costless or wants.keys().all(func(item: String) -> bool: return _world.inventory.count(item) >= int(wants[item]))
	if not has_all:
		_asked = ""
		_world.hud.toast("The %s comes for %s" % [display_name(id), _words(wants)], 4.0)
		return
	var now := Time.get_ticks_msec() / 1000.0
	if _asked != id or now - _asked_at > SURE:
		_asked = id
		_asked_at = now
		_world.hud.toast("You have %s. Use it again to call the %s" % [_words(wants), display_name(id)], SURE)
		return
	_asked = ""
	summon(id)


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


## One that waits in its hall (dungeons.gd).
func wake(id: String, cell: Vector2i) -> void:
	if not alive():
		_spawn(id, _world.cell_to_world(cell))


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
			if left > 0 and Vector2i(x, y) != Vector2i.ZERO and _add_minion(String(who.def.get("minion", "slime")), here + Vector2i(x, y)):
				left -= 1


## One of an enemy family, or an animal.
func _add_minion(kind: String, cell: Vector2i) -> bool:
	if Families.has(kind):
		return _world.spawner.spawn_at(cell, false, false, kind) != null
	return _world.animals.spawn_at(cell, kind) != null


func _on_died(who: Boss) -> void:
	boss = null
	var id: String = who.def["id"]
	var given := offering(id)
	for item: String in given:
		_world.inventory.remove(item, mini(int(given[item]), _world.inventory.count(item)))
	GameState.count("bosses")
	_world._gathering.give(DropTables.roll(id), who.position)
	_world.hud.toast("%s is defeated!" % display_name(id), 3.0)
	_world.audio.play("craft")
	beaten.emit(id)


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
