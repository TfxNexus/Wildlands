class_name DungeonPlan
extends RefCounted
## One dungeon (3.5, D-167): rooms from data/dungeons.json put together by the seed. It is a grid
## of 4 by 5 rooms with the hall of its boss at the top. From the entry grow three parts, one
## behind the other: the copper key lies in the first and opens the second, the silver key lies in
## that one and opens the third, and there lies the key to the hall of the boss. So whatever the
## seed does, it can always be finished.

const PATH := "res://data/dungeons.json"
const GRID := Vector2i(4, 5)
const PITCH := Vector2i(15, 11)          # tiles from one room to the next: a room, and 2 of rock
const ROOM := PITCH - Vector2i(2, 2)
const HALL := PITCH * 2 - Vector2i(2, 2)
const SIZE := GRID * PITCH
const MIDDLE := ROOM / 2
const KEYS: Array[String] = ["copper", "silver", "bone"]
const LOCKS: Array[String] = ["COPPER_LOCK", "SILVER_LOCK", "GREAT_LOCK"]
const PART := 3                          # rooms in a part, besides the one behind its door
const TRIES := 200
const WAYS: Array[Vector2i] = [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]
const LETTERS := {"^": "SPIKES", ">": "DART_STATUE", "<": "DART_STATUE", "K": "KEY_CHEST", "C": "CAVE_CHEST", "S": "DUNGEON_STAIRS"}

static var _data := {}

var kind: Dictionary
var corner: Vector2i
var tiles := {}        # cell -> name of a tile; everything else is rock
var rooms := {}        # place in the grid -> {"kind", "box": the floor inside, "guards": [cells], "key", "part"}
var hall: Vector2i     # the place of the hall of the boss in the grid: its top left one
var doors := {}        # cell -> the key it takes
var ways := {}         # [place, place] -> the key for it, "" if it stands open
var statues := {}      # cell -> which way it shoots
var spikes := {}       # cell -> true
var stairs: Vector2i
var out: Vector2i      # where the other stairs appear once the boss is beaten
var hoard: Vector2i
var lair: Vector2i     # of the boss

var _seed: int
var _area: Vector2i


static func data() -> Dictionary:
	if _data.is_empty():
		_data = ItemDefs.load_json(PATH)
	return _data


static func kinds() -> Array:
	return data()["kinds"]


static func kind_of(id: String) -> Dictionary:
	for one: Dictionary in kinds():
		if one["id"] == id:
			return one
	return {}


## `at`: its top left cell, on the level of the dungeons.
func _init(world_seed: int, area: Vector2i, which: Dictionary, at: Vector2i) -> void:
	_seed = world_seed
	_area = area
	kind = which
	corner = at
	for attempt in TRIES:
		if _grow(attempt * 100):
			break
	_furnish()


func _roll(salt: int) -> int:
	return WorldGenerator.cell_rand(_seed, _area, 4000 + salt)


# --- Which rooms there are ------------------------------------------------------------------------

func _is_hall(place: Vector2i) -> bool:
	return Rect2i(hall, Vector2i(2, 2)).has_point(place)


func _grow(salt: int) -> bool:
	rooms = {}
	ways = {}
	hall = Vector2i(_roll(salt) % (GRID.x - 1), 0)
	rooms[Vector2i(_roll(salt + 1) % GRID.x, GRID.y - 1)] = {"kind": "entry", "key": "", "part": 0, "deep": 0}
	var step := salt + 2
	for part in KEYS.size():
		for i in PART + (1 if part > 0 else 0):
			step += 1
			var from := rooms.keys().filter(func(place: Vector2i) -> bool: return (rooms[place]["part"] == part or i == 0) and not _free_around(place).is_empty())
			if from.is_empty():
				return false
			var old: Vector2i = from[_roll(step) % from.size()]
			var near := _free_around(old)
			var place: Vector2i = near[(_roll(step) >> 8) % near.size()]
			rooms[place] = {"kind": "", "key": "", "part": part, "deep": rooms[old]["deep"] + 1}
			ways[[old, place]] = KEYS[part - 1] if i == 0 and part > 0 else ""
		var last := Vector2i(-1, -1)     # its key lies as far in as it can
		for place: Vector2i in rooms:
			if rooms[place]["part"] == part and rooms[place]["kind"] == "" and (last.x < 0 or rooms[place]["deep"] >= rooms[last]["deep"]):
				last = place
		rooms[last]["kind"] = "key"
		rooms[last]["key"] = KEYS[part]
	var doorsteps := []                  # where the hall can be entered from
	for place: Vector2i in rooms:
		for way in WAYS:
			if _is_hall(place + way):
				doorsteps.append([place, place + way])
	if doorsteps.is_empty():
		return false
	ways[doorsteps[_roll(salt + 99) % doorsteps.size()]] = KEYS[-1]
	_name_rooms(salt)
	return true


func _free_around(place: Vector2i) -> Array:
	return WAYS.map(func(way: Vector2i) -> Vector2i: return place + way).filter(func(next: Vector2i) -> bool:
		return Rect2i(Vector2i.ZERO, GRID).has_point(next) and not rooms.has(next) and not _is_hall(next))


## Treasure at the end of a dead end, and fights and traps by turns in all the others.
func _name_rooms(salt: int) -> void:
	var treasure := Vector2i(-1, -1)
	for place: Vector2i in rooms:
		if rooms[place]["kind"] == "" and ways.keys().filter(func(pair: Array) -> bool: return place in pair).size() == 1:
			treasure = place
	var turn := _roll(salt + 98)
	for place: Vector2i in rooms:
		if rooms[place]["kind"] != "":
			continue
		rooms[place]["kind"] = "treasure" if place == treasure else ["fight", "trap"][turn % 2]
		if place != treasure:
			turn += 1


# --- What is in them ---------------------------------------------------------------------------------

func _furnish() -> void:
	var used := {}
	for place: Vector2i in rooms:
		var room: Dictionary = rooms[place]
		var fitting: Array = data()["rooms"].filter(func(one: Dictionary) -> bool: return one["kind"] == room["kind"])
		var roll := WorldGenerator.cell_rand(_seed, _area * 8 + place, 4001)
		var nth: int = used.get(room["kind"], roll % 7)   # no room twice before all were there
		used[room["kind"]] = nth + 1
		_lay(room, corner + place * PITCH + Vector2i.ONE, fitting[nth % fitting.size()]["rows"], (roll >> 8) % 2 == 1)
	var big := {"kind": "boss", "key": "", "part": KEYS.size()}
	_lay(big, corner + hall * PITCH + Vector2i.ONE, kind["hall"], _roll(97) % 2 == 1)
	rooms[hall] = big
	for pair: Array in ways:
		_open_way(pair[0], pair[1], ways[pair])


func _lay(room: Dictionary, at: Vector2i, rows: Array, flip: bool) -> void:
	var size := Vector2i(String(rows[0]).length(), rows.size())
	room["box"] = Rect2i(at, size)
	room["guards"] = []
	for y in size.y:
		for x in size.x:
			var letter := String(rows[y])[x]
			var cell := at + Vector2i(size.x - 1 - x if flip else x, y)
			if letter != "#":
				tiles[cell] = LETTERS.get(letter, "CAVE_FLOOR")
			match letter:
				"O": tiles[cell] = kind["thing"]
				"L": tiles[cell] = kind["lamp"]
				"~": tiles[cell] = kind["pool"]
				"g": room["guards"].append(cell)
				"K": room["chest"] = cell
				"S": stairs = cell
				"U": out = cell
				"B": lair = cell
				"H": hoard = cell
				">", "<": statues[cell] = Vector2i.RIGHT if (letter == ">") != flip else Vector2i.LEFT
			if tiles.get(cell, "") == "SPIKES":
				spikes[cell] = true


## Through the rock between two rooms: three tiles wide, or one with a door in it.
func _open_way(from: Vector2i, to: Vector2i, key: String) -> void:
	var first := from.min(to)
	var middle := corner + first * PITCH + Vector2i.ONE + MIDDLE
	var across := to.x != from.x
	for wide: int in ([0] if key != "" else [-1, 0, 1]):
		for deep in 2:
			tiles[middle + (Vector2i(MIDDLE.x + 1 + deep, wide) if across else Vector2i(wide, MIDDLE.y + 1 + deep))] = "CAVE_FLOOR"
	if key != "":
		var door := middle + (Vector2i(MIDDLE.x + 1, 0) if across else Vector2i(0, MIDDLE.y + 1 + 1))
		tiles[door] = LOCKS[KEYS.find(key)]
		doors[door] = key


# --- Questions -----------------------------------------------------------------------------------------

## The place in the grid of the room a cell is in, or null on a way between two.
func room_at(cell: Vector2i) -> Variant:
	var place := Vector2i((Vector2(cell - corner) / Vector2(PITCH)).floor())
	if _is_hall(place):
		place = hall
	return place if rooms.has(place) and (rooms[place]["box"] as Rect2i).has_point(cell) else null


## What someone with these keys can reach from the stairs. Spikes can be crossed.
func reach(keys: Array) -> Dictionary:
	var seen := {stairs + Vector2i.DOWN: true}
	var todo: Array[Vector2i] = [stairs + Vector2i.DOWN]
	while not todo.is_empty():
		var cell: Vector2i = todo.pop_back()
		for way in WAYS:
			var next := cell + way
			if seen.has(next) or not tiles.has(next):
				continue
			if doors.has(next):
				if not doors[next] in keys:
					continue
			elif not TileDefs.is_walkable(TileDefs.id_of(tiles[next])) or TileDefs.get_def(TileDefs.id_of(tiles[next])).has("deadly"):
				continue
			seen[next] = true
			todo.append(next)
	return seen
