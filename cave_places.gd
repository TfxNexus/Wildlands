class_name CavePlaces
extends RefCounted
## The special places of every kind of cave and every region of the Deeps and the Core (2.7, D-122). What they
## are is in data/cave_places.json: rows of letters, with KEY for what they mean. Like all land they
## come from the seed alone. Places with rooms have a "blueprint" instead of rows: one of
## data/cave_blueprints.json, the same files that the creative panel makes (blueprint.gd, D-123).
## One of these for each level; each looks after the areas that hold no mine or grotto
## (cave_generator.gd).

const PATH := "res://data/cave_places.json"
const AREA := CaveGenerator.REGION
const TRIES := 40
const OPENINGS := 4          # cells of its border that must be open already, so you can walk in
const GUARD := "g"
const CHEST := "C"
## A space leaves the cave as it is. X is the place's own thing, % the rest of the room it takes up.
const KEY := {".": "CAVE_FLOOR", "g": "CAVE_FLOOR", "%": "PLACE_PART", "C": "CAVE_CHEST", "W": "CAVE_WALL", "#": "SUPPORT", "O": "OLD_PILLAR",
	"L": "CITY_LAMP", "G": "GLOWCAP", "*": "CRYSTAL", "S": "CRYSTAL_SPIRE", "w": "WATER", "T": "GREAT_TOADSTOOL", "t": "TABLE", "s": "STOOL", "h": "CHAIR",
	"b": "BARREL", "u": "CUPBOARD", "k": "BOOKSHELF", "e": "BED", "f": "FURNACE", "a": "ANVIL",
	"E": "OLD_ENGINE", "P": "OLD_PRESS", "j": "SCRAP_HEAP", "l": "CORE_LAMP", "I": "OBSIDIAN_SPIRE", "R": "GLOWING_ROCK", "M": "MAGMA"}
const PLANT := "p"           # the plant of the region, and its ore
const ORE := "o"

static var _all: Array = []
static var _plans := {}      # blueprint -> {"size", "tops": spot -> tile name, "covers": spot -> type}

var always := false          # also in worlds from before there were places
var _seed: int
var _names: Array[String]    # of the regions on this level
var _region_at: Callable     # cell -> a place in _names
var _is_floor: Callable      # cell -> is it open without any place?
var _is_free: Callable       # cell -> may a place cover it?
var _is_taken: Callable      # area -> does it hold a mine or grotto?
var _block := Rect2i()       # the city: places take the room of a house, this from the corner of its block
var _known := {}             # area -> {"def", "at"} or {}


func _init(world_seed: int, names: Array[String], region_at: Callable, is_floor: Callable, is_free: Callable, is_taken: Callable) -> void:
	_seed = world_seed
	_names = names
	_region_at = region_at
	_is_floor = is_floor
	_is_free = is_free
	_is_taken = is_taken


static func all() -> Array:
	if _all.is_empty():
		_all = ItemDefs.load_json(PATH)
	return _all


## The entry of a place by its id, or {}.
static func def_of(id: String) -> Dictionary:
	for def: Dictionary in all():
		if def["id"] == id:
			return def
	return {}


static func ids() -> Array[String]:
	var found: Array[String] = []
	for def: Dictionary in all():
		found.append(def["id"])
	return found


static func area_of(cell: Vector2i) -> Vector2i:
	return Vector2i((Vector2(cell) / AREA).floor())


## What a blueprint puts where. A chest or a big thing of a place that stands in a room (an
## "on_floor" tile) hides its floor in the file, so it gets that of a neighbour.
static func plan_of(def: Dictionary) -> Dictionary:
	var named: String = def["blueprint"]
	if not _plans.has(named):
		var plan := blueprint(named)
		var made := {"size": plan.size, "tops": {}, "covers": {}}
		for spot: Vector2i in plan.cells:
			var top := WorldData.top(plan.cells[spot])
			if top == WorldData.NOTHING:
				continue
			var cover := int(plan.cells[spot][WorldData.COVER])
			if TileDefs.get_def(top).has("on_floor"):
				for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]:
					cover = maxi(cover, int(plan.cells.get(spot + step, [-1, -1, -1])[WorldData.COVER]))
			made["tops"][spot] = String(TileDefs.get_def(top)["name"])
			if cover != WorldData.NOTHING:
				made["covers"][spot] = cover
		_plans[named] = made
	return _plans[named]


static func blueprint(named: String) -> Blueprint:
	for entry: Dictionary in ItemDefs.load_json(Blueprint.CAVES):
		if entry["name"] == named:
			return Blueprint.from_dict(entry)
	return null


static func size_of(def: Dictionary) -> Vector2i:
	if def.has("blueprint"):
		return plan_of(def)["size"]
	return Vector2i(String(def["rows"][0]).length(), def["rows"].size())


## The place covering a cell, as [id, letter], or []. In a blueprint the letter is a tile name.
func at(cell: Vector2i) -> Array:
	var place := in_area(area_of(cell))
	if place.is_empty():
		return []
	var spot: Vector2i = cell - place["at"]
	var size := size_of(place["def"])
	if spot.x < 0 or spot.y < 0 or spot.x >= size.x or spot.y >= size.y:
		return []
	if place["def"].has("blueprint"):
		var top: String = plan_of(place["def"])["tops"].get(spot, "")
		return [] if top == "" else [place["def"]["id"], top]
	var letter := String(place["def"]["rows"][spot.y])[spot.x]
	return [] if letter == " " else [place["def"]["id"], letter]


## The name of the tile that a letter stands for in a region.
static func tile_for(id: String, letter: String, plant: String, ore: String) -> String:
	match letter:
		"X": return def_of(id)["thing"]
		PLANT: return plant if plant != "" else "GLOWCAP"
		ORE: return ore
	return KEY.get(letter, letter)


## The place in an area: {"def", "at": its corner}, or {}.
func in_area(area: Vector2i) -> Dictionary:
	if CaveGenerator.rules < Chasms.GEN and not always:
		return {}
	if not _known.has(area):
		_known[area] = {}   # what is asked while looking for it finds nothing
		if not _is_taken.call(area):
			_known[area] = _find(area)
	return _known[area]


## The blueprints reaching into a box.
func built_in(box: Rect2i) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var first := area_of(box.position)
	var last := area_of(box.end - Vector2i.ONE)
	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			var place := in_area(Vector2i(x, y))
			if not place.is_empty() and place["def"].has("blueprint") and Rect2i(place["at"], size_of(place["def"])).intersects(box):
				found.append(place)
	return found


## Where the cells of a letter are.
static func cells_of(place: Dictionary, letter: String) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	if place["def"].has("blueprint"):
		if letter == GUARD:
			for spot: Array in place["def"]["guards"]:
				found.append(place["at"] + Vector2i(int(spot[0]), int(spot[1])))
			return found
		var tops: Dictionary = plan_of(place["def"])["tops"]
		for spot: Vector2i in tops:
			if tops[spot] == KEY.get(letter, letter):
				found.append(place["at"] + spot)
		return found
	var rows: Array = place["def"]["rows"]
	for y in rows.size():
		for x in String(rows[y]).length():
			if String(rows[y])[x] == letter:
				found.append(place["at"] + Vector2i(x, y))
	return found


func _find(area: Vector2i) -> Dictionary:
	var pick := WorldGenerator.cell_rand(_seed, area, 90)
	for i in TRIES:
		var middle := area * AREA + Vector2i(7 + WorldGenerator.cell_rand(_seed, area, 91 + i * 2) % (AREA - 14), 6 + WorldGenerator.cell_rand(_seed, area, 92 + i * 2) % (AREA - 12))
		var region: String = _names[_region_at.call(middle)]
		var here := all().filter(func(def: Dictionary) -> bool: return def["region"] == region)
		if here.is_empty():
			continue
		var def: Dictionary = here[(pick + i * here.size() / TRIES) % here.size()]   # another one if there is no room for it
		var size := size_of(def)
		var corner := middle - size / 2
		if def.get("house", false):
			corner = Vector2i((Vector2(middle) / Vector2(_block.size)).floor()) * _block.size + _block.position
		if _fits(Rect2i(corner, size), area, region, def.get("house", false)):
			return {"def": def, "at": corner}
	return {}


func use_blocks(block: Vector2i, street: int) -> void:
	_block = Rect2i(Vector2i.ONE * street, block)


func _fits(room: Rect2i, area: Vector2i, region: String, house: bool) -> bool:
	if not Rect2i(area * AREA, Vector2i.ONE * AREA).encloses(room):
		return false
	var last := room.end - Vector2i.ONE
	for corner: Vector2i in [room.position, last, Vector2i(last.x, room.position.y), Vector2i(room.position.x, last.y)]:
		if _names[_region_at.call(corner)] != region:
			return false
	for x in range(room.position.x, room.end.x):
		for y in range(room.position.y, room.end.y):
			if not _is_free.call(Vector2i(x, y)):
				return false
	var open := 0
	var around := room.grow(1) if house else room   # the street in front of it
	for x in range(around.position.x, around.end.x):
		open += int(_is_floor.call(Vector2i(x, around.end.y - 1)))
		open += int(not house and _is_floor.call(Vector2i(x, around.position.y)))
	for y in range(around.position.y + 1, around.end.y - 1) if not house else []:
		open += int(_is_floor.call(Vector2i(around.position.x, y))) + int(_is_floor.call(Vector2i(around.end.x - 1, y)))
	return open >= (around.size.x if house else OPENINGS)


## The nearest one of a kind to a cell, or {}. `reach`: areas around it.
func nearest(id: String, cell: Vector2i, reach: int) -> Dictionary:
	var region: String = def_of(id)["region"]
	var here := area_of(cell)
	for ring in reach:
		var best := {}
		for x in range(-ring, ring + 1):
			for y in ([-ring, ring] if absi(x) != ring else range(-ring, ring + 1)):
				var area := here + Vector2i(x, y)
				if not [Vector2i(8, 8), Vector2i(24, 8), Vector2i(16, 16), Vector2i(8, 24), Vector2i(24, 24)].any(func(spot: Vector2i) -> bool: return _names[_region_at.call(area * AREA + spot)] == region):
					continue   # quick: most areas are something else
				var place := in_area(area)
				if place.is_empty() or place["def"]["id"] != id or Rect2i(place["at"], size_of(place["def"])).has_point(cell):
					continue
				if best.is_empty() or (place["at"] - cell).length_squared() < (best["at"] - cell).length_squared():
					best = place
		if not best.is_empty():
			return best
	return {}
