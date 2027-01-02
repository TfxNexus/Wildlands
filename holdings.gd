class_name Holdings
extends RefCounted
## What is yours, all over the world (3.0, D-145): your settlements, and every other spot where you
## put something you use, gathered into places. The map draws it (map_view.gd) and lists it
## (holdings_page.gd). Everything is counted from what is saved, so it works far away too.

const REACH := 12               # tiles: things closer than this belong to one place
const NONE := Settlement.NONE
const SAME := 10                # px: icons of one kind closer than this become one with a number
const APART := 9.0              # px: others wait for you to zoom in
## In the order in which they keep their place on a crowded map.
const GROUPS: Array[Dictionary] = [
	{"id": "works", "icon": "great hall", "name": "Great works", "one": "great work", "many": "great works"},
	{"id": "portal", "icon": "portal", "name": "Portals", "one": "portal", "many": "portals"},
	{"id": "bed", "icon": "beds", "name": "Beds", "one": "bed", "many": "beds"},
	{"id": "store", "icon": "chests", "name": "Chests", "one": "chest", "many": "chests"},
	{"id": "craft", "icon": "workshop", "name": "Fires and workplaces", "one": "workplace", "many": "workplaces"},
	{"id": "field", "icon": "fields", "name": "Fields and fruit trees", "one": "field", "many": "fields"},
	{"id": "animal", "icon": "animals", "name": "Animals", "one": "animal house", "many": "animal houses"},
	{"id": "defence", "icon": "defence", "name": "Towers and traps", "one": "tower or trap", "many": "towers and traps"},
	{"id": "trade", "icon": "trade", "name": "Trading posts and landings", "one": "trading post", "many": "trading posts"},
	{"id": "boat", "icon": "sailing boat", "name": "Boats", "one": "boat", "many": "boats"}]
const WORK_ICONS := {"harbour": "harbour", "market": "market", "great_hall": "great hall", "lighthouse": "white lighthouse"}

static var hidden := {}         # groups you switched off on the map
static var waiting: Array[Vector2i] = []   # areas with homes of others that weren't looked at since the game was loaded
static var _of_tile := {}


## A settlement, or a spot of yours outside of one.
class Place:
	var cell := Vector2i.ZERO   # the banner, or the thing nearest to its middle
	var is_town := false
	var parts := {}             # group -> the cells of its things


static func group_of(tile: int) -> String:
	if _of_tile.is_empty():
		for pair: Array in [["craft", "fire"], ["craft", "furnace"], ["craft", "anvil"], ["store", "chest"], ["bed", "bed"]]:
			for named: String in Rooms.GROUPS[pair[1]]:
				_of_tile[TileDefs.id_of(named)] = pair[0]
		_of_tile[TileDefs.id_of(Farm.TILE)] = "field"
	if not _of_tile.has(tile):
		var def := TileDefs.get_def(tile)
		_of_tile[tile] = "animal" if def.has("room") or (def.has("keep") and def["name"] == "HIVE") else "field" if def.has("orchard") \
			else "defence" if def.has("tower") or def.has("trap") else "trade" if def.has("trade") else "works" if def.has("work") else "portal" if def.has("portal") else ""
	return _of_tile[tile]


## Everything you own: settlements first, then the rest, each from near to far.
static func all(world: Node2D, here: Vector2i) -> Array[Place]:
	var towns := {}
	for cell: Vector2i in GameState.settlements:
		var town := Place.new()
		town.cell = cell
		town.is_town = true
		towns[cell] = town
	var lived_in := {}          # areas of the map where others have homes, not known yet which things are theirs
	for key: Vector2i in GameState.homes:
		var area := Villages.area_of(key)
		if not world.landmarks.is_housed(area):
			lived_in[area] = true
	waiting.clear()
	var loose := {}             # [layer, square of the map] -> cells
	for cell: Vector2i in GameState.places:
		var group := group_of(WorldData.top(GameState.places[cell]))
		if group == "" or not world.landmarks.homes.owner_of(cell).is_empty():
			continue
		var town := Settlement.at(cell) if Levels.layer(cell) == 0 else NONE
		if town != NONE:
			_put(towns[town], group, cell)
		else:
			var area := Vector2i((Vector2(Levels.flat(cell)) / (Landmarks.REGION * EndlessGenerator.CHUNK)).floor())
			if lived_in.has(area):
				if not area in waiting:
					waiting.append(area)
				continue
			var square := Vector3i(floori(Levels.flat(cell).x / float(REACH)), floori(Levels.flat(cell).y / float(REACH)), Levels.layer(cell))
			if not loose.has(square):
				loose[square] = []
			loose[square].append([group, cell])
	for boat in GameState.boats:
		var cell := Boats.cell_of(boat)
		var town := Settlement.at(cell)
		if town != NONE:
			_put(towns[town], "boat", cell)
			continue
		var square := Vector3i(floori(cell.x / float(REACH)), floori(cell.y / float(REACH)), 0)
		if not loose.has(square):
			loose[square] = []
		loose[square].append(["boat", cell])
	var out: Array[Place] = []
	while not loose.is_empty():
		out.append(_gather(loose))
	for one in out:
		one.cell = _middle(one)
	var near := func(a: Place, b: Place) -> bool:
		if a.is_town != b.is_town:
			return a.is_town
		if Levels.layer(a.cell) != Levels.layer(b.cell):   # what lies below comes last
			return Levels.layer(a.cell) > Levels.layer(b.cell)
		return (Levels.flat(a.cell) - Levels.flat(here)).length_squared() < (Levels.flat(b.cell) - Levels.flat(here)).length_squared()
	out.append_array(towns.values())
	out.sort_custom(near)
	return out


static func _put(into: Place, group: String, cell: Vector2i) -> void:
	if not into.parts.has(group):
		into.parts[group] = []
	into.parts[group].append(cell)


## Takes one square and all that touch it.
static func _gather(loose: Dictionary) -> Place:
	var made := Place.new()
	var open: Array[Vector3i] = [loose.keys()[0]]
	while not open.is_empty():
		var square: Vector3i = open.pop_back()
		if not loose.has(square):
			continue
		for thing: Array in loose[square]:
			_put(made, thing[0], thing[1])
		loose.erase(square)
		for x in range(-1, 2):
			for y in range(-1, 2):
				open.append(square + Vector3i(x, y, 0))
	return made


static func _middle(one: Place) -> Vector2i:
	var cells: Array = one.parts.values().reduce(func(sum: Array, more: Array) -> Array: return sum + more, [])
	var sum := Vector2.ZERO
	for cell: Vector2i in cells:
		sum += Vector2(cell)
	var middle := Vector2i((sum / cells.size()).round())
	var best: Vector2i = cells[0]
	for cell: Vector2i in cells:
		if (cell - middle).length_squared() < (best - middle).length_squared():
			best = cell
	return best


# --- In words --------------------------------------------------------------------------------------

static func many(one: Place, group: String) -> int:
	return one.parts.get(group, []).size()


## The name of a settlement, of a waypoint you put there, or what it is.
static func title(one: Place) -> String:
	if one.is_town:
		return GameState.settlements[one.cell]["name"]
	for point: Dictionary in Waypoints.here():
		if Levels.layer(point["cell"]) == Levels.layer(one.cell) and Vector2(point["cell"] - one.cell).length() < REACH and point["name"] != "":
			return point["name"]
	return "Outpost" if many(one, "bed") > 0 else "Farm" if many(one, "field") + many(one, "animal") > 0 else "Workshop" if many(one, "craft") > 1 \
		else "Store" if many(one, "store") > 0 else "Fire and tools" if many(one, "craft") > 0 else "Trading post" if many(one, "trade") > 0 else "Defences" if many(one, "defence") > 0 else "Boat"


static func icon(one: Place) -> String:
	if one.is_town:
		return "settlement"
	for id: String in ["bed", "field", "animal", "store", "craft", "trade", "defence", "works", "boat"]:
		if one.parts.has(id):
			return icon_of(id, one.parts[id][0])
	return "home"


static func icon_of(group: String, cell: Vector2i) -> String:
	if group == "works" and GameState.works.has(cell):
		return WORK_ICONS[GameState.works[cell]["kind"]]
	return group_def(group)["icon"]


static func group_def(id: String) -> Dictionary:
	for one in GROUPS:
		if one["id"] == id:
			return one
	return {}


## How things are there: [words, is it bad?] each.
static func news(world: Node2D, one: Place) -> Array:
	var out := []
	if one.is_town:
		_town_news(world, one.cell, out)
	var ripe := 0
	var dry := 0
	for cell: Vector2i in one.parts.get("field", []):
		if world.farm.is_ripe(cell):
			ripe += 1
		elif world.farm.crop_at(cell) != "" and GameState.farm[cell]["wet"] <= 0.0 and world.farm.is_thirsty(cell):
			dry += 1
	if one.parts.has("field"):
		out.append(["%s%s" % [_count("field", many(one, "field")), ", %d ripe" % ripe if ripe > 0 else ""], false])
		if dry > 0:
			out.append(["%d without water" % dry, true])
	if one.parts.has("animal"):
		var there: Array = GameState.kept.filter(func(pet: Dictionary) -> bool: return pet["home"] in one.parts["animal"])
		var hungry := there.filter(func(pet: Dictionary) -> bool: return pet["food"] <= 0.0 or pet["drink"] <= 0.0).size()
		out.append(["%s, %d animals" % [_count("animal", many(one, "animal")), there.size()], false])
		if hungry > 0:
			out.append(["%d hungry or thirsty" % hungry, true])
	if one.parts.has("store"):
		var things := 0
		for cell: Vector2i in one.parts["store"]:
			for number: int in ChestSlots.totals(GameState.storage.get(cell, [])).values():
				things += number
		out.append(["%s, %d things" % [_count("store", many(one, "store")), things], false])
	for id: String in ["bed", "craft", "defence", "trade", "boat"]:
		if one.parts.has(id):
			out.append([_count(id, many(one, id)), false])
	return out


static func _count(id: String, number: int) -> String:
	return "%d %s" % [number, group_def(id)["one" if number == 1 else "many"]]


static func _town_news(world: Node2D, town: Vector2i, out: Array) -> void:
	if GameState.raid.get("town", NONE) == town:
		out.append(["Raiders are here!" if Raids.is_on_at(town) else "Raid %s" % world.raids.when(), true])
	var folk := Settlers.of_town(town)
	var moods := Moods.count(town)
	out.append(["%d of %d settlers%s" % [folk.size(), Settlers.room(town), "" if moods == "" else ": " + moods], false])
	var stuck := {}
	for key: Vector2i in folk:
		var one: Dictionary = GameState.folk[key]
		if one["leaves"] > 0:
			out.append(["%s wants to leave" % one["name"], true])
		elif one.get("why", "") != "" and one["job"] != "rest":
			stuck[one["why"]] = int(stuck.get(one["why"], 0)) + 1
	for why: String in stuck.keys().slice(0, 2):
		out.append(["%d can't work: %s" % [stuck[why], why], true])
	var done: Array[String] = []
	for kind: Dictionary in Works.data()["works"]:
		var cell := Works.find(town, kind["id"])
		if Works.is_done(cell):
			done.append(kind["name"] if done.is_empty() else String(kind["name"]).to_lower())
		if cell == NONE or Works.is_done(cell):
			continue
		var waits: String = GameState.works[cell].get("why", "")
		out.append(["%s, %d%% built" % [kind["name"], floori(Works.progress(GameState.works[cell]) * 100.0)], false])
		if waits != "":
			out.append([waits, true])
	if not done.is_empty():
		out.append([", ".join(done), false])


# --- On the map -------------------------------------------------------------------------------------------

## What gets an icon: [group, icon, cell between them, how many] each. `step` is px per tile. Close
## together ones of a kind are one; when it is too crowded, only the more important ones.
static func marks(places: Array[Place], layer: int, step: float) -> Array:
	var out := []
	for one in places:
		if Levels.layer(one.cell) != layer:
			continue
		var kept := []
		if one.is_town:
			kept.append(["", "settlement", Vector2(one.cell), 1])
		for group in GROUPS:
			if hidden.has(group["id"]):
				continue
			var piles := {}     # square of the map -> [icon, sum, how many]
			for cell: Vector2i in one.parts.get(group["id"], []):
				var pic := icon_of(group["id"], cell)
				var square := [pic, Vector2i((Vector2(cell) * step / SAME / 2.0).floor())]
				var pile: Array = piles.get(square, [Vector2.ZERO, 0])
				piles[square] = [pile[0] + Vector2(cell), pile[1] + 1]
			for square: Array in piles:
				var middle: Vector2 = piles[square][0] / piles[square][1]
				var by := kept.find_custom(func(mark: Array) -> bool:
					var way: Vector2 = (mark[2] - middle).abs() * step
					return maxf(way.x, way.y) < APART + 2.0)
				if by < 0:
					kept.append([group["id"], square[0], middle, piles[square][1]])
				elif kept[by][1] == square[0]:
					kept[by][3] += piles[square][1]
		out += kept
	return out


static func words_of(mark: Array) -> String:
	if mark[0] == "":
		return GameState.settlements[Vector2i(mark[2])]["name"]
	if mark[0] == "works":
		for kind: String in WORK_ICONS:
			if WORK_ICONS[kind] == mark[1]:
				return Works.def(kind)["name"]
	if mark[0] == "portal" and mark[3] == 1 and GameState.portals.has(Vector2i(mark[2])):
		return "Portal: %s" % GameState.portals[Vector2i(mark[2])]["name"]
	return _count(mark[0], mark[3])
