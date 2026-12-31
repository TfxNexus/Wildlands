class_name Homes
extends RefCounted
## Homes of people on the surface of new worlds (2.8, D-126): one in every second area of the map
## (landmarks.gd). What they look like is in data/homes.json, who lives in them in data/people.json,
## and both come from the seed. When the area is first decided its house is built from ordinary
## pieces, as if someone had placed them, so doors, roofs, light and saving work by themselves.

const PATH := "res://data/homes.json"
const PEOPLE := "res://data/people.json"
const GEN := 14
const PERCENT := 60
const TRIES := 60
const EDGE := 5              # tiles from the border of the area
const SHORE := 12            # tiles a fisher walks to the water
const KEY := {"B": "BED", "C": "STORAGE", "T": "TABLE", "S": "STOOL", "k": "BOOKSHELF", "u": "CUPBOARD", "o": "COUNTER", "n": "BENCH",
	"b": "BARREL", "P": "PLANTER", "L": "LAMP", "F": "FURNACE", "A": "ANVIL", "R": "CAMPFIRE", "Y": "TORCH", "f": "FENCE", "I": "PILLAR",
	"l": "LEANTO", "=": "DIRT", "d": "DIRT", "y": "COTTON", "q": "MUSHROOM"}
const THEIRS := "This house belongs to someone"
const WALLS := {"#": "WALL", "W": "WINDOW", "D": "DOOR"}
const WOOD := {"grassland": "", "forest": "BIRCH_", "desert": "PALM_", "beach": "PALM_", "snow": "PINE_", "mountains": "PINE_", "swamp": "MANGROVE_"}

static var enabled := true  # tests of building want the land to themselves
static var _homes: Array = []
static var _people := {}

var all := {}                # area -> what _make() returns

var _of := {}                # cell -> the home, square or signpost it belongs to
var _tried := {}             # area -> how many spots of it were looked at so far
var _world: Node2D
var _marks: Landmarks


func _init(world: Node2D, marks: Landmarks) -> void:
	_world = world
	_marks = marks


static func people() -> Dictionary:
	if _people.is_empty():
		_people = JSON.parse_string(FileAccess.get_file_as_string(PEOPLE))
	return _people


static func person(id: String) -> Dictionary:
	for one: Dictionary in people()["people"]:
		if one["id"] == id:
			return one
	return {}


static func home(id: String) -> Dictionary:
	if _homes.is_empty():
		_homes = JSON.parse_string(FileAccess.get_file_as_string(PATH))["homes"]
	for one: Dictionary in _homes:
		if one["id"] == id:
			return one
	return {}


static func size_of(id: String) -> Vector2i:
	var rows: Array = home(id)["rows"]
	return Vector2i(String(rows[0]).length(), rows.size())


## How a person looks and is called: {"name", "look"}. `roll`: number -> a number from the seed.
static func someone(def: Dictionary, roll: Callable) -> Dictionary:
	var pick := func(from: Array, salt: int) -> Variant: return from[int(roll.call(salt)) % from.size()]
	var choice: Dictionary = pick.call(def["looks"], 1)
	var look := CharacterArt.look_of("")
	var free := {"skin": CharacterArt.colors("skin"), "eyes": CharacterArt.colors("eyes"),
		"hair_color": ["brown", "auburn", "black", "blond", "red", "brown", "black"], "boots_color": ["brown", "black"]}
	var salt := 3
	for part: String in ["face", "hair", "hat", "beard", "shirt", "accent", "shirt_color", "legs", "legs_color", "skin", "eyes", "hair_color", "boots_color"]:
		salt += 1
		if choice.has(part) or free.has(part):
			look[part] = pick.call(choice.get(part, free.get(part)), salt)
	return {"name": pick.call(choice["names"], 2), "look": CharacterArt.repaired(look)}


# --- Finding a place --------------------------------------------------------------------------

## Decides whether someone lives in this area, and builds the house if it wasn't there yet. Looking
## closely at a spot takes a while, so this does it for one spot at a time: call it until it is true.
func plan(area: Vector2i) -> bool:
	var size := Landmarks.REGION * EndlessGenerator.CHUNK
	if not _tried.has(area):
		if GameState.world_gen < GEN or not enabled:
			return true
		if not _marks.villages.plan(area):
			return false
		if _marks.villages.all.has(area):
			return true
		if not may_live_in(area):
			return true
		_tried[area] = 0
	while _tried[area] < TRIES:
		var i: int = _tried[area]
		_tried[area] += 1
		var middle := area * size + Vector2i(10 + _roll(area, 10 + i * 2) % (size - 20), 10 + _roll(area, 11 + i * 2) % (size - 20))
		if not _marks._is_free(middle):
			continue
		var biome := _biome(middle)
		var id := _who(biome, _roll(area, 1 if i < TRIES / 2 else 3))   # another one if there is no room
		if id == "":
			continue
		var box := Rect2i(middle - size_of(person(id)["home"]) / 2, size_of(person(id)["home"]))
		if not Rect2i(area * size, Vector2i.ONE * size).grow(-EDGE).encloses(box) or not _may_fit(box):
			continue
		if not _fits(box, biome):
			return false
		var made := _make(area, id, biome, box)
		if id == "fisher" and made["w"].is_empty():
			return false
		settle(made)
		break
	_tried.erase(area)
	return true


## Someone lives here from now on.
func settle(made: Dictionary) -> void:
	all[made["area"]] = made
	_clear(made["box"])
	_marks.sites.append({"type": made["person"] + "'s home", "cell": made["door"], "biome": made["biome"]})
	belong(made)


## Builds something that isn't yours, the first time its area is decided.
func belong(made: Dictionary) -> void:
	for cell: Vector2i in made["places"]:
		_of[cell] = made
	if not GameState.homes.has(made["area"]):
		GameState.homes[made["area"]] = true
		_build(made)


## Those of an area: one, or all of a village.
func in_area(area: Vector2i) -> Array:
	var keys: Array = _marks.villages.all[area]["homes"] if _marks.villages.all.has(area) else [area]
	return keys.filter(func(key: Vector2i) -> bool: return all.has(key)).map(func(key: Vector2i) -> Dictionary: return all[key])


func may_live_in(area: Vector2i) -> bool:
	var start := Vector2i((Vector2(_world.map.spawn) / (Landmarks.REGION * EndlessGenerator.CHUNK)).floor())
	return maxi(absi(area.x - start.x), absi(area.y - start.y)) <= 1 or _roll(area, 0) % 100 < PERCENT   # always near the start


func _roll(area: Vector2i, salt: int) -> int:
	return WorldGenerator.cell_rand(_world.world_seed, area, 400 + salt)


func _biome(cell: Vector2i) -> String:
	return TileDefs.get_def(_world.map.generator.tile_at(cell)).get("biome", "")


static func _who(biome: String, roll: int) -> String:
	var choices: Array[String] = []
	for one: Dictionary in people()["people"]:
		for i in int(one["biomes"].get(biome, 0)):
			choices.append(one["id"])
	return "" if choices.is_empty() else choices[roll % choices.size()]


## What is quick to see: level ground that nothing else needs.
func _may_fit(box: Rect2i) -> bool:
	var around := box.grow(1)
	return _world.map.generator.heights.is_level(around) and _marks.taken_in(around).is_empty() \
		and not around.grow(int(Landmarks.SPAWN_CLEAR) - 6).has_point(_world.map.spawn)


## Dry, and at least half of one kind of land.
func _fits(box: Rect2i, biome: String) -> bool:
	var around := box.grow(1)
	var same := 0
	for x in range(around.position.x, around.end.x):
		for y in range(around.position.y, around.end.y):
			var type: int = _world.map.generator.tile_at(Vector2i(x, y))
			if type == TileDefs.id_of("WATER"):
				return false
			same += int(TileDefs.get_def(type).get("biome", "") == biome)
	return same >= around.get_area() * (0.2 if biome == "beach" else 0.5)


func _clear(box: Rect2i) -> void:
	var around := box.grow(1)
	for x in range(around.position.x, around.end.x):
		for y in range(around.position.y, around.end.y):
			var cell := Vector2i(x, y)
			var def := TileDefs.get_def(_world.map.generator.tile_at(cell))
			if not def["walkable"] or def.has("hazard"):
				_marks._cleared[cell] = TileDefs.id_of(Landmarks.FLOOR.get(def.get("biome", ""), "GRASS"))
			_marks.under_picture[cell] = true   # no tufts through the floor, and rivers keep away
	_marks._clear_trees(Rect2i(box.position - Vector2i(2, 1), box.size + Vector2i(4, 5)))   # nor hides it


## {"area", "person", "name", "look", "biome", "box", "door", "bed", "places": cell -> [ground, cover, object],
## "house": cell -> is it in the room?, "roof", "shape", and the cells of "w", "m" and "i"}
## `style`: what a village has the same everywhere, of "walls", "roof", "path" and "shape".
func _make(area: Vector2i, id: String, biome: String, box: Rect2i, style: Dictionary = {}) -> Dictionary:
	var def := person(id)
	var plan_def := home(def["home"]).merged(style, true)
	var who := someone(def, func(salt: int) -> int: return _roll(area, 200 + salt))
	var out := {"area": area, "person": id, "name": who["name"], "look": who["look"], "biome": biome, "box": box, "places": {}, "house": {},
		"w": [], "m": [], "i": [], "shape": int(plan_def.get("shape", 0))}
	var wood: String = WOOD.get(biome, "")
	var walls: String = wood if plan_def["walls"] == "wood" else String(plan_def["walls"]).to_upper() + "_"
	out["roof"] = (wood.to_lower() + "roof") if plan_def["roof"] == "wood" else plan_def["roof"]
	var letters := {}
	var flip := _roll(area, 2) % 2 == 1
	for y in box.size.y:
		for x in box.size.x:
			letters[box.position + Vector2i(box.size.x - 1 - x if flip else x, y)] = String(plan_def["rows"][y])[x]
	var outside := _outside(letters)
	for cell: Vector2i in letters:
		var letter: String = letters[cell]
		var place: Array = [WorldData.NOTHING, WorldData.NOTHING, WorldData.NOTHING]
		if not outside.has(cell):
			place[WorldData.COVER] = TileDefs.id_of(wood + "FLOOR")
			out["house"][cell] = not WALLS.has(letter)
		if WALLS.has(letter):
			place[WorldData.OBJECT] = TileDefs.id_of(walls + WALLS[letter])
		elif letter == ",":
			place[WorldData.COVER] = TileDefs.id_of(plan_def["path"])
		elif KEY.has(letter):
			var named: String = wood + KEY[letter]
			var type := TileDefs.id_of(named if TileDefs.has_name(named) else KEY[letter])
			place[WorldData.slot_of(type)] = type
		match letter:
			"D": out["door"] = cell
			"B": out["bed"] = cell
			"w", "d": out["w"].append(cell)
			"m", "i": out[letter].append(cell)
		if WorldData.top(place) != WorldData.NOTHING:
			out["places"][cell] = place
	if id == "fisher":
		out["w"] = _shore(box)
	return out


## The cells that you get to without going through the house.
static func _outside(letters: Dictionary) -> Dictionary:
	var seen := {}
	var queue: Array[Vector2i] = []
	for cell: Vector2i in letters:   # from the border inwards
		if not WALLS.has(letters[cell]) \
				and [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].any(func(way: Vector2i) -> bool: return not letters.has(cell + way)):
			seen[cell] = true
			queue.append(cell)
	var i := 0
	while i < queue.size():
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := queue[i] + way
			if letters.has(next) and not seen.has(next) and not WALLS.has(letters[next]):
				seen[next] = true
				queue.append(next)
		i += 1
	return seen


## Up to three dry places at the water, looked for in rings round the house; none if there is no water.
func _shore(box: Rect2i) -> Array:
	var generator: EndlessGenerator = _world.map.generator
	var water := TileDefs.id_of("WATER")
	var level := generator.heights.at(box.position)
	var found: Array = []
	for away in range(1, SHORE + 1):
		var ring := box.grow(away)
		var inner := box.grow(away - 1)
		for y in range(ring.position.y, ring.end.y):
			for x in range(ring.position.x, ring.end.x):
				var cell := Vector2i(x, y)
				if inner.has_point(cell) or generator.tile_at(cell) != water or generator.heights.at(cell) != level:
					continue
				for way: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
					var stand := cell + way
					if not box.has_point(stand) and not found.has(stand) and TileDefs.is_walkable(generator.tile_at(stand)) and generator.heights.at(stand) == level:
						found.append(stand)
		if found.size() >= 3:
			break
	return found.slice(0, 3)


# --- Building it --------------------------------------------------------------------------------

func _build(made: Dictionary) -> void:
	for cell: Vector2i in made["places"]:
		GameState.places[cell] = made["places"][cell].duplicate()
	for cell: Vector2i in made["house"]:
		GameState.roofs[cell] = [made["roof"], made["shape"], made["house"][cell]]
	_world.roofs.changed()
	if _world.lights != null:
		light(made)


func light(made: Dictionary) -> void:
	for cell: Vector2i in made["places"]:
		_world.lights.on_placed(cell, WorldData.top(GameState.places.get(cell, [-1, -1, -1])))


## The homes that were built before there was light.
func light_all() -> void:
	var done := {}
	for made: Dictionary in _of.values():
		if not done.has(made["area"]):
			done[made["area"]] = true
			light(made)


## True on the plot or in the house of someone else, as far as it is still as they left it: no
## building over their things. Creative mode may.
func is_theirs(cell: Vector2i) -> bool:
	return not GameState.creative and not owner_of(cell).is_empty() and WorldData.slot_of(_world.get_tile(cell)) != WorldData.GROUND


## The doorstep of a home, also when its area wasn't decided yet.
func door_of(area: Vector2i) -> Vector2i:
	if GameState.folk.has(area):   # they live with you now
		return _world.settlers.home_of(area).get("door", Vector2i.ZERO)
	if not all.has(area) and _world.map != null:
		_marks.plan_home(Villages.area_of(area))
	return all[area]["door"] if all.has(area) else Vector2i.ZERO


## The home that a piece belongs to, if it is still as it was built; {} for anything else.
func owner_of(cell: Vector2i) -> Dictionary:
	var made: Dictionary = _of.get(cell, {})
	if made.is_empty() or not GameState.places.has(cell) or GameState.folk.has(made["area"]):   # they moved: it is yours to use
		return {}
	return made if WorldData.top(GameState.places[cell]) == WorldData.top(made["places"][cell]) else {}


## Says whose it is and returns true if you may not touch it. Creative mode may.
func forbids(cell: Vector2i) -> bool:
	if not is_theirs(cell):
		return false
	var made := owner_of(cell)
	_world.hud.toast("This belongs to %s" % made["name"] + (", the %s" % made["person"] if made["person"] != "" else ""), 1.6)
	return true
