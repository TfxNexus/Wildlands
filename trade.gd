class_name Trade
extends Node
## Trade routes (3.0, D-143). A town sends a cart, or a boat from its landing, to another settlement
## of yours or to a village you found. Between your own places it carries what you chose both ways;
## in a village your goods are swapped for theirs by what they are worth. All of it is worked out
## from what is saved, so it goes on while you are far away or asleep. Close by you see the carrier
## with the mule, or the boat (carrier.gd, cargo_boat.gd). The way itself: trade_ways.gd. Numbers
## and what villages sell: data/trade.json. The page: trade_page.gd.
##
## GameState.routes: {"id", "from" (banner), "to" (banner, or the spot of a village), "by" ("road",
## "boat"), "out", "back" (item ids), "path" (every fourth tile), "time" (seconds one way), "road"
## (how much of it is road), "leg", "left" (seconds of that leg), "cargo" ({id: [many, how good]}),
## "credit" (what a village still owes you), "trips", "last" (what it brought), "why" (it waits)}.

const NONE := Settlement.NONE
const HOME := 0                 # loading and unloading at your town
const OUT := 1
const THERE := 2
const BACK := 3
const RETRY := 6.0              # seconds until it looks again when something is missing
const LOOK := 0.8               # seconds between two looks for carriers to show
const SEEN := 44                # tiles: this close you see them
const TILES := {"road": "TRADING_POST", "boat": "BOAT_LANDING"}
const LINES: Array[Color] = [Color("ffe07a"), Color("8cd8ff"), Color("ffb08a"), Color("b4f090"), Color("e0b4ff"), Color("ffffff")]
const ICONS := {"road": "carrier", "boat": "cargo boat"}
const MOST_ROWS := 40           # in a save

static var _data := {}
static var _sheet: Texture2D

var ways: TradeWays
var show_people := true         # for the tests

var _world: Node2D
var _shown := {}                # id of a route -> the Person of it who is near
var _look := 0.0


func _init(world: Node2D) -> void:
	_world = world
	ways = TradeWays.new(world)
	_world.tile_changed.connect(_on_tile_changed)


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/trade.json"))
	return _data


# --- Where one can trade ---------------------------------------------------------------------------

## How many routes a settlement may have.
static func room(town: Vector2i) -> int:
	return int(data()["routes"][GameState.settlements[town]["rank"]]) + int(Works.gift(town, "harbour", "routes", 0.0))


static func routes_of(town: Vector2i) -> Array:
	return GameState.routes.filter(func(route: Dictionary) -> bool: return route["from"] == town)


static func is_own(place: Vector2i) -> bool:
	return GameState.settlements.has(place)


static func name_of(place: Vector2i) -> String:
	if is_own(place):
		return GameState.settlements[place]["name"]
	return Discoveries.title(GameState.found[place]) if GameState.found.has(place) else "a village"


static func is_place(place: Vector2i) -> bool:
	return is_own(place) or GameState.found.get(place, {}).get("type", "") == "village"


## Every place a town could trade with, the nearest first.
static func places_for(town: Vector2i) -> Array:
	var here := Levels.flat(town)
	var out := GameState.settlements.keys().filter(func(place: Vector2i) -> bool: return place != town)
	out += GameState.found.keys().filter(func(place: Vector2i) -> bool: return GameState.found[place]["type"] == "village")
	out = out.filter(func(place: Vector2i) -> bool: return (Levels.flat(place) - here).length() <= float(data()["far"]))
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (Levels.flat(a) - here).length_squared() < (Levels.flat(b) - here).length_squared())
	return out


## The trading post or landing on the land of a settlement, or NONE.
static func stand(town: Vector2i, by: String) -> Vector2i:
	if by == "boat" and Works.has(town, "harbour"):
		return Works.find(town, "harbour")
	var land := Settlement.land(town)
	var tile := TileDefs.id_of(TILES[by])
	for cell: Vector2i in GameState.places:
		if int(GameState.places[cell][WorldData.OBJECT]) == tile and Levels.of(cell) == 0 and land.has_point(cell):
			return cell
	return NONE


## What is missing for a route, in words, or "". The way itself is not looked at.
func problem(from: Vector2i, to: Vector2i, by: String) -> String:
	if not is_own(from) or not is_place(to):
		return "That place is gone"
	if stand(from, by) == NONE:
		return "%s needs a trading post" % name_of(from) if by == "road" else "%s needs a boat landing by the water" % name_of(from)
	if is_own(to):
		if by == "boat" and stand(to, by) == NONE:
			return "%s needs a boat landing too" % name_of(to)
		if _world.settlers.town_of(to)["stores"].is_empty():
			return "%s has no chest yet" % name_of(to)
	return ""


## The way there. Call it again until its state isn't "" any more.
func way(from: Vector2i, to: Vector2i, by: String) -> TradeWays.Way:
	var end := Levels.flat(to)
	if is_own(to):
		var there := stand(to, by)
		if there != NONE:
			end = there
	return ways.ask(stand(from, by), end, by, by == "boat" and not is_own(to))


## "It belongs beside the water", for building.gd.
func landing_problem(cell: Vector2i) -> String:
	for step: Vector2i in _world.DIRS4:
		if _world.get_tile(cell + step) == _world.T.WATER:
			return ""
	return "It belongs beside the water"


# --- Goods ------------------------------------------------------------------------------------------

## What something is worth in a village; 0 if nobody there wants it.
static func worth(id: String) -> int:
	var known := Favors.worth(id)
	return known if known > 0 else int(id.ends_with("_log"))


## What a village has to sell.
static func goods(place: Vector2i) -> Array:
	var sells: Dictionary = data()["sells"]
	var out: Array = sells.get(GameState.found[place]["land"], sells["grassland"]).duplicate()
	for id: String in sells[""]:
		if not id in out:
			out.append(id)
	return out


## The kind of goods a village pays more for (store_rules.gd).
static func loves(place: Vector2i) -> String:
	var all: Array = data()["loves"]
	return all[posmod(place.x * 7 + place.y * 13, all.size())]


## What a village gives for one of yours, and asks for one of theirs.
static func pays(place: Vector2i, id: String) -> float:
	return worth(id) * (float(data()["loved"]) if StoreRules.kind_of(id) == loves(place) else 1.0)


## With a market of your own they come to you, and ask nothing extra.
static func asks(id: String, town: Vector2i) -> float:
	return worth(id) * (1.0 if Works.has(town, "market") else float(data()["dear"]))


## Can a cart take it at all? Not what you hold or wear, and nothing you locked.
static func fits(id: String, place: Vector2i) -> bool:
	return ChestSlots.stack_limit(id) > 1 and not StoreRules.is_kept(id) and (is_own(place) or worth(id) > 0)


static func carries(route: Dictionary) -> int:
	return room_on(route["from"], route["by"])


static func room_on(town: Vector2i, by: String) -> int:
	return int(data()["carry"][by]) * int(Works.gift(town, "harbour", "carry", 1.0) if by == "boat" else 1.0)


## Seconds one way. A lighthouse helps boats along.
static func lasts(route: Dictionary) -> float:
	return float(route["time"]) / (Works.gift(route["from"], "lighthouse", "boats", 1.0) if route["by"] == "boat" else 1.0)


# --- Setting one up ----------------------------------------------------------------------------------

## A new route with a way that was found. It begins to load at once.
func begin(from: Vector2i, to: Vector2i, by: String, found: TradeWays.Way, out: Array, back: Array) -> Dictionary:
	var id := 1
	for route: Dictionary in GameState.routes:
		id = maxi(id, int(route["id"]) + 1)
	var made := {"id": id, "from": from, "to": to, "by": by, "out": out.duplicate(), "back": back.duplicate(), "path": found.path.duplicate(), "time": found.time, "road": found.road,
		"leg": HOME, "left": float(data()["load"]), "cargo": {}, "credit": 0.0, "trips": 0, "last": "", "why": ""}
	GameState.routes.append(made)
	return made


## Ends a route. What the cart still has goes into your chests, the rest lies by the banner.
func end(route: Dictionary) -> void:
	_unload(route, route["from"])
	for id: String in route["cargo"]:
		_world.drops.spawn(id, route["cargo"][id][0], route["cargo"][id][1], _world.cell_to_world(route["from"]) + Vector2(0, 20))
	GameState.routes.erase(route)


func _on_tile_changed(cell: Vector2i, _old: int, _new: int) -> void:
	if GameState.routes.is_empty() or GameState.places.is_empty():
		return
	# settlement.gd hears of its banner first
	for route: Dictionary in GameState.routes.duplicate():
		if (route["from"] == cell or route["to"] == cell) and not is_place(cell):
			if route["from"] == cell:
				for id: String in route["cargo"]:
					_world.drops.spawn(id, route["cargo"][id][0], route["cargo"][id][1], _world.cell_to_world(cell) + Vector2(0, 20))
				GameState.routes.erase(route)
			else:
				end(route)


# --- Time ----------------------------------------------------------------------------------------------

## `seconds` go by for every route, wherever you are. It can be a whole night.
func advance(seconds: float) -> void:
	for route: Dictionary in GameState.routes.duplicate():
		var left := seconds
		while left > 0.0:
			var step := minf(left, float(route["left"]))
			route["left"] -= step
			left -= step
			if route["left"] <= 0.0:
				_next_leg(route)


func _next_leg(route: Dictionary) -> void:
	match int(route["leg"]):
		HOME:
			_set_out(route)
		OUT:
			_arrive(route)
			route["leg"] = THERE
			route["left"] = float(data()["load"])
		THERE:
			_load_back(route)
			route["leg"] = BACK
			route["left"] = lasts(route)
		BACK:
			route["trips"] = int(route["trips"]) + 1
			route["last"] = words(route["cargo"])
			route["leg"] = HOME
			route["left"] = float(data()["load"])
			_unload(route, route["from"])
			if route["last"] != "" and Settlement.at(_world.world_to_cell(_world.player.position)) == route["from"]:
				_world.hud.toast("The %s from %s is here with %s" % ["cart" if route["by"] == "road" else "boat", name_of(route["to"]), route["last"]], 4.0)


func _set_out(route: Dictionary) -> void:
	route["left"] = RETRY
	route["why"] = problem(route["from"], route["to"], route["by"])
	if route["why"] != "":
		return
	_unload(route, route["from"])
	if not route["cargo"].is_empty():
		route["why"] = _world.settlers.why_full(route["from"], route["cargo"].keys()[0])
		return
	_better_way(route)
	if is_own(route["to"]):
		for id: String in route["out"]:
			_load(route, route["from"], id, carries(route))
		if route["cargo"].is_empty() and not route["back"].any(func(id: String) -> bool: return int(_world.settlers.stock(route["to"]).get(id, 0)) > 1):
			route["why"] = "Nothing to carry: the chests have none of it, or just one"
			return
	elif not _load_for_sale(route):
		route["why"] = "Nothing to sell: the chests have too little of it" if not route["out"].is_empty() else "Choose what to sell"
		return
	route["leg"] = OUT
	route["left"] = lasts(route)


## A road was built since: the next trip takes it. The old way stays if it is as good.
func _better_way(route: Dictionary) -> void:
	var found := way(route["from"], route["to"], route["by"])
	if found.state == "found" and found.time < float(route["time"]) - 0.5:
		route["path"] = found.path.duplicate()
		route["time"] = found.time
		route["road"] = found.road


## Takes goods out of the chests of a settlement, at most half of what is there.
func _load(route: Dictionary, town: Vector2i, id: String, most: int) -> int:
	if StoreRules.is_kept(id):
		return 0
	var amount := mini(most, int(_world.settlers.stock(town).get(id, 0)) / 2)
	var got := 0
	for cell: Vector2i in _world.settlers.open_chests(town):
		if got < amount and GameState.storage.has(cell):
			var took: Array = _world.settlers.take_from(cell, id, amount - got)
			got += int(took[0])
			if took[0] > 0:
				_put_in(route, id, took[0], took[1])
	return got


static func _put_in(route: Dictionary, id: String, many: int, quality: int) -> void:
	var there: Array = route["cargo"].get(id, [0, quality])
	route["cargo"][id] = [int(there[0]) + many, mini(int(there[1]), quality)]


## Just as much as pays for what you want from them. False if that is nothing.
func _load_for_sale(route: Dictionary) -> bool:
	var needs := -float(route["credit"])
	for id: String in route["back"]:
		needs += asks(id, route["from"]) * carries(route)
	var gives := float(route["credit"])
	for id: String in route["out"]:
		if needs <= 0.0:
			break
		var price := pays(route["to"], id)
		if price > 0.0:
			var got := _load(route, route["from"], id, mini(carries(route), ceili(needs / price)))
			needs -= got * price
			gives += got * price
	return not route["back"].is_empty() and route["back"].any(func(id: String) -> bool: return asks(id, route["from"]) <= gives)


func _unload(route: Dictionary, town: Vector2i) -> void:
	for id: String in route["cargo"].keys():
		var row: Array = route["cargo"][id]
		row[0] = int(row[0]) - _world.settlers.store(town, id, int(row[0]), int(row[1]))
		if row[0] <= 0:
			route["cargo"].erase(id)


func _arrive(route: Dictionary) -> void:
	if is_own(route["to"]):
		_unload(route, route["to"])
		return
	for id: String in route["cargo"]:
		route["credit"] += pays(route["to"], id) * int(route["cargo"][id][0])
	route["cargo"].clear()


func _load_back(route: Dictionary) -> void:
	if is_own(route["to"]):
		for id: String in route["back"]:
			_load(route, route["to"], id, carries(route))
		return
	var kinds: int = route["back"].size()
	for turn in 2:   # what one kind leaves over goes to the others
		for i in kinds:
			var id: String = route["back"][i]
			var room_left := carries(route) - int(route["cargo"].get(id, [0])[0])
			var many := mini(room_left, int(float(route["credit"]) / (kinds - i if turn == 0 else 1) / asks(id, route["from"]) + 0.001))
			if many > 0:
				route["credit"] = maxf(0.0, float(route["credit"]) - many * asks(id, route["from"]))
				_put_in(route, id, many, 0)


## "20 wood, 12 coal", or "".
static func words(cargo: Dictionary) -> String:
	return ", ".join(cargo.keys().map(func(id: String) -> String: return "%d %s" % [int(cargo[id][0]), ItemDefs.display_name(id).to_lower()]))


## What a route is doing, for the page.
static func status(route: Dictionary) -> String:
	if route["why"] != "" and int(route["leg"]) == HOME:
		return route["why"]
	var left := short_time(float(route["left"]))
	match int(route["leg"]):
		HOME: return "Loading, sets out in %s" % left
		OUT: return "On the way there, %s left" % left
		THERE: return "Unloading in %s" % name_of(route["to"])
	return "On the way home, %s left" % left


## "40 s", "2 min".
static func short_time(seconds: float) -> String:
	return "%d s" % ceili(seconds) if seconds < 90.0 else "%.1f min" % (seconds / 60.0)


# --- Where it is ------------------------------------------------------------------------------------------

## The tile it is on now, or will be `lead` seconds later. Any fraction of a tile.
static func where(route: Dictionary, lead: float = 0.0) -> Vector2:
	var path: Array = route["path"]
	var done := 0.0
	match int(route["leg"]):
		OUT: done = 1.0 - maxf(0.0, float(route["left"]) - lead) / lasts(route)
		THERE: done = 1.0
		BACK: done = maxf(0.0, float(route["left"]) - lead) / lasts(route)
	var at := clampf(done, 0.0, 1.0) * (path.size() - 1)
	var i := mini(int(at), path.size() - 1)
	return Vector2(path[i]).lerp(Vector2(path[mini(i + 1, path.size() - 1)]), at - i)


static func by_id(id: int) -> Dictionary:
	for route: Dictionary in GameState.routes:
		if int(route["id"]) == id:
			return route
	return {}


## What the carrier says when you stop them.
static func greeting(route: Dictionary) -> String:
	var load_of := words(route["cargo"])
	var town: String = name_of(route["from"])
	var goes: String = town if int(route["leg"]) == BACK else name_of(route["to"])
	if load_of == "":
		return "{name}, on the way to %s for %s. Nothing on board yet." % [goes, town]
	return "{name}, on the way to %s for %s. I have %s with me." % [goes, town, load_of]


func _process(delta: float) -> void:
	ways.update()
	_look -= delta
	if _look > 0.0:
		return
	_look = LOOK
	for id: int in _shown.keys():
		if not is_instance_valid(_shown[id]):
			_shown.erase(id)
	if not show_people or _world.map == null or _world.level < 0 or not _world.people.enabled:
		return
	var here := Vector2(Levels.flat(_world.world_to_cell(_world.player.position)))
	for route: Dictionary in GameState.routes:
		var away := (where(route) - here).abs()
		if maxf(away.x, away.y) <= SEEN and not _shown.has(int(route["id"])):
			_show(route)


## Brings the carrier of a route into view from outside of it.
func _show(route: Dictionary) -> void:
	var kind: String = ICONS[route["by"]]
	if not _world.wayfarers.dressed(kind):
		return
	var goal := Vector2i(where(route).round())
	for i in 24:
		var cell := goal + Vector2i(randi_range(-i, i), randi_range(-i, i))
		if not _world.wayfarers.hidden(_world.cell_to_world(cell)) or not (Traveller.is_way(_world, cell) if route["by"] == "road" else Boatman.fits(_world, cell)):
			if i < 23:
				continue
			cell = _start_outside(goal, route["by"])   # it is right in front of you: they come from beyond the view
			if cell == NONE:
				return
		_shown[int(route["id"])] = _world.wayfarers.carry(kind, cell, int(route["id"]))
		return


func _start_outside(goal: Vector2i, by: String) -> Vector2i:
	for i in 30:
		var cell: Vector2i = _world.open_air(ViewZoom.outside(ViewZoom.centre_of(_world)))
		if (Traveller.is_way(_world, cell) if by == "road" else Boatman.fits(_world, cell)) and Vector2(cell - goal).length() < SEEN * 1.5:
			return cell
	return NONE


## The picture of a route on a map: dots along its way, and where it is now.
static func draw_on_map(on: CanvasItem, layer: int, point_of: Callable, view: Rect2) -> void:
	if layer != 0:
		return
	if _sheet == null:
		_sheet = load(Discoveries.SHEET)
	for route: Dictionary in GameState.routes:
		var colour := LINES[int(route["id"]) % LINES.size()]
		var last := Vector2(-1000, -1000)
		for cell: Vector2i in route["path"]:
			var at: Vector2 = (point_of.call(cell) as Vector2).floor()
			if at.distance_to(last) < 5.0:
				continue
			last = at
			if view.has_point(at):
				on.draw_rect(Rect2(at - Vector2(1, 1), Vector2(3, 3)), Color("1a1020"))
				on.draw_rect(Rect2(at, Vector2(1, 1)), colour)
	for route: Dictionary in GameState.routes:
		var spot := where(route)
		var at: Vector2 = (point_of.call(Vector2i(spot.round())) as Vector2).floor()
		if view.grow(-4).has_point(at):
			on.draw_texture_rect_region(_sheet, Rect2(at - Vector2(5, 5), Vector2(11, 11)), Discoveries.region_of(ICONS[route["by"]]))


# --- Your hands ---------------------------------------------------------------------------------------------

## Right click or the use key on a trading post or landing: the page about trade.
func use(cell: Vector2i) -> bool:
	if _world.player.boating or not TileDefs.get_def(_world.get_tile(cell)).has("trade"):
		return false
	var town := Settlement.at(cell)
	if town == NONE:
		_world.hud.toast("It has to stand on the land of a settlement", 3.0)
	else:
		_world.settlement_menu.open(town, SettlementMenu.TRADE, cell)
	return true


# --- Creative mode -------------------------------------------------------------------------------------------

## A trading post beside you, goods to sell and the nearest village on the map. Says what it did.
func make(around: Vector2i) -> String:
	var town := Settlement.at(around)
	if town == NONE:
		return "Go to your settlement first (\"A camp around you\")"
	while GameState.settlements[town]["rank"] < Settlement.TOWN:
		_world.settlement.raise(town)
	var stands := 0
	for id: String in ["trading_post", "boat_landing"]:
		if stand(town, TileDefs.get_def(TileDefs.id_of(Building.PIECES[id]))["trade"]) != NONE:
			stands += 1
			continue
		for far in range(2, 14 if id == "boat_landing" else 6):
			var spots: Array = []
			for x in range(-far, far + 1):
				for y in range(-far, far + 1):
					if maxi(absi(x), absi(y)) == far and Settlement.at(around + Vector2i(x, y)) == town and _world.building.can_place(id, around + Vector2i(x, y)):
						spots.append(around + Vector2i(x, y))
			if not spots.is_empty():
				_world.building.put(id, spots[0])
				stands += 1
				break
	for pair: Array in [["wood", 60], ["stone", 60], ["bread", 40], ["iron_ingot", 20]]:
		_world.settlers.store(town, pair[0], pair[1])
	var close := places_for(town)
	if close.is_empty():
		for found: Dictionary in _world.landmarks.villages.near(Levels.flat(town), 1, 2):
			var box: Rect2i = found["box"]
			var spot: Vector2i = found["middle"]
			for site: Dictionary in _world.landmarks.sites:
				if site["type"] == "village" and box.has_point(site["cell"]):
					spot = site["cell"]
			GameState.found[spot] = {"type": "village", "name": found["name"], "day": _world.clock.day, "been": false, "land": found.get("biome", "grassland")}
	close = places_for(town)
	return ("Right click the %s. You can trade with %s" % ["trading post" if stands > 0 else "banner", name_of(close[0])]) if not close.is_empty() else "No village near enough. Walk about to find one"


## Every route goes on to its next stop. Returns how many.
func hurry() -> int:
	for route: Dictionary in GameState.routes:
		route["left"] = 0.01
	advance(0.02)
	return GameState.routes.size()


# --- Saving ----------------------------------------------------------------------------------------------------

static func to_rows() -> Array:
	return GameState.routes.map(func(route: Dictionary) -> Dictionary:
		var row := route.duplicate(true)
		row["from"] = Levels.to_row(route["from"])
		row["to"] = Levels.to_row(route["to"])
		row["path"] = []
		for cell: Vector2i in route["path"]:
			row["path"].append_array([cell.x, cell.y])
		return row)


## After the settlements and found places. A route to a place that isn't there is left out.
static func from_rows(rows: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in rows.slice(0, MOST_ROWS):
		var from := Levels.from_row(row["from"])
		var to := Levels.from_row(row["to"])
		var path: Array[Vector2i] = []
		for i in range(0, row["path"].size() - 1, 2):
			path.append(Vector2i(int(row["path"][i]), int(row["path"][i + 1])))
		if not GameState.settlements.has(from) or not is_place(to) or path.is_empty() or not TILES.has(row["by"]):
			continue
		var cargo := {}
		for id: String in row["cargo"]:
			if ItemDefs.has_item(id):
				cargo[id] = [maxi(1, int(row["cargo"][id][0])), clampi(int(row["cargo"][id][1]), 0, 2)]
		var known := func(id: String) -> bool: return ItemDefs.has_item(id)
		out.append({"id": int(row["id"]), "from": from, "to": to, "by": String(row["by"]), "out": row["out"].filter(known), "back": row["back"].filter(known), "path": path,
			"time": maxf(8.0, float(row["time"])), "road": clampf(float(row["road"]), 0.0, 1.0), "leg": clampi(int(row["leg"]), HOME, BACK), "left": maxf(0.0, float(row["left"])),
			"cargo": cargo, "credit": maxf(0.0, float(row["credit"])), "trips": maxi(0, int(row["trips"])), "last": String(row["last"]).left(120), "why": String(row["why"]).left(120)})
	return out
