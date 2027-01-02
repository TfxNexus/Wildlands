class_name Dungeons
extends Node2D
## Playing a dungeon (3.5, D-167). Where they are and what they are made of: dungeon_generator.gd
## and dungeon_plan.gd. Here: the way in and out, keys and locks, the guards of each room, spikes,
## statues that shoot, and the boss. You can walk back to the stairs at any time, and once the boss
## is beaten there are stairs in its hall too. Much later a beaten dungeon wakes up again.
## Keys are not in your bag: they belong to the dungeon, so none can be lost (GameState.dungeons).

const SHEET := "res://assets/art/spikes.png"   # 16 x 24 px: holes, points, half out, all the way out
const CYCLE := 2.6            # seconds of the spikes: in the floor, a warning, out
const WARN_FROM := 1.5
const OUT_FROM := 1.8
const IN_FROM := 2.5
const BAND := 3               # tiles side by side that move together
const STEP_IN := 0.35         # seconds in a room before its guards stand up
const CLEAR := 3.0            # tiles: none of them right next to you
const HIT_AGAIN := 0.8
const DART_SPEED := 120.0
const DART_SECONDS := 1.9
const GLOB := {"glob": Color("5ad0e0")}
const LOCK_NAMES := {"copper": "copper", "silver": "silver", "bone": "great"}
const NEAR := 6                # areas around you to look for one in creative mode
const LAIR_EDGE := 2          # tiles inside the door of the hall

var _world: Node2D
var _time := 0.0
var _room: Variant = null     # where you are in the grid
var _in_room := 0.0
var _awake := {}              # room -> {"left": how many must fall, "who": [Animal]}
var _hurt := 0.0
var _shots := {}              # statue -> the last time it shot, in rounds
var _sheet: Texture2D = load(SHEET)


func _init(world: Node2D) -> void:
	_world = world
	z_index = -1     # above the floor, below everyone


func _ready() -> void:
	_world.bosses.beaten.connect(_on_boss_beaten)


# --- What is known about them ----------------------------------------------------------------------

func _generator() -> DungeonGenerator:
	return _world.map.generator.dungeons() if _world.map != null else null


## The dungeon a cell is in, or null.
func plan_at(cell: Vector2i) -> DungeonPlan:
	return _generator().plan_in(DungeonGenerator.area_of(cell)) if _world.map != null and Levels.is_dungeon(cell) else null


func here() -> DungeonPlan:
	return plan_at(_world.world_to_cell(_world.player.position)) if _world.level == Levels.DUNGEONS else null


## What you did in the dungeon of an area: {"door": where you came in, "keys", "beaten": rooms, "won": a day, or 0}.
func state(area: Vector2i) -> Dictionary:
	if not GameState.dungeons.has(area):
		GameState.dungeons[area] = {"door": GameState.NO_BED, "keys": [], "beaten": [], "won": 0}
	return GameState.dungeons[area]


## How much stronger everyone is in the one you are in.
func harder() -> int:
	var plan := here()
	return int(plan.kind["harder"]) if plan != null else 0


## The walls are too hard for any pick, or nobody would need a key.
static func is_hard(world: Node2D, cell: Vector2i) -> bool:
	return Levels.is_dungeon(cell) and world.get_tile(cell) == world.T.CAVE_WALL


## Days until a beaten one wakes up again, 0 if it is awake.
func rests(area: Vector2i) -> int:
	var won: int = GameState.dungeons.get(area, {"won": 0})["won"]
	return maxi(0, won + int(Balance.num("dungeons", "rest_days")) - _world.clock.day) if won > 0 else 0


func loot_of(cell: Vector2i) -> String:
	var plan := plan_at(cell)
	return plan.kind["hoard"] if cell == plan.hoard else plan.kind["chest"]


# --- In and out --------------------------------------------------------------------------------------

## Right click on what belongs to a dungeon. True if this did.
func interact(cell: Vector2i) -> bool:
	var named: String = TileDefs.get_def(_world.get_tile(cell))["name"]
	if named in DungeonGenerator.GATES.values():
		enter(cell)
	elif named == "DUNGEON_STAIRS":
		leave()
	elif named in DungeonPlan.LOCKS:
		_unlock(cell)
	elif named == "KEY_CHEST":
		_open_key_chest(cell)
	else:
		return false
	return true


## Through a gate, or the door of a crypt, into the dungeon of that area.
func enter(door: Vector2i) -> void:
	var area := DungeonGenerator.area_of(door)
	var plan := _generator().plan_in(area) if _world.map != null else null
	if plan == null:
		_world.hud.toast("The way in has fallen in")
		return
	var was: Dictionary = state(area)
	if was["won"] > 0 and rests(area) == 0:
		_restore(area)
		was = state(area)
	was["door"] = door
	_world.caves.arrive(plan.stairs + Vector2i.DOWN)
	_world.audio.play("mine", 0.6)
	_world.hud.toast("You enter %s. %s" % [plan.kind["name"], "It is quiet now" if was["won"] > 0 else "The stairs take you out again at any time"], 4.0)


func leave() -> void:
	var area := DungeonGenerator.area_of(_world.world_to_cell(_world.player.position))
	_world.caves.arrive(door_of(area) + Vector2i.DOWN)


## Where you come out: where you went in, or its gate if you got in some other way.
func door_of(area: Vector2i) -> Vector2i:
	var door: Vector2i = state(area)["door"]
	if door != GameState.NO_BED:
		return door
	var gate: Variant = _generator().gate_in(area)
	if gate != null:
		return gate
	_world.landmarks.plan_home(area)
	for site: Dictionary in _world.landmarks.sites:
		if site["type"] == SurfacePlaces.CRYPT and site["area"] == area:
			return site["cell"]
	return area * DungeonGenerator.AREA + Vector2i.ONE * (DungeonGenerator.AREA / 2)


## Into the nearest one, whatever leads to it (creative mode). False if there is none near.
func enter_nearest(from: Vector2i) -> bool:
	var best: Variant = null
	for step in BuildTools.filled(Rect2i(-NEAR, -NEAR, NEAR * 2 + 1, NEAR * 2 + 1)) if _world.map != null else []:
		var area := DungeonGenerator.area_of(from) + step
		if not _generator().kind_in(area).is_empty() and (best == null or step.length() < (best - DungeonGenerator.area_of(from)).length()):
			best = area
	if best == null:
		return false
	enter(door_of(best))
	return true


## The one you are in, from the beginning.
func start_over() -> void:
	var area := DungeonGenerator.area_of(_world.world_to_cell(_world.player.position))
	var door := door_of(area)
	_world.bosses.dismiss()
	_restore(area)
	state(area)["door"] = door
	_awake.clear()
	_world.caves.arrive(here().stairs + Vector2i.DOWN)


## Everything is as it was before you came.
func _restore(area: Vector2i) -> void:
	GameState.dungeons.erase(area)
	var mine: Array = GameState.places.keys().filter(func(cell: Vector2i) -> bool: return Levels.is_dungeon(cell) and DungeonGenerator.area_of(cell) == area)
	_world.change_together(func() -> void:
		for cell: Vector2i in mine:
			_world.set_place(cell, [_world.original_tile(cell), WorldData.NOTHING, WorldData.NOTHING]))


# --- Keys and locks -----------------------------------------------------------------------------------

func _open_key_chest(cell: Vector2i) -> void:
	var plan := plan_at(cell)
	var place: Variant = plan.room_at(cell)
	var was: Dictionary = state(DungeonGenerator.area_of(cell))
	if not place in was["beaten"] and _world.animals.enabled:
		_world.hud.toast("The chest won't open while its guards stand")
		return
	_world.set_tile(cell, TileDefs.id_of("KEY_CHEST_OPEN"))
	take_key(plan.rooms[place]["key"])


func take_key(key: String) -> void:
	var was: Dictionary = state(DungeonGenerator.area_of(_world.world_to_cell(_world.player.position)))
	if not key in was["keys"]:
		was["keys"].append(key)
	_world.audio.play("chime")
	_world.hud.toast("The %s key! Somewhere in here is the door for it" % LOCK_NAMES[key] if key != "bone" else "The great key! It opens the hall of whoever rules here", 4.0)


func _unlock(cell: Vector2i) -> void:
	var key: String = DungeonPlan.KEYS[DungeonPlan.LOCKS.find(TileDefs.get_def(_world.get_tile(cell))["name"])]
	if not key in state(DungeonGenerator.area_of(cell))["keys"]:
		_world.hud.toast("Locked. It takes the %s key, and that is in a chest in here" % LOCK_NAMES[key], 3.0)
		return
	_world.set_tile(cell, _world.T.CAVE_FLOOR)
	_world.audio.play("craft")
	_world.effects.puff(cell)


# --- Every frame ----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	var plan := here()
	visible = plan != null
	if plan == null:
		_awake.clear()    # they are gone when you leave the level
		_room = null
		return
	_time += delta
	_hurt = maxf(0.0, _hurt - delta)
	queue_redraw()
	if _world.is_over():
		return
	var cell: Vector2i = _world.world_to_cell(_world.player.position)
	var place: Variant = plan.room_at(cell)
	_in_room = _in_room + delta if place == _room else 0.0
	_room = place
	_prick(cell)
	_count_guards()
	if place == null:
		return
	_shoot(plan, place)
	if place == plan.hall:
		_meet(plan, cell)
	elif _in_room >= STEP_IN and _world.animals.enabled and not _awake.has(place) and not place in state(DungeonGenerator.area_of(cell))["beaten"]:
		_call_up(plan, place, cell)
	_mind_boss(plan, cell)


# --- Guards ------------------------------------------------------------------------------------------------

func _call_up(plan: DungeonPlan, place: Vector2i, here_now: Vector2i) -> void:
	var room: Dictionary = plan.rooms[place]
	var wait := {"left": 0, "who": []}
	var kinds: Array = plan.kind["guards"]
	for i in room["guards"].size():
		var cell: Vector2i = room["guards"][i]
		if Vector2(cell - here_now).length() < CLEAR:
			cell = room["box"].position + room["box"].size - (cell - room["box"].position) - Vector2i.ONE   # on the other side
		var chief: bool = room["kind"] == "key" and i == 0
		var one: Animal = _world.animals.spawn_at(cell, plan.kind["elite"] if chief else kinds[(i + place.x + place.y) % kinds.size()], chief, true)
		if one == null:
			continue
		wait["left"] += 1
		wait["who"].append(one)
		one.killed.connect(func() -> void: wait["left"] -= 1)
		_world.effects.puff(cell)
	_awake[place] = wait
	if wait["left"] > 0:
		_world.audio.play("bite", 0.6)


func _count_guards() -> void:
	for place: Vector2i in _awake.keys():
		var wait: Dictionary = _awake[place]
		wait["who"] = wait["who"].filter(func(one: Variant) -> bool: return is_instance_valid(one) and not one.is_dying() and not one.is_queued_for_deletion())
		if not wait["who"].is_empty():
			continue
		_awake.erase(place)    # if they only got lost, they will be there again
		if wait["left"] <= 0:
			_beat(place)


func _beat(place: Vector2i) -> void:
	var plan := here()
	var beaten: Array = state(DungeonGenerator.area_of(plan.corner))["beaten"]
	if place in beaten:
		return
	beaten.append(place)
	if plan.rooms[place]["kind"] == "key":
		_world.audio.play("craft")
		_world.hud.toast("The chest clicks open", 2.5)


# --- Traps ----------------------------------------------------------------------------------------------------

## How far the spikes of a cell are in their round, in seconds.
func _round(plan: DungeonPlan, cell: Vector2i) -> float:
	return fposmod(_time + (CYCLE / 2.0 if posmod((cell.x - plan.corner.x) / BAND, 2) == 1 else 0.0), CYCLE)


func are_out(plan: DungeonPlan, cell: Vector2i) -> bool:
	var at := _round(plan, cell)
	return at >= OUT_FROM and at < IN_FROM


func _prick(cell: Vector2i) -> void:
	var plan := here()
	if _hurt > 0.0 or not plan.spikes.has(cell) or _world.get_tile(cell) != TileDefs.id_of("SPIKES") or not are_out(plan, cell) or _world.player.is_invulnerable():
		return
	_hurt = HIT_AGAIN
	_world.player.flash_hurt()
	_world.audio.play("hurt")
	_world.stats.damage(Balance.num("dungeons", "spike_damage") * (1.0 - _world.survival.damage_blocked()), "trap")


## The statues of the room you are in shoot by turns.
func _shoot(plan: DungeonPlan, place: Vector2i) -> void:
	var every := Balance.num("dungeons", "shot_every")
	var box: Rect2i = plan.rooms[place]["box"]
	var turn := 0
	for cell: Vector2i in plan.statues:
		if not box.has_point(cell):
			continue
		turn += 1
		var count := floori(_time / every + turn * 0.37)
		if _shots.get(cell, count) != count and _in_room > STEP_IN:
			_fire(plan, cell, plan.statues[cell])
		_shots[cell] = count


func _fire(plan: DungeonPlan, cell: Vector2i, way: Vector2i) -> void:
	var shot := Projectile.new(_world)
	shot.look = plan.kind["shot"]
	shot.colour = GLOB.get(shot.look, Projectile.GLOB)
	shot.from_player = false
	shot.damage = roundi(Balance.num("dungeons", "shot_damage"))
	shot.velocity = Vector2(way) * DART_SPEED
	shot.lifetime = DART_SECONDS
	shot.position = _world.cell_to_world(cell) + Vector2(way) * 14.0
	_world.add_child(shot)
	_world.audio.play("bite", 1.5)


func _draw() -> void:
	var plan := here()
	if plan == null:
		return
	var half := ViewZoom.half_view() + Vector2(32, 32)
	var middle: Vector2 = ViewZoom.centre_of(_world)
	for cell: Vector2i in plan.spikes:
		var at: Vector2 = _world.cell_to_world(cell)
		if absf(at.x - middle.x) > half.x or absf(at.y - middle.y) > half.y:
			continue
		var t := _round(plan, cell)
		var frame := 0 if t < WARN_FROM else 1 if t < OUT_FROM else 3 if t > OUT_FROM + 0.06 and t < IN_FROM else 2
		draw_texture_rect_region(_sheet, Rect2(at - Vector2(8, 16), Vector2(16, 24)), Rect2(frame * 16, 0, 16, 24))


# --- The boss --------------------------------------------------------------------------------------------------

func _meet(plan: DungeonPlan, cell: Vector2i) -> void:
	if state(DungeonGenerator.area_of(cell))["won"] > 0 or _world.bosses.alive() or not (plan.rooms[plan.hall]["box"] as Rect2i).grow(-LAIR_EDGE).has_point(cell):
		return
	_world.bosses.wake(plan.kind["boss"], plan.lair)


## It stays in its hall: go out, and it rests and heals.
func _mind_boss(plan: DungeonPlan, cell: Vector2i) -> void:
	if _world.bosses.alive() and _world.bosses.boss.def["id"] == plan.kind["boss"] and not (plan.rooms[plan.hall]["box"] as Rect2i).grow(LAIR_EDGE).has_point(cell):
		_world.hud.toast("%s goes back to its rest" % _world.bosses.display_name(plan.kind["boss"]), 2.5)
		_world.bosses.dismiss()


func _on_boss_beaten(id: String) -> void:
	var plan := here()
	if plan == null or plan.kind["boss"] != id or _room != plan.hall:
		return
	state(DungeonGenerator.area_of(plan.corner))["won"] = _world.clock.day
	for thing: Array in [[plan.out, "DUNGEON_STAIRS"], [plan.hoard, "CAVE_CHEST"]]:
		if _world.world_to_cell(_world.player.position) == thing[0]:
			_world.player.position.y += 16.0
		_world.set_tile(thing[0], TileDefs.id_of(thing[1]))
		_world.effects.puff(thing[0])
	_world.audio.play("chime")
	_world.hud.toast("Stairs appear, and the treasure of this place is yours", 4.0)


# --- Saving -----------------------------------------------------------------------------------------------------

## [area x, area y, door x, door y, level, keys, rooms as [x, y], the day it was won] each.
static func to_rows() -> Array:
	return GameState.dungeons.keys().map(func(area: Vector2i) -> Array:
		var one: Dictionary = GameState.dungeons[area]
		var door: Array = Levels.to_row(one["door"]) if one["door"] != GameState.NO_BED else [0, 0, Levels.DUNGEONS]
		return [area.x, area.y] + door + [one["keys"], one["beaten"].map(func(place: Vector2i) -> Array: return [place.x, place.y]), one["won"]])


static func from_rows(rows: Array) -> Dictionary:
	var found := {}
	for row: Array in rows:
		found[Vector2i(int(row[0]), int(row[1]))] = {
			"door": GameState.NO_BED if int(row[4]) == Levels.DUNGEONS else Levels.from_row(row.slice(2, 5)),
			"keys": row[5].filter(func(key: Variant) -> bool: return key in DungeonPlan.KEYS),
			"beaten": row[6].map(func(at: Array) -> Vector2i: return Vector2i(int(at[0]), int(at[1]))),
			"won": maxi(0, int(row[7]))}
	return found
