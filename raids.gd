class_name Raids
extends RefCounted
## Raids on your settlement (3.0, D-142). At dawn you hear that raiders come the next night, from
## which side and how many. If you are home then you fight them with guards, towers and traps. If
## you are away your defence is counted against them, so a town that is ready looks after itself.
## They want what is in the chests; nothing you marked as your own. Off, normal or hard in the
## settings. Numbers and words: data/raids.json.
##
## GameState.raid: {} or {"town", "day" (the night it comes), "side" (0 north, 1 east, 2 south,
## 3 west), "size", "on", "slain", "gone" (got away), "taken" (with something of yours)}.

const PATH := "res://data/raids.json"
const NONE := Settlement.NONE
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const AROUND := 8              # tiles around your land where they can walk
const LEFT_HOME := 12.0        # seconds you can be away before the rest is counted
const PATIENCE := 8.0          # seconds they look for a way in
const REDRAW := 2.0            # seconds between two maps of the land
const BREAKING := 10.0         # a wooden door is as far as this many steps
const DRAWING := 1500          # microseconds each frame

static var _data := {}

var _world: Node2D
var _day := -1
var _come := 0.0               # until the next one walks in
var _waited := 0.0
var _absent := 0.0
var _map: AStarGrid2D          # where raiders can walk
var _next: AStarGrid2D         # the map being drawn
var _at := 0
var _next_of := -1
var _map_of := -1              # Building.changes at that time
var _age := 0.0
var _entry: Array[Vector2i] = []


func _init(world: Node2D) -> void:
	_world = world


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


# --- What is going on ---------------------------------------------------------------------------

static func is_on() -> bool:
	return GameState.raid.get("on", false)


static func is_on_at(town: Vector2i) -> bool:
	return is_on() and GameState.raid["town"] == town


## Raiders that are still to come or still here.
static func left() -> int:
	return 0 if GameState.raid.is_empty() else maxi(0, int(GameState.raid["size"]) - int(GameState.raid["slain"]) - int(GameState.raid["gone"]))


static func side_name() -> String:
	return data()["sides"][GameState.raid["side"]]


## Where they come from, for the maps, or NONE.
static func mark() -> Vector2i:
	if GameState.raid.is_empty() or not GameState.settlements.has(GameState.raid["town"]):
		return NONE
	var town: Vector2i = GameState.raid["town"]
	return Levels.flat(town) + SIDES[GameState.raid["side"]] * (Settlement.reach(town) + 5)


static func size_for(town: Vector2i) -> int:
	var many := float(data()["size"][GameState.settlements[town]["rank"]])
	return roundi(many * (float(data()["hard"]) if GameSettings.raids == 2 else 1.0))


static func has_chief(town: Vector2i) -> bool:
	return GameState.settlements[town]["rank"] >= int(data()["chief_from"])


## "tonight", "tomorrow night".
func when() -> String:
	var days: int = GameState.raid["day"] - _world.clock.day
	return "tonight" if days <= 0 else "tomorrow night" if days == 1 else "in %d nights" % days


# --- Defence --------------------------------------------------------------------------------------

## What defends a settlement: {"id", "name", "icon", "many", "note", "points"} each.
func parts(town: Vector2i) -> Array:
	var points: Dictionary = data()["points"]
	var land := Settlement.land(town)
	var towers := 0
	var ready := 0
	var arrows := 0
	for cell: Vector2i in GameState.towers:
		if Levels.layer(cell) == 0 and land.has_point(Levels.flat(cell)):
			towers += 1
			arrows += int(GameState.towers[cell])
			ready += int(int(GameState.towers[cell]) > 0)
	var guards := Settlers.of_town(town).filter(func(key: Vector2i) -> bool: return GameState.folk[key]["job"] == "guard" and GameState.folk[key]["comes"] == 0).size()
	var traps := 0
	for cell: Vector2i in GameState.places:
		if Defence.trap(WorldData.top(GameState.places[cell])) != "" and Levels.layer(cell) == 0 and land.has_point(Levels.flat(cell)):
			traps += 1
	var walled: bool = GameState.settlements[town]["rank"] >= Settlement.TOWN or _world.settlement.have(town, "wall") > 0
	return [
		{"id": "guard", "name": "Guards", "icon": "iron_sword", "many": guards, "note": "Give settlers the job Guard" if guards == 0 else "Awake all night", "points": guards * float(points["guard"])},
		{"id": "tower", "name": "Guard towers", "icon": "guard_tower", "many": towers, "note": "Craft one at an anvil" if towers == 0 else "%d arrows in them" % arrows if ready == towers else "%d without arrows" % (towers - ready), "points": ready * float(points["tower"])},
		{"id": "trap", "name": "Traps", "icon": "spike_trap", "many": traps, "note": "Put them where raiders walk" if traps == 0 else "Hurt or hold raiders", "points": minf(float(points["traps_most"]), traps * float(points["trap"]))},
		{"id": "wall", "name": "A wall around it", "icon": "granite_wall", "many": int(walled), "note": "The town wall: granite all round" if Works.has(town, "town_wall") else "Stone holds, wood can break" if walled else "With gates: raiders can't open them",
			"points": float(points["wall"]) * (2.0 if Works.has(town, "town_wall") else 1.0) if walled else 0.0}]


func strength(town: Vector2i) -> int:
	var sum := 0.0
	for part: Dictionary in parts(town):
		sum += part["points"]
	return int(sum)


## What so many raiders are worth, with their chief.
static func might(many: int, chief: bool) -> int:
	return many + (int(data()["chief"]) - 1 if chief and many > 0 else 0)


# --- Days -------------------------------------------------------------------------------------------

func _plan() -> void:
	var today: int = _world.clock.day
	var raid := GameState.raid
	if not raid.is_empty() and not raid["on"] and (GameSettings.raids == 0 or raid["day"] < today or not GameState.settlements.has(raid["town"])):
		GameState.raid = {}
	if GameSettings.raids == 0 or not GameState.raid.is_empty():
		return
	var towns := GameState.settlements.keys().filter(func(town: Vector2i) -> bool: return GameState.settlements[town]["rank"] >= int(data()["from_rank"]))
	if towns.is_empty():
		return
	if GameState.raid_next == 0:
		GameState.raid_next = today + int(data()["first"]) - 1
	if today >= GameState.raid_next:
		announce(towns.pick_random())


## The setting has changed.
func replan() -> void:
	_plan()


func announce(town: Vector2i) -> void:
	_set_out(town, _world.clock.day + 1)
	_world.hud.discovered(_icon(), "Raiders come to %s tomorrow night!" % GameState.settlements[town]["name"])
	_world.hud.toast("%d raiders are coming from the %s tomorrow night. The banner shows your defence" % [GameState.raid["size"], side_name()], 6.0)
	_world.audio.play("chime", 0.6)


func _set_out(town: Vector2i, day: int) -> void:
	GameState.raid = {"town": town, "day": day, "side": randi_range(0, 3), "size": size_for(town), "on": false, "slain": 0, "gone": 0, "taken": false}


static func _icon() -> AtlasTexture:
	var made := AtlasTexture.new()
	made.atlas = load(Discoveries.SHEET)
	made.region = Discoveries.region_of("raiders")
	return made


## Creative mode: at any hour.
func come_now(town: Vector2i) -> void:
	_set_out(town, _world.clock.day)
	_begin()


func at_night() -> void:
	if not GameState.raid.is_empty() and not is_on() and GameState.raid["day"] <= _world.clock.day and GameState.settlements.has(GameState.raid["town"]):
		_begin()


## Who is still here runs off.
func at_dawn() -> void:
	if not is_on():
		return
	for one in raiders():
		GameState.raid["taken"] = GameState.raid["taken"] or not one.sack.is_empty()
		one.despawn()
	GameState.raid["gone"] = GameState.raid["size"] - GameState.raid["slain"]
	_finish()


func _is_home(town: Vector2i) -> bool:
	return _world.level >= 0 and Settlement.land(town).grow(10).has_point(Levels.flat(_world.world_to_cell(_world.player.position)))


func _begin() -> void:
	GameState.raid["on"] = true
	_absent = 0.0
	_waited = 0.0
	_come = 0.0
	_forget_map()
	if not _is_home(GameState.raid["town"]):
		_count_out()
		return
	_world.audio.play("chime", 0.5)
	(func() -> void: _world.hud.toast("Raiders! They come from the %s" % side_name(), 4.0)).call_deferred()   # after "Night falls"


func raiders() -> Array:
	return _world.spawner.enemies().filter(func(one: Enemy) -> bool: return one is Raider and one.town != NONE)


## Call every frame.
func update(delta: float) -> void:
	if _day != _world.clock.day:
		_day = _world.clock.day
		_plan()
	if not is_on():
		return
	var town: Vector2i = GameState.raid["town"]
	if not GameState.settlements.has(town):   # the banner is gone: nothing here to rob
		for one in raiders():
			one.despawn()
		GameState.raid = {}
		return
	_absent = 0.0 if _is_home(town) else _absent + delta
	if _absent > LEFT_HOME:
		for one in raiders():
			GameState.raid["taken"] = GameState.raid["taken"] or not one.sack.is_empty()
			one.despawn()
		_count_out()
		return
	_draw_map(town, delta)
	var here := raiders().size()
	if left() == 0:
		_finish()
	elif here < left() and _map != null:
		_come -= delta
		if _come <= 0.0:
			_come = float(data()["gap"])
			var from := _way_in(town)
			if from == NONE:
				_waited += _come
				if _waited > PATIENCE and here == 0:   # water or cliffs all round
					_count_out()
				return
			var chief: bool = has_chief(town) and here + int(GameState.raid["slain"]) + int(GameState.raid["gone"]) == int(GameState.raid["size"]) - 1
			_world.spawner.add_raider(from, chief).town = town


func on_slain(one: Raider) -> void:
	GameState.count("raiders")
	_world.give_loot(DropTables.roll("raid_camp" if one.chief else "raider"), one.position)
	if not one.sack.is_empty():
		_world.drops.spawn(one.sack[0], one.sack[1], one.sack[2], one.position)
	if is_on_at(one.town):
		GameState.raid["slain"] += 1


## One got away.
func on_gone(one: Raider) -> void:
	if is_on_at(one.town):
		GameState.raid["gone"] += 1
		if not one.sack.is_empty():
			GameState.raid["taken"] = true
			_world.hud.toast("A raider got away with %d %s" % [one.sack[1], ItemDefs.display_name(one.sack[0]).to_lower()], 3.0)


# --- How it ends -----------------------------------------------------------------------------------

## You are not there: what is left of them against what defends the place.
func _count_out() -> void:
	var town: Vector2i = GameState.raid["town"]
	var many := left()
	var short := might(many, has_chief(town)) - strength(town)
	for cell: Vector2i in GameState.towers:
		if Settlement.at(cell) == town:
			GameState.towers[cell] = maxi(0, int(GameState.towers[cell]) - ceili(many / 2.0))
	if short <= 0:
		GameState.raid["slain"] += many
		_finish()
		return
	var lost := {}
	for i in mini(short, many):
		var got := _steal_any(town)
		if not got.is_empty():
			lost[got[0]] = int(lost.get(got[0], 0)) + int(got[1])
	GameState.raid["slain"] += many - mini(short, many)
	GameState.raid["gone"] += mini(short, many)
	GameState.raid["taken"] = GameState.raid["taken"] or not lost.is_empty()
	_finish(", ".join(lost.keys().map(func(id: String) -> String: return "%d %s" % [lost[id], ItemDefs.display_name(id).to_lower()])))


func _finish(lost: String = "") -> void:
	var raid := GameState.raid
	var town: Vector2i = raid["town"]
	var called: String = GameState.settlements[town]["name"]
	var won: bool = not raid["taken"] and int(raid["slain"]) * 2 >= int(raid["size"])
	var home := _is_home(town)
	var words := ""
	if won:
		words = "%s beat the raiders! What they had is %s" % [called, "at the banner" if home else "in your chests"]
		_pay(town, home)
	elif raid["taken"]:
		words = "Raiders got away with %s" % (lost if lost != "" else "some of your things")
	else:
		words = "The raiders left %s with empty hands" % called
	for key: Vector2i in Settlers.of_town(town):
		Moods.lift(GameState.folk[key], int(data()["won"]) if won else int(data()["lost"]) if raid["taken"] else 0)
	GameState.raid_last = [_world.clock.day, won, words]
	GameState.raid = {}
	GameState.raid_next = _world.clock.day + _pause()
	_map = null
	_next = null
	_world.audio.play("chime", 1.0 if won else 0.6)
	(func() -> void: _world.hud.discovered(_icon(), words)).call_deferred()


static func _pause() -> int:
	var days: Array = data()["every_hard" if GameSettings.raids == 2 else "every"]
	return randi_range(int(days[0]), int(days[1]))


## The prize: beside the banner, or into the chests while you are away.
func _pay(town: Vector2i, home: bool) -> void:
	var loot := DropTables.roll(data()["tables"][GameState.settlements[town]["rank"]])
	var spot: Vector2 = _world.cell_to_world(town) + Vector2(0, 20)
	if home:
		_world.give_loot(loot, spot)
		return
	for row: Dictionary in loot:
		var many := randi_range(int(row["min"]), int(row["max"]))
		var went: int = _world.settlers.store(town, row["item"], many, int(row["quality"]))
		if went < many:
			_world.drops.spawn(row["item"], many - went, int(row["quality"]), spot)


# --- Stealing ----------------------------------------------------------------------------------------

## The chests they rob: all with something in them, but none you marked as your own.
func chests(town: Vector2i) -> Array:
	return _world.settlers.town_of(town)["stores"].filter(func(cell: Vector2i) -> bool:
		return GameState.storage.has(cell) and StoreRules.rule(cell) != StoreRules.MINE and not ChestSlots.totals(GameState.storage[cell]).is_empty())


## A handful of one thing: [id, how many, how good], or [].
func steal(cell: Vector2i) -> Array:
	if not GameState.storage.has(cell):
		return []
	var there := ChestSlots.totals(GameState.storage[cell])
	if there.is_empty():
		return []
	var id: String = there.keys().pick_random()
	var many := mini(ceili(int(there[id]) / 2.0), randi_range(int(data()["steal"][0]), int(data()["steal"][1])))
	var got: Array = _world.settlers.take_from(cell, id, many)
	return [id, int(got[0]), int(got[1])]


func _steal_any(town: Vector2i) -> Array:
	var all := chests(town)
	return steal(all.pick_random()) if not all.is_empty() else []


# --- Their way ----------------------------------------------------------------------------------------

func _forget_map() -> void:
	_map = null
	_next = null
	_map_of = -1
	_entry.clear()


## Can they hack through this?
func is_breakable(cell: Vector2i) -> bool:
	return GameSettings.break_walls and _world.siege.is_weak(cell)


func is_free(cell: Vector2i) -> bool:
	return _world.settlers.can_walk(cell, _ground()) and not TileDefs.is_door(_world.get_tile(cell))


func _ground() -> int:
	return _world.heights.at(Levels.flat(GameState.raid["town"])) if not GameState.raid.is_empty() else 0


## A part each frame. The old map stays until the new one is done.
func _draw_map(town: Vector2i, delta: float) -> void:
	_age += delta
	if _next == null:
		if _map != null and (_map_of == _world.building.changes or _age < REDRAW):
			return
		_next = AStarGrid2D.new()
		_next.region = Settlement.land(town).grow(AROUND)
		_next.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_next.update()
		_next_of = _world.building.changes
		_at = 0
	var box := _next.region
	var ground: int = _world.heights.at(Levels.flat(town))
	var until := Time.get_ticks_usec() + DRAWING
	while _at < box.get_area() and Time.get_ticks_usec() < until:
		var cell := box.position + Vector2i(_at % box.size.x, _at / box.size.x)
		_at += 1
		if is_free(cell):
			continue
		if _world._grid.has(cell) and _world.heights.at(cell) == ground and is_breakable(cell):
			_next.set_point_weight_scale(cell, BREAKING)
		else:
			_next.set_point_solid(cell)
	if _at >= box.get_area():
		_map = _next
		_map_of = _next_of
		_next = null
		_age = 0.0


## Somewhere at the edge of your land on their side, or on another side if there is no way there.
func _way_in(town: Vector2i) -> Vector2i:
	if not _entry.is_empty():
		return _entry.pick_random()
	var reach := Settlement.reach(town)
	var here := Levels.flat(town)
	for turn in [0, 1, 3, 2]:
		var side: Vector2i = SIDES[(int(GameState.raid["side"]) + turn) % 4]
		for i in 60:
			var far := maxi(8, reach + randi_range(2, 6) - i / 5)
			var cell := here + side * far + Vector2i(side.y, side.x) * randi_range(-reach / 2, reach / 2)
			if not _map.is_in_boundsv(cell) or _map.is_point_solid(cell) or _map.get_point_weight_scale(cell) > 1.0 \
					or _world.cell_to_world(cell).distance_to(_world.player.position) < 96.0:
				continue
			var path := way(cell, here)
			if not path.is_empty() and (path[-1] - here).length() < maxf(far * 0.6, 4.0):   # at least up to your walls
				_entry.append(cell)
				if _entry.size() >= 6:
					break
		if not _entry.is_empty():
			if turn != 0:
				GameState.raid["side"] = (int(GameState.raid["side"]) + turn) % 4
			return _entry.pick_random()
	return NONE


## From cell to cell, or as near as one gets. The end can be something solid: a chest, a banner.
func way(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	if _map == null or not _map.is_in_boundsv(from) or not _map.is_in_boundsv(to):
		return []
	var ends: Array[Vector2i] = [from, to]
	var solid := ends.map(func(cell: Vector2i) -> bool: return _map.is_point_solid(cell))
	for cell in ends:
		_map.set_point_solid(cell, false)
	var path := _map.get_id_path(from, to, true)
	for i in 2:
		_map.set_point_solid(ends[i], solid[i])
	if solid[1] and not path.is_empty() and path[-1] == to:
		path.pop_back()
	return path


func is_outside(town: Vector2i, cell: Vector2i) -> bool:
	return not Settlement.land(town).has_point(Levels.flat(cell))


## Where a thief leaves your land.
func way_out() -> Vector2i:
	return _entry.pick_random() if not _entry.is_empty() else mark()


# --- Saving ---------------------------------------------------------------------------------------------

## [x, y, level, day, side, size, on, slain, gone, taken], or [].
static func to_row(raid: Dictionary) -> Array:
	return [] if raid.is_empty() else Levels.to_row(raid["town"]) + [raid["day"], raid["side"], raid["size"], int(raid["on"]), raid["slain"], raid["gone"], int(raid["taken"])]


## Only for a settlement that is there (settlements are read before).
static func from_row(row: Array) -> Dictionary:
	if row.is_empty() or not GameState.settlements.has(Levels.from_row(row)):
		return {}
	return {"town": Levels.from_row(row), "day": int(row[3]), "side": clampi(int(row[4]), 0, 3), "size": maxi(1, int(row[5])),
		"on": int(row[6]) == 1, "slain": int(row[7]), "gone": int(row[8]), "taken": int(row[9]) == 1}
