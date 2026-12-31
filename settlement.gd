class_name Settlement
extends Node2D
## Land of your own (3.0, D-138). A settlement banner claims a square of land around it. What
## stands on that land and who lives there makes it a camp, a village, a town and a city, and the
## land grows along. Ranks, what they need and all words: data/settlement.json.
##
## GameState.settlements: cell of the banner -> {"name", "colour", "rank", "projects", "day"}. Who
## lives there is in GameState.folk (settlers.gd). A rank you reached stays. A banner you take down keeps name and people in
## GameState.rolled_up until you plant one again. This node also draws the border of the land.

const TILE := "SETTLEMENT_BANNER"
const PIECE := "settlement_banner"
const CAMP := 1
const VILLAGE := 2
const TOWN := 3
const CITY := 4
const NONE := Vector2i(2147483647, 2147483647)
const LOOK := 2.0              # seconds between two looks at what stands there
const NEAR := 0.3              # seconds between two looks at where you are
const SHOW := 6.0              # seconds the border shows by itself
const NAME_MAX := 20
const WALL_ROOM := 300         # tiles inside the wall of a town
const STEPS := 350             # tiles of the wall looked at in one frame
const VILLAGE_ROOM := 24       # tiles between your banner and a village of others
const APART := 84              # tiles between two banners of yours, so two cities still fit
const BEDROOMS := 6            # what makes a district
const FIELDS := 40
const WORKSHOPS := 2
const MOST := 4                # settlements
const DASH := 6.0
const LINES: Array[Color] = [Color("ff8a78"), Color("8cc4ff"), Color("a4e47c"), Color("ffe07a"), Color("cda4ff"), Color("e4e4ee")]

static var _data := {}

var changes := 0               # goes up when land, rank or name changes
var always := false            # show the border all the time

var _world: Node2D
var _have := {}                # banner -> need -> how many there are
var _looked := {}              # banner -> Building.changes at that look
var _walks := {}               # banner -> a search along its wall that goes on
var _walled := {}              # banner -> is there a wall around it?
var _wait := 0.0
var _near_wait := 0.0
var _inside := NONE            # the settlement you are in
var _shown := 0.0


func _init(world: Node2D) -> void:
	_world = world
	z_index = 1
	_world.tile_changed.connect(_on_tile_changed)


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/settlement.json"))
	return _data


# --- What there is ----------------------------------------------------------------------------

static func rank(number: int) -> Dictionary:
	return data()["ranks"][number]


static func reach(cell: Vector2i) -> int:
	return int(rank(GameState.settlements[cell]["rank"])["reach"])


## The land of a banner, in tiles, without a level.
static func land(cell: Vector2i) -> Rect2i:
	var far := reach(cell)
	return Rect2i(Levels.flat(cell) - Vector2i(far, far), Vector2i.ONE * (far * 2 + 1))


## The banner whose land a cell is on, above the ground, or NONE.
static func at(cell: Vector2i) -> Vector2i:
	if Levels.layer(cell) < 0:
		return NONE
	var spot := Levels.flat(cell)
	for banner: Vector2i in GameState.settlements:
		if land(banner).has_point(spot):
			return banner
	return NONE


static func owns(cell: Vector2i) -> bool:
	return at(cell) != NONE


## How many settlements you may have. Every town can send people out to begin another.
static func allowed() -> int:
	return mini(MOST, 1 + GameState.settlements.values().filter(func(one: Dictionary) -> bool: return one["rank"] >= TOWN).size())


## Why a banner can't stand here, or "".
func problem(cell: Vector2i) -> String:
	if Levels.of(cell) != 0 or GameState.roofs.has(cell) or not _world.building.room(cell).is_empty():
		return "A settlement begins under the open sky"
	for banner: Vector2i in GameState.settlements:
		var away := (Levels.flat(banner) - cell).abs()
		if maxi(away.x, away.y) < APART:
			return "%s is too near" % GameState.settlements[banner]["name"]
	if GameState.settlements.size() >= allowed():
		return "You have %d settlements, more is too much to look after" % MOST if allowed() == MOST else "Make %s a town first" % _next_town()
	for one: Dictionary in _world.landmarks.villages.all.values():
		if (one["box"] as Rect2i).grow(VILLAGE_ROOM).has_point(cell):
			return "Too near to %s" % one["name"]
	return ""


## The one that is closest to being a town.
static func _next_town() -> String:
	var small := GameState.settlements.values().filter(func(one: Dictionary) -> bool: return one["rank"] < TOWN)
	small.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["rank"] > b["rank"])
	return small[0]["name"]


# --- Planting and taking down -----------------------------------------------------------------

func _on_tile_changed(cell: Vector2i, _old: int, new: int) -> void:
	var stands := new == TileDefs.id_of(TILE)
	if stands and not GameState.settlements.has(cell):
		_found(cell)
	elif not stands and GameState.settlements.has(cell):
		_roll_up(cell)


func _found(cell: Vector2i) -> void:
	var one := fresh(_world.clock.day)
	var again: bool = not GameState.rolled_up.is_empty()
	for key: String in GameState.rolled_up:
		one[key] = GameState.rolled_up[key]
	GameState.rolled_up = {}
	GameState.settlements[cell] = one
	if again:
		_world.settlers.unroll(cell)
	_inside = cell
	# after "Placed ..."
	(func() -> void: _world.hud.toast(("%s lives on here" if again else "This is %s now. Right click the banner to see what it needs") % one["name"], 4.0)).call_deferred()
	look(cell)
	_on_map(cell)
	show_border()
	_world.audio.play("chime")
	_world.redraw(cell)


func _roll_up(cell: Vector2i) -> void:
	var one: Dictionary = GameState.settlements[cell]
	var projects := maxi(int(one["projects"]), int(GameState.rolled_up.get("projects", 0)))   # two at once become one
	GameState.rolled_up = {"name": one["name"], "colour": one["colour"], "projects": projects}
	_world.settlers.roll_up(cell)
	GameState.settlements.erase(cell)
	GameState.found.erase(cell)
	for kept: Dictionary in [_have, _looked, _walks, _walled]:
		kept.erase(cell)
	if _inside == cell:
		_inside = NONE
	changes += 1
	queue_redraw()
	(func() -> void: _world.hud.toast("%s waits until you plant a banner again" % one["name"], 3.5)).call_deferred()


static func fresh(day: int) -> Dictionary:
	var used := GameState.settlements.values().map(func(one: Dictionary) -> String: return one["name"])
	var free: Array = data()["names"].filter(func(named: String) -> bool: return not named in used)
	return {"name": free.pick_random(), "colour": 0, "rank": 0, "projects": 0, "day": day}


## In the journal and on the map, like any place you know.
func _on_map(cell: Vector2i) -> void:
	var one: Dictionary = GameState.settlements[cell]
	GameState.found[cell] = {"type": "settlement", "name": one["name"], "day": one["day"], "been": true, "land": _world.biome_at(cell)}


func rename(cell: Vector2i, to: String) -> void:
	to = to.strip_edges().left(NAME_MAX)
	if to != "" and GameState.settlements.has(cell):
		GameState.settlements[cell]["name"] = to
		_on_map(cell)
		changes += 1


func paint(cell: Vector2i, colour: int) -> void:
	GameState.settlements[cell]["colour"] = colour
	changes += 1
	_world.redraw(cell)
	queue_redraw()


## For chunk_renderer.gd: its row in settlement.png.
func row(cell: Vector2i) -> int:
	return int(GameState.settlements[cell]["colour"]) if GameState.settlements.has(cell) else 0


# --- Growing ----------------------------------------------------------------------------------

## Takes stock of what stands on the land of a banner.
func look(cell: Vector2i) -> void:
	_looked[cell] = [_world.building.changes, _world.roofs.changes]
	var have := {"fire": 0, "bed": 0, "storage": 0}
	var rooms := {"kitchen": {}, "workshop": {}, "hall": {}, "bedroom": {}}
	var soil := 0
	var box := land(cell)
	for spot: Vector2i in GameState.places:
		if Levels.layer(spot) < 0 or not box.has_point(Levels.flat(spot)):
			continue
		var tile := WorldData.top(GameState.places[spot])
		if tile == _soil():
			soil += 1
		var groups: Array = _groups().get(tile, [])
		if groups.is_empty() or not _world.landmarks.homes.owner_of(spot).is_empty():
			continue
		for group: String in groups:
			if have.has(group):
				have[group] += 1
		var here: Rooms.Look = _world.rooms.look(spot)
		for kind in here.kinds:
			if rooms.has(kind):
				rooms[kind][here.name] = true
	for kind: String in ["kitchen", "workshop", "hall"]:
		have[kind] = rooms[kind].size()
	have["districts"] = int(rooms["bedroom"].size() >= BEDROOMS) + int(soil >= FIELDS) + int(rooms["workshop"].size() >= WORKSHOPS)
	_have[cell] = have
	if GameState.settlements[cell]["rank"] in [CAMP, VILLAGE]:   # settlers want to be safe in a camp too
		_walks[cell] = {"queue": [Levels.flat(cell)] as Array[Vector2i], "seen": {Levels.flat(cell): true}, "at": 0}
	_world.settlers.look(cell)
	_grow(cell)


static var _of_tile := {}

## Tile -> what it counts as. Something of every kind of room, so that each room is looked at.
static func _groups() -> Dictionary:
	if _of_tile.is_empty():
		for pair: Array in [["fire", "fire"], ["bed", "bed"], ["chest", "storage"], ["furnace", "furnace"], ["table", "table"]]:
			for tile: String in Rooms.GROUPS[pair[0]]:
				var id := TileDefs.id_of(tile)
				_of_tile[id] = _of_tile.get(id, []) + [pair[1]]
	return _of_tile


static func _soil() -> int:
	return TileDefs.id_of("TILLED")


## Does the next rank ask for this?
static func wants(cell: Vector2i, need: String) -> bool:
	return needs(cell).any(func(row_: Array) -> bool: return row_[0] == need)


## What the next rank asks for: rows of [need, how many].
static func needs(cell: Vector2i) -> Array:
	var next: int = GameState.settlements[cell]["rank"] + 1
	return rank(next)["needs"] if next <= CITY else []


func have(cell: Vector2i, need: String) -> int:
	match need:
		"settlers": return Settlers.of_town(cell).size()
		"project": return int(GameState.settlements[cell]["projects"])
		"wall": return int(_walled.get(cell, false))
	return int(_have.get(cell, {}).get(need, 0))


func _grow(cell: Vector2i) -> void:
	while GameState.settlements[cell]["rank"] < CITY and needs(cell).all(func(need: Array) -> bool: return have(cell, need[0]) >= int(need[1])):
		raise(cell)
		if wants(cell, "wall") and not _walks.has(cell):
			_looked.erase(cell)   # walk round it at the next look


func raise(cell: Vector2i) -> void:
	var one: Dictionary = GameState.settlements[cell]
	one["rank"] = mini(CITY, one["rank"] + 1)
	changes += 1
	show_border()
	_world.audio.play("chime")
	_world.effects.puff(cell)
	var now := rank(one["rank"])
	(func() -> void: _world.hud.toast("%s is %s now! Your land grew to %d x %d tiles" % [one["name"], now["a"], int(now["reach"]) * 2 + 1, int(now["reach"]) * 2 + 1], 5.0)).call_deferred()


## Goes on along the wall, a part each frame: from the banner to everywhere you could walk.
func _walk(cell: Vector2i) -> void:
	var walk: Dictionary = _walks[cell]
	var queue: Array[Vector2i] = walk["queue"]
	var seen: Dictionary = walk["seen"]
	var box := land(cell)
	for i in STEPS:
		if walk["at"] >= queue.size():
			_walks.erase(cell)
			_set_walled(cell, queue.size() >= WALL_ROOM)
			return
		var here: Vector2i = queue[walk["at"]]
		walk["at"] += 1
		if not box.has_point(here):
			_walks.erase(cell)
			_set_walled(cell, false)
			return
		if _world.map != null and not _world.map.is_loaded(WorldMap.chunk_of(here)):
			_walks.erase(cell)     # too far off to see: it stays as it was
			_looked.erase(cell)
			return
		for step: Vector2i in _world.DIRS4:
			var next := here + step
			if not seen.has(next):
				seen[next] = true
				if not _stops(next):
					queue.append(next)


## Trees and rocks don't make a wall: they are gone after a few hits.
func _stops(cell: Vector2i) -> bool:
	var type: int = _world.get_tile(cell)
	var def := TileDefs.get_def(type)
	if def.get("built", false):
		return not def["walkable"] or TileDefs.is_door(type) or def.get("connects", false)
	return int(def.get("terrain", 1)) == 0 or _world.heights.is_face(cell) or _world.heights.is_cliff(cell)


func _set_walled(cell: Vector2i, now: bool) -> void:
	_walled[cell] = now
	_world.settlers.look_safe(cell)
	_grow(cell)


# --- Being there ------------------------------------------------------------------------------

## Call every frame.
func update(delta: float) -> void:
	if _shown > 0.0 or always:
		_shown -= delta
		queue_redraw()
	if GameState.settlements.is_empty():
		return
	for cell: Vector2i in _walks.keys():
		_walk(cell)
	_near_wait -= delta
	if _near_wait <= 0.0:
		_near_wait = NEAR
		_look_around()
	_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK
		if _inside != NONE and not _walks.has(_inside) and _looked.get(_inside) != [_world.building.changes, _world.roofs.changes]:
			look(_inside)


func _look_around() -> void:
	var here := at(_world.world_to_cell(_world.player.position))
	if here == _inside:
		return
	_inside = here
	if here != NONE:
		_wait = 0.0
		_world.hud.toast("Welcome home to %s" % GameState.settlements[here]["name"], 3.0)
		show_border(3.0)


func show_border(seconds: float = SHOW) -> void:
	_shown = maxf(_shown, seconds)
	queue_redraw()


func _draw() -> void:
	if _world.level < 0 or not (always or _shown > 0.0):
		return
	for cell: Vector2i in GameState.settlements:
		var box := land(cell)
		var a: Vector2 = _world.cell_to_world(box.position) - Vector2(8, 8)
		var b := a + Vector2(box.size * 16)
		var colour := LINES[row(cell)]
		var solid := 0.85 if always else 0.85 * clampf(_shown / 1.5, 0.0, 1.0)
		for line: Array in [[a, Vector2(b.x, a.y)], [Vector2(b.x, a.y), b], [Vector2(a.x, b.y), b], [a, Vector2(a.x, b.y)]]:
			draw_line(line[0] + Vector2(1, 1), line[1] + Vector2(1, 1), Color(0.1, 0.06, 0.12, solid * 0.45), 2.0)
			draw_dashed_line(line[0], line[1], Color(colour, solid), 2.0, DASH)
		for corner: Vector2 in [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]:
			draw_rect(Rect2(corner - Vector2(3, 3), Vector2(6, 6)), Color(0.1, 0.06, 0.12, solid))
			draw_rect(Rect2(corner - Vector2(2, 2), Vector2(4, 4)), Color(colour, solid))


## The borders on a map: only those lines that are in view.
static func draw_on_map(on: CanvasItem, layer: int, point_of: Callable, view: Rect2) -> void:
	if layer < 0:
		return
	for cell: Vector2i in GameState.settlements:
		var box := land(cell)
		var a: Vector2 = (point_of.call(box.position) as Vector2).floor()
		var b: Vector2 = (point_of.call(box.end) as Vector2).floor()
		var part := Rect2(a, b - a).intersection(view)
		if part.size.x <= 0.0 or part.size.y <= 0.0:
			continue
		var colour := LINES[int(GameState.settlements[cell]["colour"])]
		on.draw_rect(part, Color(colour, 0.12))
		for x: float in [a.x, b.x - 1.0]:
			if x >= view.position.x and x < view.end.x:
				on.draw_rect(Rect2(x, part.position.y, 1, part.size.y), colour)
		for y: float in [a.y, b.y - 1.0]:
			if y >= view.position.y and y < view.end.y:
				on.draw_rect(Rect2(part.position.x, y, part.size.x, 1), colour)


# --- Creative mode ----------------------------------------------------------------------------

## A banner beside you with a fire, a bed and a chest. False if there is no room.
func make_camp(around: Vector2i) -> bool:
	var things := {Vector2i(0, -2): PIECE, Vector2i(-2, 0): "campfire", Vector2i(2, 0): "bed", Vector2i(-3, 1): "storage"}
	for step: Vector2i in things:
		if not _world.building.can_place(things[step], around + step):
			return false
	for step: Vector2i in things:
		_world.building.put(things[step], around + step)
	look(around + Vector2i(0, -2))
	return true


## A bed, a chest, a furnace, a fire and a field, without a banner. False if there is no room.
func make_outpost(around: Vector2i) -> bool:
	var things := {Vector2i(-2, -1): "bed", Vector2i(2, -1): "storage", Vector2i(3, -1): "furnace", Vector2i(0, -2): "campfire"}
	for step: Vector2i in things:
		if not _world.building.can_place(things[step], around + step):
			return false
	for step: Vector2i in things:
		_world.building.put(things[step], around + step)
	var slots := ChestSlots.empty()
	ChestSlots.add(slots, "wood", 20, 0)
	GameState.storage[around + Vector2i(2, -1)] = slots
	for x in range(-1, 2):
		if _world.farm.why_not(around + Vector2i(x, 2)) == "":
			_world.farm.till(around + Vector2i(x, 2))
			_world.farm.sow("wheat", around + Vector2i(x, 2))
	return true


## The settlement you are in, otherwise the first one, or NONE.
func mine() -> Vector2i:
	return _inside if _inside != NONE else GameState.settlements.keys()[0] if not GameState.settlements.is_empty() else NONE


func settle_more(many: int, beds: bool = false) -> int:
	var cell := mine()
	if cell == NONE:
		return 0
	_world.settlers.bring(many, cell, beds)
	changes += 1
	look(cell)
	return Settlers.of_town(cell).size()


# --- Saving -----------------------------------------------------------------------------------

## [x, y, level, name, colour, rank, 0 (was the settlers), projects, day] each. The one that is rolled up has no place.
static func to_rows() -> Array:
	var rows := GameState.settlements.keys().map(func(cell: Vector2i) -> Array: return Levels.to_row(cell) + _tail(GameState.settlements[cell]))
	if not GameState.rolled_up.is_empty():
		rows.append([0, 0, Levels.LOWEST] + _tail(GameState.rolled_up))
	return rows


static func _tail(one: Dictionary) -> Array:
	return [one["name"], one["colour"], one.get("rank", 0), 0, one["projects"], one.get("day", 1)]


## Fills GameState. Every banner in the changed tiles gets an entry, also one without a row.
static func from_rows(rows: Array) -> void:
	GameState.settlements = {}
	GameState.rolled_up = {}
	for cell: Vector2i in GameState.places:
		if int(GameState.places[cell][WorldData.OBJECT]) == TileDefs.id_of(TILE):
			GameState.settlements[cell] = fresh(GameState.day)
	for line: Array in rows:
		var one := {"name": String(line[3]).left(NAME_MAX), "colour": clampi(int(line[4]), 0, LINES.size() - 1), "rank": clampi(int(line[5]), 0, CITY),
			"projects": maxi(0, int(line[7])), "day": int(line[8])}
		var cell := Levels.from_row(line)
		if GameState.settlements.has(cell):
			GameState.settlements[cell] = one
		elif int(line[2]) == Levels.LOWEST:
			GameState.rolled_up = {"name": one["name"], "colour": one["colour"], "projects": one["projects"]}
