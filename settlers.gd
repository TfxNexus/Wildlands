class_name Settlers
extends RefCounted
## People who live on your land (3.0, D-139). Someone who likes you moves in if there is a camp, a
## free bed and room. They eat from your chests once a day and work at a job; what they make goes
## into chests, what they need comes out of them. Jobs and words: data/jobs.json.
##
## GameState.folk has an entry per settler, by the area of the home they came from (as in
## GameState.people, so they still know you). All work is done on what is saved: fields, chests and
## places. So it goes on the same way while you are far away or asleep. settler.gd is the picture.

const PATH := "res://data/jobs.json"
const NONE := Settlement.NONE
const HEARTS := 3              # before they come
const TICK := 1.0              # seconds
const STRIDE := 10.0           # a night goes by in steps of this many seconds
const TALENT := 1.5
const LACKING := {"bed": 0.5, "food": 0.5, "safe": 0.75}   # how fast they work without it
const HELP := 0.15             # that a hauler gives everyone else
const HELP_MOST := 0.45
const SOMEWHERE := 900000      # areas from here on belong to people who never had a home
const MOVING := 25             # that many are out at once, the nearest

static var _data := {}
static var _defs := {}         # person and job -> how they are now

var homes := {}                # area -> the home of a settler, as homes.gd makes them
var changes := 0
var jobs: Jobs

var _world: Node2D
var _towns := {}               # banner -> what there is to work at, from _scan()
var _maps := {}                # banner -> Lie
var _next: Lie                 # the one that is being drawn
var _wait := 0.0
var _day := 0
var _mood := 3                  # creative mode
var _turn := 0                  # whose bed is looked at next


## Where one can walk on the land of a settlement, and what grows and lies there.
class Lie:
	var town := Settlement.NONE
	var of := []                     # the map it was made from
	var grid := AStarGrid2D.new()
	var at := 0
	var trees: Array[Vector2i] = []
	var rocks: Array[Vector2i] = []
	var shore: Array[Vector2i] = []
	var made := 0                    # msec


func _init(world: Node2D) -> void:
	_world = world
	_world.tile_changed.connect(_on_tile_changed)
	jobs = Jobs.new(world, self)


## A chest that is gone is for nothing any more.
func _on_tile_changed(cell: Vector2i, _old: int, new: int) -> void:
	if GameState.store_rules.has(cell) and not "chest" in _groups().get(new, []):
		GameState.store_rules.erase(cell)


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


static func job(id: String) -> Dictionary:
	for one: Dictionary in data()["jobs"]:
		if one["id"] == id:
			return one
	return {}


## Everyone who belongs to a settlement, also those still on their way.
static func of_town(town: Vector2i) -> Array:
	return GameState.folk.keys().filter(func(key: Vector2i) -> bool: return GameState.folk[key]["town"] == town)


static func room(town: Vector2i) -> int:
	return int(data()["room"][GameState.settlements[town]["rank"]]) + int(Works.gift(town, "great_hall", "room", 0.0))


static func is_good_at(one: Dictionary, id: String) -> bool:
	return one["person"] in job(id)["good"]


## Someone's entry in people.json with their job in it: work, day and clothes.
static func def_of(one: Dictionary) -> Dictionary:
	var key: String = one["person"] + "/" + one["job"]
	if not _defs.has(key):
		var def: Dictionary = Homes.person(one["person"]).duplicate()
		var work := job(one["job"])
		var watch := Homes.person("guard")
		def["work"] = {"pose": work["pose"], "hold": work.get("hold", ""), "seconds": 8 if one["job"] != "fish" else 20}
		def.erase("day")
		def.erase("wears")
		if one["job"] == "guard":
			def["day"] = watch["day"]
			def["wears"] = watch["wears"]
		_defs[key] = def
	return _defs[key]


# --- Moving in and out --------------------------------------------------------------------------

## What it takes for someone to move here: rows of [is it so, words].
func asks(one: Person, town: Vector2i) -> Array:
	var out := [[_world.favors.hearts(one) >= HEARTS, "You are friends: %d of %d hearts" % [mini(_world.favors.hearts(one), HEARTS), HEARTS]]]
	if town == NONE or GameState.settlements[town]["rank"] < Settlement.CAMP:
		out.append([false, "A camp of your own: a settlement banner, a fire and a bed"])
		return out
	look(town)
	var beds := free_beds(town).size()
	out.append([beds > 0, "A bed for them on your land" + (": %d free" % beds if beds > 0 else ". Build one more")])
	var many := of_town(town).size()
	out.append([many < room(town), "Room in your %s: %d of %d live here" % [Settlement.rank(GameState.settlements[town]["rank"])["name"].to_lower(), many, room(town)]])
	return out


## Can this one be asked at all? Traders of a market and travellers can't.
func can_ask(one: Person) -> bool:
	return not one.packing and not one.home.get("settler", false) and one.known_as == "" and (one.home.is_empty() or one.home.has("bed")) and not GameState.folk.has(one.home.get("area", NONE))


## They pack and are there the next morning; at once in creative mode. False if they won't.
func invite(one: Person, town: Vector2i) -> bool:
	if not can_ask(one) or not asks(one, town).all(func(row: Array) -> bool: return row[0]):
		return false
	if one.following:
		_world.favors.decline(one)
	var key: Vector2i = one.home.get("area", _new_key())
	if one.home.is_empty():
		GameState.people[key] = _world.favors.notes(one)
		GameState.people[key]["request"] = {}
	_enter(key, one.def["id"], one.called, one.looks, town)
	if GameState.creative:
		one.queue_free()
		_arrive(key)
	else:
		GameState.folk[key]["comes"] = _world.clock.day + 1
		one.leave()
	return true


static func _new_key() -> Vector2i:
	var n := 0
	while GameState.folk.has(Vector2i(SOMEWHERE + n, SOMEWHERE)):
		n += 1
	return Vector2i(SOMEWHERE + n, SOMEWHERE)


func _enter(key: Vector2i, person: String, called: String, looks: Dictionary, town: Vector2i) -> void:
	GameState.folk[key] = {"person": person, "name": called, "look": looks, "town": town, "bed": NONE, "job": data()["best"][person],
		"food": DayNight.DAY_SECONDS * 0.6, "work": 0.0, "comes": 0, "safe": false,
		"mood": float(Moods.data()["start"]), "wish": Moods.wish_for(key, person), "liked": false, "meal": false, "leaves": 0}
	if not GameState.people.has(key):
		GameState.people[key] = Favors.blank()
	changes += 1


func _arrive(key: Vector2i) -> void:
	var one: Dictionary = GameState.folk[key]
	one["comes"] = 0
	_world.people.forget(key)
	_world.settlement.look(one["town"])
	_world.audio.play("chime")
	_world.hud.toast("%s has moved to %s and works as a %s" % [one["name"], GameState.settlements[one["town"]]["name"], String(job(one["job"])["name"]).to_lower()]
		if one["job"] != "rest" else "%s has moved in" % one["name"], 4.5)


## Someone goes back to where they came from. They still know you.
func send_home(key: Vector2i, words: String = "%s packs and goes") -> void:
	_world.hud.toast(words % GameState.folk[key]["name"], 3.0 if GameState.folk[key]["leaves"] == 0 else 5.0)
	GameState.folk.erase(key)
	if homes.has(key):
		homes[key]["gone"] = true
		homes.erase(key)
	if key.x >= SOMEWHERE:
		GameState.people.erase(key)
	changes += 1
	_world.people.forget(key)


## Why someone can't move to another settlement of yours, or "".
func move_problem(key: Vector2i, town: Vector2i) -> String:
	var called: String = GameState.settlements[town]["name"]
	if GameState.settlements[town]["rank"] < Settlement.CAMP:
		return "%s needs a fire and a bed first" % called
	if of_town(town).size() >= room(town):
		return "%s is full: %d live there" % [called, of_town(town).size()]
	_scan(town)
	return "" if not free_beds(town).is_empty() else "%s has no free bed" % called


## They pack and are in the other settlement tomorrow; at once in creative mode.
func move_to(key: Vector2i, town: Vector2i) -> void:
	var one: Dictionary = GameState.folk[key]
	one["town"] = town
	one["bed"] = NONE
	one["work"] = 0.0
	one.erase("why")
	if homes.has(key):
		homes[key]["gone"] = true
		homes.erase(key)
	_world.people.forget(key)
	changes += 1
	if GameState.creative:
		_arrive(key)
	else:
		one["comes"] = _world.clock.day + 1


func give_job(key: Vector2i, id: String) -> void:
	var one: Dictionary = GameState.folk[key]
	if one["job"] == id:
		return
	one["job"] = id
	one["work"] = 0.0
	one.erase("why")
	changes += 1
	if homes.has(key):
		look_safe(one["town"])
		_world.people.change(key)


# --- What there is for them -----------------------------------------------------------------------

## Takes stock of the land of a banner and gives everyone a bed.
func look(town: Vector2i) -> void:
	_scan(town)
	var free := free_beds(town)
	for key: Vector2i in of_town(town):
		var one: Dictionary = GameState.folk[key]
		if one["comes"] > 0:
			continue
		var had: Vector2i = one["bed"]
		if not had in _towns[town]["beds"] or had == GameState.bed:
			one["bed"] = NONE
		if one["bed"] == NONE and not free.is_empty():
			one["bed"] = free.pop_front()
		if one["bed"] != had or not homes.has(key):
			_house(key)
			if had != one["bed"]:
				_world.people.forget(key)
	look_safe(town)


func _scan(town: Vector2i) -> void:
	var out := {"beds": [], "stores": [], "fires": [], "furnaces": [], "mine": false}
	var lists := {"bed": "beds", "chest": "stores", "fire": "fires", "furnace": "furnaces"}
	var box := Settlement.land(town)
	var shaft := TileDefs.id_of("MINE_SHAFT")
	for cell: Vector2i in GameState.places:
		if Levels.layer(cell) < 0 or not box.has_point(Levels.flat(cell)):
			continue
		var tile := WorldData.top(GameState.places[cell])
		out["mine"] = out["mine"] or tile == shaft
		for group: String in _groups().get(tile, []):
			if (group == "chest" or Levels.of(cell) == 0) and _world.landmarks.homes.owner_of(cell).is_empty():
				out[lists[group]].append(cell)
	_towns[town] = out


static var _of_tile := {}

static func _groups() -> Dictionary:
	if _of_tile.is_empty():
		for group: String in ["bed", "chest", "fire", "furnace"]:
			for tile: String in Rooms.GROUPS[group]:
				if not TileDefs.get_def(TileDefs.id_of(tile)).has("cart"):
					_of_tile[TileDefs.id_of(tile)] = _of_tile.get(TileDefs.id_of(tile), []) + [group]
	return _of_tile


func town_of(town: Vector2i) -> Dictionary:
	if not _towns.has(town):
		_scan(town)
	return _towns[town]


## Beds that are neither yours nor anyone's, also not promised to someone on their way.
func free_beds(town: Vector2i) -> Array:
	var taken := {GameState.bed: true}
	var coming := 0
	for key: Vector2i in of_town(town):
		taken[GameState.folk[key]["bed"]] = true
		coming += int(GameState.folk[key]["comes"] > 0)
	var free: Array = town_of(town)["beds"].filter(func(cell: Vector2i) -> bool: return not taken.has(cell))
	return free.slice(0, maxi(0, free.size() - coming))


## Whose bed is it? "" if it is free.
func sleeper(bed: Vector2i) -> String:
	for one: Dictionary in GameState.folk.values():
		if one["bed"] == bed:
			return one["name"]
	return ""


## Far away nothing changes, so it is only looked at where the map is loaded.
func look_safe(town: Vector2i) -> void:
	var walled: bool = GameState.settlements[town]["rank"] >= Settlement.TOWN or _world.settlement.have(town, "wall") > 0 or of_town(town).any(func(key: Vector2i) -> bool: return GameState.folk[key]["job"] == "guard" and GameState.folk[key]["comes"] == 0)
	for key: Vector2i in of_town(town):
		var one: Dictionary = GameState.folk[key]
		one["liked"] = Moods.has_wish(one)
		if walled:
			one["safe"] = true
		elif one["bed"] == NONE:
			one["safe"] = false
		elif _world._grid.has(one["bed"]):
			one["safe"] = not _world.building.room(one["bed"]).is_empty()


## What someone lacks, the worst first: "bed", "food", "safe".
static func lacks(one: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if one["bed"] == NONE:
		out.append("bed")
	if one["food"] <= 0.0:
		out.append("food")
	if not one["safe"]:
		out.append("safe")
	return out


## What they say about it, or "".
static func words_of(one: Dictionary, turn: int) -> String:
	var short := lacks(one)
	var say: Dictionary = data()["say"]
	if one["leaves"] > 0:
		say = Moods.data()["say"]
		return say["leave"][turn % say["leave"].size()]
	if not short.is_empty():
		return say[short[0]][turn % say[short[0]].size()]
	if one.get("why", "") != "":
		return String(say["why"]).format({"why": one["why"]})
	if not one["liked"] and turn % 2 == 0:
		return Moods.wish(one["wish"])["say"]
	say = Moods.data()["say"]
	return say["happy"][turn / 2 % say["happy"].size()] if Moods.is_happy(one) and turn % 2 == 1 else ""


# --- Chests -----------------------------------------------------------------------------------------

## Everything in the chests of a settlement: {item id: how many}.
func everything(town: Vector2i) -> Dictionary:
	var out := {}
	for cell: Vector2i in town_of(town)["stores"]:
		_add_up(cell, out)
	return out


## What settlers may use of it: nothing out of your own chests, nothing you locked (store_rules.gd).
func stock(town: Vector2i) -> Dictionary:
	var out := {}
	for cell: Vector2i in open_chests(town):
		_add_up(cell, out)
	for id: String in GameState.kept_items:
		out.erase(id)
	return out


static func _add_up(cell: Vector2i, out: Dictionary) -> void:
	var here := ChestSlots.totals(GameState.storage.get(cell, []))
	for id: String in here:
		out[id] = int(out.get(id, 0)) + here[id]


## The chests settlers may open.
func open_chests(town: Vector2i) -> Array:
	return town_of(town)["stores"].filter(func(cell: Vector2i) -> bool: return StoreRules.rule(cell) != StoreRules.MINE)


## The chests that something may go into, the best first: those just for it, then those with some
## of it, then the others.
func places_for(town: Vector2i, id: String) -> Array:
	var rows := []
	var stores := open_chests(town)
	for i in stores.size():
		if StoreRules.takes(stores[i], id):
			var some: bool = GameState.storage.get(stores[i], []).any(func(slot: Variant) -> bool: return slot != null and slot[0] == id)
			rows.append([int(StoreRules.rule(stores[i]) == StoreRules.ANY), int(not some), i])
	rows.sort()
	return rows.map(func(row: Array) -> Vector2i: return stores[row[2]])


## Puts something into the chests. Returns how many went in.
func store(town: Vector2i, id: String, amount: int, quality: int = 0) -> int:
	var left := amount
	for cell: Vector2i in places_for(town, id):
		if left <= 0:
			break
		var slots: Array = GameState.storage.get(cell, ChestSlots.empty())
		var went := ChestSlots.add(slots, id, left, quality)
		if went > 0:
			left -= went
			GameState.storage[cell] = slots
			_changed(cell)
	return amount - left


## Takes something out of the chests. False, and nothing is taken, if there isn't enough.
func fetch(town: Vector2i, id: String, amount: int) -> bool:
	if int(stock(town).get(id, 0)) < amount:
		return false
	for cell: Vector2i in open_chests(town):
		if amount > 0 and GameState.storage.has(cell):
			var got: int = ChestSlots.remove(GameState.storage[cell], id, amount)[0]
			amount -= got
			if got > 0:
				_forget_empty(cell)
				_changed(cell)
	return true


## A thief takes something out of one chest: [how many, how good].
func take_from(cell: Vector2i, id: String, amount: int) -> Array:
	var got := ChestSlots.remove(GameState.storage[cell], id, amount, true)
	_forget_empty(cell)
	_changed(cell)
	return got


## As storage_menu.gd does, so it can be broken.
static func _forget_empty(cell: Vector2i) -> void:
	if ChestSlots.totals(GameState.storage[cell]).is_empty():
		GameState.storage.erase(cell)


## One stack goes to a chest that is meant for it. False if everything is where it belongs.
func tidy(town: Vector2i) -> bool:
	for cell: Vector2i in open_chests(town):
		if not GameState.storage.has(cell):
			continue
		var slots: Array = GameState.storage[cell]
		for i in slots.size():
			if slots[i] == null or StoreRules.rule(cell) == StoreRules.kind_of(slots[i][0]):
				continue
			var stack: Array = slots[i]
			for to: Vector2i in places_for(town, stack[0]):
				if to == cell or (StoreRules.rule(to) == StoreRules.ANY and StoreRules.rule(cell) == StoreRules.ANY):
					continue   # no better there
				var there: Array = GameState.storage.get(to, ChestSlots.empty())
				var went := ChestSlots.add(there, stack[0], int(stack[1]), int(stack[2]))
				if went == 0:
					continue
				GameState.storage[to] = there
				stack[1] = int(stack[1]) - went
				if stack[1] <= 0:
					slots[i] = null
				_forget_empty(cell)
				_changed(cell)
				_changed(to)
				return true
	return false


## The chests that belong together with this one: those of its room, outdoors those beside it.
func zone(cell: Vector2i) -> Array:
	var town := Settlement.at(cell)
	if town == NONE:
		return [cell]
	_scan(town)   # one may have been placed a moment ago
	var room: Array = _world.building.room(cell)
	return town_of(town)["stores"].filter(func(other: Vector2i) -> bool:
		if not room.is_empty():
			return other in room
		var away := (other - cell).abs()
		return Levels.of(other) == Levels.of(cell) and maxi(away.x, away.y) <= StoreRules.NEAR and _world.building.room(other).is_empty())


func _changed(cell: Vector2i) -> void:
	if _world.storage_menu.is_open and _world.storage_menu.cell == cell:
		_world.storage_menu.refresh()


## Why something can't be put away, or "".
func why_full(town: Vector2i, id: String) -> String:
	if town_of(town)["stores"].is_empty():
		return "There is no chest to put things into"
	var places := places_for(town, id)
	if places.is_empty():
		return "No chest takes %s. One for anything would do" % ItemDefs.display_name(id).to_lower()
	var limit := ChestSlots.stack_limit(id)
	for cell: Vector2i in places:
		if not GameState.storage.has(cell) or GameState.storage[cell].any(func(slot: Variant) -> bool: return slot == null or (slot[0] == id and int(slot[1]) < limit)):
			return ""
	return "The chests for %s are full" % ItemDefs.display_name(id).to_lower()


# --- Time -------------------------------------------------------------------------------------------

## `delta` seconds go by for everyone, wherever you are. It can be a whole night.
func advance(delta: float) -> void:
	if GameState.folk.is_empty():
		return
	_wait += delta
	if _wait < TICK:
		return
	var left := _wait
	_wait = 0.0
	var time: float = _world.clock.time
	while left > 0.0:
		var step := minf(left, STRIDE)
		left -= step
		time = fposmod(time + step / DayNight.DAY_SECONDS, 1.0)
		for key: Vector2i in GameState.folk:
			_live(GameState.folk[key], step, time)
	_turn += 1
	var one: Dictionary = GameState.folk.values()[_turn % GameState.folk.size()]
	one["liked"] = Moods.has_wish(one)   # one of them each second is enough


func _live(one: Dictionary, seconds: float, time: float) -> void:
	if not GameState.settlements.has(one["town"]) or one["comes"] > 0:
		return
	one["food"] = maxf(0.0, one["food"] - seconds)
	if one["food"] <= 0.0 and _eat(one):
		one["food"] = DayNight.DAY_SECONDS
	match Moods.feel(one, seconds, _world.clock.day):
		"leave":
			_world.audio.play("chime")
			_world.hud.toast("%s wants to leave %s: %s" % [one["name"], Moods.days_left(one, _world.clock.day), Moods.troubles(one)], 6.0)
		"stay":
			_world.hud.toast("%s stays after all" % one["name"], 3.5)
	if one["job"] == "rest" or Person.part_at(def_of(one), time) != "work":
		return
	one["work"] += seconds * speed(one)
	if one["job"] != "build" and not GameState.works.is_empty() and not Works.in_hand(one["town"]).is_empty():
		_world.works.labour(one["town"], seconds * speed(one) * float(Works.data()["lend"]) / float(job("build")["seconds"]))
	var needs := float(job(one["job"])["seconds"])
	while one["work"] >= needs:
		one["work"] -= needs
		one["why"] = jobs.go(one["job"], one["town"])
		if one["why"] != "":
			one["work"] = 0.0


## How fast someone works; 1 is normal.
func speed(one: Dictionary) -> float:
	var out := TALENT if is_good_at(one, one["job"]) else 1.0
	for need in lacks(one):
		out *= LACKING[need]
	if Moods.is_happy(one):
		out *= float(Moods.data()["happy_speed"])
	if one["job"] != "haul":
		var haulers := of_town(one["town"]).filter(func(key: Vector2i) -> bool: return GameState.folk[key]["job"] == "haul" and GameState.folk[key]["comes"] == 0).size()
		out *= 1.0 + minf(HELP_MOST, HELP * haulers)
	return out


## A meal if there is one, the plainest first, so your best ones stay for you.
func _eat(one: Dictionary) -> bool:
	var best := ""
	var there := stock(one["town"])
	for id: String in there:
		if ItemDefs.food_value(id) > 0.0 and ItemDefs.value(id, "risk") <= 0.0 and (best == "" or _is_meal(id) and not _is_meal(best) or _is_meal(id) == _is_meal(best) and _plain(id) < _plain(best)):
			best = id
	one["meal"] = best != "" and _is_meal(best)
	return best != "" and fetch(one["town"], best, 1)


static func _is_meal(id: String) -> bool:
	return ItemDefs.food_value(id) >= float(Moods.data()["meal"])


static func _plain(id: String) -> float:
	return Favors.worth(id) + ItemDefs.food_value(id) * 0.01


func land_of(town: Vector2i) -> String:
	return GameState.found.get(town, {}).get("land", "grassland")


# --- For the picture --------------------------------------------------------------------------------

## The home that person.gd wants. Who has no bed stays by the banner.
func _house(key: Vector2i) -> void:
	var one: Dictionary = GameState.folk[key]
	var at: Vector2i = one["bed"] if one["bed"] != NONE else Levels.flat(one["town"])
	if homes.has(key):
		homes[key]["gone"] = true   # the one someone may still walk about in
	homes[key] = {"area": key, "person": one["person"], "name": one["name"], "look": one["look"], "biome": land_of(one["town"]), "box": Rect2i(at, Vector2i.ONE),
		"door": at, "places": {}, "house": {}, "w": [], "m": [], "i": [], "settler": true, "town": one["town"]}
	if one["bed"] != NONE:
		homes[key]["bed"] = one["bed"]


## Finds the spot beside the bed or the banner, once that part of the map is there.
func settle_in(home: Dictionary) -> void:
	var at: Vector2i = home.get("bed", home["box"].position)
	for step: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		if _world.is_open(at + step) and _world.heights.at(at + step) == _world.heights.at(at):
			home["door"] = at + step
			return


func home_of(key: Vector2i) -> Dictionary:
	return homes.get(key, {})


## A place for someone to be busy or to rest: [where to stand, what they look at], or [].
func spot(one: Settler, part: String) -> Array:
	var town: Vector2i = one.home["town"]
	var it := town_of(town)
	var lie: Lie = _maps.get(town)
	var from: Array = []
	if part != "work":
		from = it["fires"]
	else:
		match one.job():
			"farm":
				var next := jobs.field_to_do(town)
				from = [next] if next != NONE else jobs.fields(town)
			"chop": from = lie.trees if lie != null else []
			"mine": from = lie.rocks if lie != null else []
			"fish": from = lie.shore if lie != null else []
			"cook": from = it["fires"]
			"craft": from = it["furnaces"]
			"haul": from = it["stores"]
			"build": from = _world.works.where_to_build(town)
	from = from.filter(func(cell: Vector2i) -> bool: return Levels.of(cell) == 0)
	if from.is_empty():
		return []
	for i in 14:   # not where someone else is
		var target: Vector2i = from.pick_random()
		if i < 10 and from.size() > 8 and target.distance_squared_to(one.middle()) > 400:   # rather not across the whole land
			continue
		var beside: Vector2i = target + _world.DIRS4.pick_random()
		if part == "work" and one.job() == "fish":
			return [target, water_beside(target)] if not _is_taken(one, target) else []
		if one.can_stand(beside) and not _is_taken(one, beside) and not GameState.farm.get(beside, {}).get("crop", "") != "":
			return [beside, target]
	return []


func _is_taken(by: Settler, cell: Vector2i) -> bool:
	return _world.people.all().any(func(one: Person) -> bool: return one != by and one.heads_for() == cell)


func water_beside(cell: Vector2i) -> Vector2i:
	for step: Vector2i in _world.DIRS4:
		if _world.get_tile(cell + step) == _world.T.WATER:
			return cell + step
	return cell


func map_of(town: Vector2i) -> Lie:
	return _maps.get(town)


func ways(town: Vector2i) -> AStarGrid2D:
	return _maps[town].grid if _maps.has(town) else null


## Call every frame: those who arrive, and a part of the map of the land you are near.
func update() -> void:
	if GameState.folk.is_empty():
		return
	if _day != _world.clock.day:
		_day = _world.clock.day
		for key: Vector2i in GameState.folk.keys():
			var one: Dictionary = GameState.folk[key]
			if one["comes"] > 0 and one["comes"] <= _day and one["town"] != NONE:
				_arrive(key)
			elif one["leaves"] > 0 and one["leaves"] <= _day and one["town"] != NONE:
				send_home(key, "%s was unhappy and has left. You can ask again")
	if _next != null:
		_draw_map(_next)
		return
	if _world.map == null:
		return
	var here := Levels.flat(_world.world_to_cell(_world.player.position))
	for town: Vector2i in GameState.settlements:
		var land := Settlement.land(town)
		var old: Lie = _maps.get(town)
		if of_town(town).is_empty() or not land.grow(People.COME).has_point(here) or (old != null and (old.of == [_world.building.changes, land] or Time.get_ticks_msec() - old.made < 3000)):
			continue
		if not _is_loaded(land):
			continue
		if of_town(town).any(func(key: Vector2i) -> bool: return GameState.folk[key]["comes"] == 0 and not homes.has(key)):   # after loading a game
			look(town)
		_next = Lie.new()
		_next.town = town
		_next.of = [_world.building.changes, land]
		_next.grid.region = land.grow(2)
		_next.grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_next.grid.update()
		return


func _is_loaded(land: Rect2i) -> bool:
	for corner: Vector2i in [land.position, land.end - Vector2i.ONE, Vector2i(land.position.x, land.end.y - 1), Vector2i(land.end.x - 1, land.position.y)]:
		if not _world._grid.has(corner):
			return false
	return true


func _draw_map(lie: Lie) -> void:
	if not GameState.settlements.has(lie.town):
		_next = null
		return
	var box := lie.grid.region
	var ground: int = _world.heights.at(Levels.flat(lie.town))
	var until := Time.get_ticks_usec() + 1200
	while lie.at < box.get_area() and Time.get_ticks_usec() < until:
		var cell := box.position + Vector2i(lie.at % box.size.x, lie.at / box.size.x)
		lie.at += 1
		if can_walk(cell, ground):
			if _world.DIRS4.any(func(step: Vector2i) -> bool: return _world.get_tile(cell + step) == _world.T.WATER):
				lie.shore.append(cell)
			continue
		lie.grid.set_point_solid(cell)
		if _world.heights.at(cell) == ground:
			var sound: String = TileDefs.harvest(_world.get_tile(cell)).get("sound", "")
			if sound == "chop":
				lie.trees.append(cell)
			elif sound == "mine":
				lie.rocks.append(cell)
	if lie.at >= box.get_area():
		lie.made = Time.get_ticks_msec()
		_maps[lie.town] = lie
		_next = null


func can_walk(cell: Vector2i, ground: int) -> bool:
	return _world._grid.has(cell) and _world.is_open(cell) and _world.heights.at(cell) == ground and _world.heights.slope_on(cell) == null \
		and not TileDefs.get_def(_world.get_tile(cell)).has("hazard")


# --- The banner ---------------------------------------------------------------------------------------

## Their banner was taken down: they wait, as the settlement does.
func roll_up(town: Vector2i) -> void:
	for key: Vector2i in of_town(town):
		GameState.folk[key]["town"] = NONE
		GameState.folk[key]["bed"] = NONE
		if homes.has(key):
			homes[key]["gone"] = true
			homes.erase(key)
	for kept: Dictionary in [_towns, _maps]:
		kept.erase(town)
	if _next != null and _next.town == town:
		_next = null
	changes += 1


func unroll(town: Vector2i) -> void:
	for key: Vector2i in of_town(NONE):
		GameState.folk[key]["town"] = town
	changes += 1


# --- Creative mode ------------------------------------------------------------------------------------

## So many new people in a settlement, each with a bed if there is open ground by the fire.
func bring(many: int, town: Vector2i, beds: bool = false) -> void:
	var kinds: Array = Homes.people()["people"]
	for i in many:
		var key := _new_key()
		var def: Dictionary = kinds[GameState.folk.size() % kinds.size()]
		var who := {}
		for again in 8:   # nobody is called like someone who lives here
			var from := randi()
			who = Homes.someone(def, func(salt: int) -> int: return WorldGenerator.cell_rand(from, key, salt))
			if not GameState.folk.values().any(func(other: Dictionary) -> bool: return other["name"] == who["name"]):
				break
		_enter(key, def["id"], who["name"], who["look"], town)
	if beds:
		_scan(town)
		var left: int = of_town(town).size() - town_of(town)["beds"].size() + int(GameState.bed in town_of(town)["beds"])
		for reach in range(3, 10):
			for y in range(-reach, reach + 1, 2):
				for x in range(-reach, reach + 1, 2):
					var cell := Levels.flat(town) + Vector2i(x, y)
					if left > 0 and maxi(absi(x), absi(y)) == reach and _world.building.can_place("bed", cell):
						_world.building.put("bed", cell)
						left -= 1


## Three chests in a row and one full of all sorts of things, to try out rules and a hauler.
func mix_up(around: Vector2i) -> bool:
	var cells: Array[Vector2i] = [around + Vector2i(-2, -2), around + Vector2i(0, -2), around + Vector2i(2, -2)]
	if not cells.all(func(cell: Vector2i) -> bool: return _world.building.can_place("storage", cell)):
		return false
	for cell in cells:
		_world.building.put("storage", cell)
	var slots := ChestSlots.empty()
	var things := ["bread", "stone", "wheat_seeds", "wood", "ore", "apple", "cotton_cloth", "coal", "potato", "iron_axe", "pine_log", "resin", "copper_ore", "hide", "trout", "tomato_seeds", "clay_block", "rope"]
	for i in things.size():
		slots[i] = [things[i], 1 if things[i] == "iron_axe" else randi_range(5, 40), 0]
	GameState.storage[cells[1]] = slots
	return true


## Everyone happy, content, unhappy or about to leave, one after the other. Returns which.
func next_mood() -> String:
	_mood = (_mood + 1) % 4
	for one: Dictionary in GameState.folk.values():
		one["mood"] = [95.0, 55.0, 30.0, 10.0][_mood]
		one["leaves"] = _world.clock.day + int(Moods.data()["notice"]) if _mood == 3 else 0
	return ["happy", "content", "unhappy", "about to leave"][_mood]


# --- Saving ---------------------------------------------------------------------------------------------

## One Dictionary each; places as [x, y, level], [] if there is none.
static func to_rows() -> Array:
	return GameState.folk.keys().map(func(key: Vector2i) -> Dictionary:
		var one: Dictionary = GameState.folk[key]
		return {"area": [key.x, key.y], "person": one["person"], "name": one["name"], "look": one["look"], "job": one["job"], "food": one["food"], "work": one["work"],
			"comes": one["comes"], "safe": one["safe"], "mood": one["mood"], "meal": one["meal"], "liked": one["liked"], "leaves": one["leaves"], "town": [] if one["town"] == NONE else Levels.to_row(one["town"]), "bed": [] if one["bed"] == NONE else Levels.to_row(one["bed"])})


## Fills GameState.folk, after the settlements. Someone we can't read stays away.
static func from_rows(rows: Array) -> void:
	GameState.folk = {}
	for row: Dictionary in rows:
		if Homes.person(row["person"]).is_empty():
			continue
		var town := Levels.from_row(row["town"]) if row["town"].size() == 3 else NONE
		var looks: Dictionary = row["look"]
		GameState.folk[Vector2i(int(row["area"][0]), int(row["area"][1]))] = {"person": row["person"], "name": String(row["name"]).left(30), "look": CharacterArt.repaired(looks),
			"town": town if GameState.settlements.has(town) else (GameState.settlements.keys()[0] if not GameState.settlements.is_empty() and GameState.rolled_up.is_empty() else NONE),
			"bed": Levels.from_row(row["bed"]) if row["bed"].size() == 3 else NONE, "job": row["job"] if not job(row["job"]).is_empty() else "rest",
			"food": maxf(0.0, float(row["food"])), "work": maxf(0.0, float(row["work"])), "comes": int(row["comes"]), "safe": bool(row["safe"]),
			"mood": clampf(float(row.get("mood", Moods.data()["start"])), 0.0, 100.0), "wish": Moods.wish_for(Vector2i(int(row["area"][0]), int(row["area"][1])), row["person"]),
			"meal": bool(row.get("meal", false)), "liked": bool(row.get("liked", false)), "leaves": maxi(0, int(row.get("leaves", 0)))}
