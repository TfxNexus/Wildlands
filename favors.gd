class_name Favors
extends Node
## What people think of you, trade and ask for (2.8, D-127). What they say, their goods and their
## requests are in data/talk.json. What you did for them is kept in GameState.people, one
## Dictionary per home, so they still know it after a save. A guest of creative mode keeps it
## themselves and forgets it with them.

const PATH := "res://data/talk.json"
const HEARTS := 5
const HEART := 20            # points for one
const STOCK_DAYS := 3        # then they have other goods
const GOODS := 4             # and one more for a friend
const FRIEND := 3            # hearts
const MARKUP := 1.5          # what they give is worth less than what they get, also for friends
const FRIEND_PRICE := 0.06   # off that, per heart
const MOST := 24             # of one thing in a swap
const POINTS := {"talk": 2, "trade": 2, "gift": 5, "loved": 12, "bring": 20, "defeat": 20, "find": 20, "build": 20, "escort": 25}
const NEAR_HOME := 10        # tiles: "by my house"
const SPOT_FROM := 25        # tiles: how far away the places are they talk about
const SPOT_TO := 130
const FOUND := 15.0          # px
const ARRIVED := 72.0        # px
const PLACES := {"ruin": "the old ruin", "wreck": "the shipwreck", "cave": "the mine head", "hollow_tree": "the hollow tree", "waterfall": "the waterfall"}

static var _data := {}

var _world: Node2D
var _lost := {}              # area -> the thing that lies there, while you are near


func _init(world: Node2D) -> void:
	_world = world


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


static func of_kind(id: String) -> Dictionary:
	return data()["people"][id]


static func worth(id: String) -> int:
	return int(data()["worth"].get(id, 0))


# --- What they remember ------------------------------------------------------------------------

static func blank() -> Dictionary:
	return {"points": 0, "met": false, "talks": 0, "talk_day": 0, "trade_day": 0, "gift_day": 0, "period": -1, "sold": [], "helped": [],
		"asked": 0, "next_day": 0, "request": {}}


## Read back from a save: a part that is missing or can't be right starts afresh.
static func mended(saved: Dictionary) -> Dictionary:
	var out := blank()
	for key: String in saved:
		if not out.has(key) or (typeof(saved[key]) == typeof(out[key]) or (out[key] is int and saved[key] is float)):
			out[key] = int(saved[key]) if saved[key] is float else saved[key]
	if out["sold"].size() != GOODS + 1:
		out["period"] = -1
	var asked: Dictionary = out["request"]
	if not asked.is_empty() and (not data()["people"].has(asked.get("person", "")) or int(asked.get("index", 99)) >= of_kind(asked["person"])["requests"].size() \
			or not asked.has("who") or not asked.has("accepted") or not asked.has("have") or (rule(asked)["kind"] in ["find", "escort"] and not asked.has("spot"))):
		out["request"] = {}
	out["helped"] = out["helped"].filter(func(index: Variant) -> bool: return (index is float or index is int) and index >= 0)
	return out


func notes(one: Person) -> Dictionary:
	if one.home.is_empty():
		if one.notes.is_empty():
			one.notes = blank()
		return one.notes
	var area: Vector2i = one.home["area"]
	if not GameState.people.has(area):
		GameState.people[area] = blank()
	return GameState.people[area]


func hearts(one: Person) -> int:
	return mini(int(notes(one)["points"]) / HEART, HEARTS)


func _please(one: Person, points: int) -> void:
	var known := notes(one)
	var before := hearts(one)
	known["points"] = clampi(int(known["points"]) + points, 0, HEART * HEARTS)
	if one.home.get("settler", false) and GameState.folk.has(one.home["area"]):
		Moods.lift(GameState.folk[one.home["area"]], points)
	if hearts(one) > before:
		_world.audio.play("craft")
		_world.hud.toast("%s likes you more: %d of %d hearts" % [one.called, hearts(one), HEARTS], 2.5)


## Points that count once a day. True if they counted.
func _daily(one: Person, what: String, points: int) -> bool:
	var known := notes(one)
	if int(known[what + "_day"]) == _world.clock.day:
		return false
	known[what + "_day"] = _world.clock.day
	_please(one, points)
	return true


func _roll(one: Person, salt: int) -> int:
	return WorldGenerator.cell_rand(_world.world_seed, one.home.get("area", one.middle()), 900 + salt)


# --- Talk -----------------------------------------------------------------------------------------

func say(one: Person) -> String:
	var known := notes(one)
	var kind := of_kind(one.def["id"])
	known["talks"] = int(known["talks"]) + 1
	if not known["met"]:
		known["met"] = true
		_daily(one, "talk", POINTS["talk"])
		return (one.first_words if one.first_words != "" else String(kind["first"])).format({"name": one.called})
	_daily(one, "talk", POINTS["talk"])
	if one.following:
		return "Lead the way. I'm right behind you."
	var settler: bool = GameState.folk.has(one.home.get("area", Settlement.NONE)) and one.home.get("settler", false)
	if settler and int(known["talks"]) % 2 == 0:
		var trouble := Settlers.words_of(GameState.folk[one.home["area"]], int(known["talks"]) / 2)
		if trouble != "":
			return trouble
	var helped: Array = known["helped"]
	if not helped.is_empty() and int(known["talks"]) % 3 == 2:   # now and then: what you did for them
		return kind["requests"][int(helped[int(known["talks"]) / 3 % helped.size()]) % kind["requests"].size()]["memory"]
	var fitting: Array[String] = []
	for line: Variant in kind["lines"] + data()["lines"]:
		var when: Dictionary = {} if line is String else line[1]
		if (not when.has("part") or one.part in when["part"]) and (not when.has("biome") or one.home.get("biome", "") in when["biome"]) \
				and (not when.has("season") or (_world.seasons.is_on() and _world.seasons.now() in when["season"])) \
				and (not when.has("feast") or _world.seasons.is_feast()) \
				and (not when.has("weather") or _world.weather.at(Levels.flat(_world.world_to_cell(one.position))) in when["weather"]) \
				and hearts(one) >= int(when.get("hearts", 0)) and bool(when.get("settler", settler)) == settler:
			fitting.append(line if line is String else line[0])
	return fitting[(_roll(one, 0) + int(known["talks"])) % fitting.size()]


# --- Trade ----------------------------------------------------------------------------------------

## What they swap in these days: [{"give": [id, amount], "get": [id, amount], "left": times, "friend": bool}].
func offers(one: Person) -> Array[Dictionary]:
	var known := notes(one)
	var period: int = _world.clock.day / STOCK_DAYS + int(known.get("fresh", 0))
	if int(known["period"]) != period:
		known["period"] = period
		known["sold"] = [0, 0, 0, 0, 0]
	var kind := of_kind(one.def["id"])
	var goods: Array = kind["sells"] + data()["local"].get(one.home.get("biome", ""), [])
	var out: Array[Dictionary] = []
	var had := {}
	var salt := 100 + period * 20
	for i in GOODS + int(hearts(one) >= FRIEND):
		var friend := i == GOODS
		var from: Array = kind["special"] if friend else goods.filter(func(row: Array) -> bool: return not had.has(row[0]))
		var get: Array = from[_roll(one, salt + i * 2) % from.size()]
		had[get[0]] = true
		var price := worth(get[0]) * int(get[1])
		var fair: Array = kind["wants"].filter(func(id: String) -> bool:
			return id != get[0] and worth(id) <= price * MARKUP and ceili(price * MARKUP / worth(id)) <= MOST)
		var give: String = fair[_roll(one, salt + i * 2 + 1) % fair.size()]
		out.append({"give": [give, ceili(price * (MARKUP - FRIEND_PRICE * hearts(one)) / worth(give))], "get": [get[0], int(get[1])],
			"left": (1 if friend else 3) - int(known["sold"][i]), "friend": friend})
	return out


## "" if you can swap this now, otherwise why not.
func why_not(offer: Dictionary) -> String:
	if offer["left"] <= 0:
		return "Sold out"
	if _world.inventory.count(offer["give"][0]) < offer["give"][1]:
		return "You have %d" % _world.inventory.count(offer["give"][0])
	return "" if _world.drops.room(offer["get"][0]) >= offer["get"][1] else "No room"


func swap(one: Person, index: int) -> bool:
	var offer := offers(one)[index]
	if why_not(offer) != "":
		return false
	_world.inventory.remove(offer["give"][0], offer["give"][1])
	_world.inventory.add(offer["get"][0], offer["get"][1])
	var sold: Array = notes(one)["sold"]
	sold[index] = int(sold[index]) + 1
	_world.audio.play("craft")
	_daily(one, "trade", POINTS["trade"])
	return true


# --- Gifts ----------------------------------------------------------------------------------------

func can_give(one: Person) -> bool:
	return int(notes(one)["gift_day"]) != _world.clock.day


func loves(one: Person, id: String) -> bool:
	return id in of_kind(one.def["id"])["loves"]


## Gives one of it. Returns what they say, or "" if they can't take it.
func give(one: Person, id: String) -> String:
	if not can_give(one) or worth(id) <= 0 or not _world.inventory.remove(id, 1):
		return ""
	_world.audio.play("craft")
	var loved := loves(one, id)
	_daily(one, "gift", POINTS["loved"] if loved else mini(POINTS["gift"], 1 + worth(id)))
	if loved:
		one.cheer()
		return "%s! For me? That's my favourite!" % ItemDefs.display_name(id)
	return "Oh, that's kind of you. I can use that." if worth(id) >= 4 else "Thank you. That's a nice thought."


# --- Requests ---------------------------------------------------------------------------------------

## What they ask for: {"index", "accepted", ...}, or {} if there is nothing right now. It stays the
## same until you did it or said no, however long you are away.
func request(one: Person) -> Dictionary:
	var known := notes(one)
	if not known["request"].is_empty() or _world.clock.day < int(known["next_day"]):
		return known["request"]
	var list: Array = of_kind(one.def["id"])["requests"]
	for i in list.size():
		var index := (_roll(one, 1) % list.size() + int(known["asked"]) + i) % list.size()
		var made := {"index": index, "accepted": false, "who": one.called, "person": one.def["id"], "have": 0}
		if one.home.is_empty() and not list[index]["kind"] in ["bring", "defeat"]:   # they have no home to go back to
			continue
		if list[index]["kind"] in ["find", "escort"]:
			var spot := _spot_for(one, int(known["asked"]))
			if spot.is_empty():
				continue
			made["place"] = spot["place"]
			made["spot"] = spot["spot"]
		known["request"] = made
		return made
	return {}


static func rule(asked: Dictionary) -> Dictionary:
	return of_kind(asked["person"])["requests"][int(asked["index"])]


## The request in their words.
func words(one: Person, asked: Dictionary) -> String:
	if not asked.has("spot"):
		return rule(asked)["ask"]
	var from := one.middle()
	return String(rule(asked)["ask"]).format({"place": "%s, %s of here" % [asked["place"], Waypoints.bearing(from, _cell(asked["spot"]))]})


static func _cell(row: Array) -> Vector2i:
	return Vector2i(int(row[0]), int(row[1]))


## A place not too far away with room to stand beside it: {"place", "spot"} or {}.
func _spot_for(one: Person, asked: int) -> Dictionary:
	var here := one.middle()
	var near: Array = _world.landmarks.sites.filter(func(site: Dictionary) -> bool:
		var away := Vector2(site["cell"] - here).length()
		return (PLACES.has(site["type"]) or site.has("place") and site["guards"].is_empty()) and Levels.of(site["cell"]) == 0 and away >= SPOT_FROM and away <= SPOT_TO)
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["cell"] - here).length_squared() < (b["cell"] - here).length_squared())
	near = near.slice(0, 4)
	for i in near.size():
		var site: Dictionary = near[(_roll(one, 2) % near.size() + asked + i) % near.size()]
		var spot := _dry(site["cell"])
		if spot != Vector2i.MAX:
			return {"place": PLACES.get(site["type"], "the " + String(site["type"])), "spot": [spot.x, spot.y]}
	return {}


## Open ground two to five tiles from a place. It isn't loaded yet, so this asks the map.
func _dry(middle: Vector2i) -> Vector2i:
	if _world.map == null:
		return Vector2i.MAX
	var generator: EndlessGenerator = _world.map.generator
	for reach in range(2, 6):
		for y in range(reach, -reach - 1, -1):   # in front of it first
			for x in range(-reach, reach + 1):
				var cell := middle + Vector2i(x, y)
				var def := TileDefs.get_def(_world.landmarks._cleared.get(cell, generator.tile_at(cell)))
				if maxi(absi(x), absi(y)) == reach and def["walkable"] and not def.has("hazard") and int(def["terrain"]) != 0 and generator.heights.is_level(Rect2i(cell, Vector2i.ONE)) \
						and generator.heights.at(cell) == generator.heights.at(middle) and not _world.landmarks.blocks(cell) and not GameState.places.has(cell):
					return cell
	return Vector2i.MAX


func accept(one: Person) -> void:
	var asked := request(one)
	if asked.is_empty() or asked["accepted"]:
		return
	asked["accepted"] = true
	var what := rule(asked)
	if what["kind"] == "build":
		asked["base"] = _built(one.home, what["piece"])
	if what["kind"] == "escort":
		walk(one)
	if not one.home.is_empty():   # a guest is gone tomorrow, the map would keep them
		_mark(asked, _cell(asked["spot"]) if asked.has("spot") else one.middle())
	tell()


## They come with you.
func walk(one: Person) -> void:
	request(one)["walks"] = true
	one.follow()


## How far you are: [done, needed].
func progress(one: Person, asked: Dictionary) -> Array:
	return _progress(asked, one.home)


func _progress(asked: Dictionary, home: Dictionary) -> Array:
	var what := rule(asked)
	var need := int(what.get("amount", 1))
	match what["kind"]:
		"bring": return [mini(_world.inventory.count(what["item"]), need), need]
		"build":
			if not home.is_empty():   # else as it was when you last saw it
				asked["have"] = clampi(_built(home, what["piece"]) - int(asked.get("base", 0)), 0, need)
	return [mini(int(asked["have"]), need), need]


func is_done(one: Person) -> bool:
	var asked := request(one)
	if asked.is_empty() or not asked["accepted"]:
		return false
	var at := progress(one, asked)
	return at[0] >= at[1]


## Pieces of this kind near a home that aren't its own.
func _built(home: Dictionary, piece: String) -> int:
	var found := 0
	var door: Vector2i = home["door"]
	for x in range(-NEAR_HOME, NEAR_HOME + 1):
		for y in range(-NEAR_HOME, NEAR_HOME + 1):
			var cell := door + Vector2i(x, y)
			if GameState.places.has(cell) and WorldData.top(GameState.places[cell]) != WorldData.NOTHING:
				var named: String = TileDefs.get_def(WorldData.top(GameState.places[cell]))["name"]
				found += int((named == piece or named.ends_with("_" + piece)) and _world.landmarks.homes.owner_of(cell).is_empty())
	return found


## Hands in what they asked for and takes the thanks. Returns what they say, "" if it isn't done.
func finish(one: Person) -> String:
	if not is_done(one):
		return ""
	var known := notes(one)
	var asked: Dictionary = known["request"]
	var what := rule(asked)
	if what["kind"] == "bring" and not _world.inventory.remove(what["item"], int(what["amount"])):
		return ""
	for row: Array in what["reward"]:
		var fits := mini(int(row[1]), _world.drops.room(row[0]))
		_world.inventory.add(row[0], fits)
		_world.drops.spawn(row[0], int(row[1]) - fits, 0, _world.player.position)
	if not int(asked["index"]) in known["helped"].map(func(index: Variant) -> int: return int(index)):
		known["helped"].append(int(asked["index"]))
	_close(one)
	one.cheer()
	_please(one, POINTS[what["kind"]])
	return what["thanks"]


## No, or not any more. Nobody minds.
func decline(one: Person) -> void:
	if one.following:
		one.stay()
	_close(one)


func _close(one: Person) -> void:
	var known := notes(one)
	_unmark(known["request"])
	known["request"] = {}
	known["asked"] = int(known["asked"]) + 1
	known["next_day"] = _world.clock.day + 1
	tell()


## On the map, while you are at it.
func _mark(asked: Dictionary, cell: Vector2i) -> void:
	_unmark(asked)
	Waypoints.add(cell, asked["who"], "star", 1)
	asked["mark"] = [cell.x, cell.y]


func _unmark(asked: Dictionary) -> void:
	if not asked.has("mark"):
		return
	for point: Dictionary in Waypoints.here():
		if point["cell"] == _cell(asked["mark"]) and point["icon"] == "star":
			Waypoints.remove(point)
			break
	asked.erase("mark")


# --- What happens in the world -----------------------------------------------------------------------

## Everything you said yes to: [area, or the guest, its request].
func active() -> Array:
	var out := []
	for area: Vector2i in GameState.people:
		if GameState.people[area]["request"].get("accepted", false):
			out.append([area, GameState.people[area]["request"]])
	for one: Person in _world.people.guests():
		if one.notes.get("request", {}).get("accepted", false):
			out.append([one, one.notes["request"]])
	return out


## A creature was beaten.
func fell(one: Creature) -> void:
	if one is Person:
		return
	_world.collection.fell(one)
	var id := Creative.kind_of(one)
	if one is Enemy and Families.family(id).get("id", "") == "slime":
		id = "slime"   # any of them will do
	for row: Array in active():
		var what := rule(row[1])
		if what["kind"] == "defeat" and what["what"] == id and int(row[1]["have"]) < int(what["amount"]):
			row[1]["have"] = int(row[1]["have"]) + 1
			_world.hud.toast(_line(row[1], row[0]), 2.0)
	tell()


## Now and then: lost things, those who walk with you, and the list on the screen.
func tend() -> void:
	var wanted := {}
	for row: Array in active():
		var asked: Dictionary = row[1]
		var what := rule(asked)
		if what["kind"] == "find" and int(asked["have"]) == 0:
			var at: Vector2 = _world.cell_to_world(_cell(asked["spot"]))
			var away: float = at.distance_to(_world.player.position)
			if away < People.COME * 16 and _world.level >= 0:
				wanted[row[0]] = true
				if not _lost.has(row[0]):
					_lost[row[0]] = LostThing.new(what["thing"], at)
					_world.add_child(_lost[row[0]])
				if away < FOUND and not _world.apart(0, at) and not _world.player.boating:
					_find(row[0], asked)
					wanted.erase(row[0])
	for key: Variant in _lost.keys():
		if not wanted.has(key):
			_lost[key].queue_free()
			_lost.erase(key)
	for one: Person in _world.people.all():
		if one.following:
			var asked: Dictionary = notes(one)["request"]
			var to: Vector2 = _world.cell_to_world(_cell(asked["spot"]))
			if one.position.distance_to(to) < ARRIVED and one.position.distance_to(_world.player.position) < ARRIVED:
				asked["have"] = 1
				one.arrive()
				_world.hud.toast("%s: %s" % [one.called, finish(one)], 4.0)
	tell()


func _process(_delta: float) -> void:   # picking it up shouldn't wait
	for key: Variant in _lost:
		if _lost[key].position.distance_to(_world.player.position) < FOUND:
			tend()
			return


func _find(key: Vector2i, asked: Dictionary) -> void:
	asked["have"] = 1
	_world.audio.play("craft")
	_world.hud.toast("You found the %s of %s" % [rule(asked)["called"], asked["who"]], 2.5)
	_mark(asked, _world.landmarks.homes.door_of(key))


## One line per request for the edge of the screen.
func tell() -> void:
	var lines := PackedStringArray()
	for row: Array in active():
		lines.append(_line(row[1], row[0]))
	_world.hud.set_requests(lines)


func _line(asked: Dictionary, key: Variant) -> String:
	var what := rule(asked)
	var home: Dictionary = key.home if key is Person else _world.people.everyone().get(key, {})
	var at := _progress(asked, home)
	if at[0] >= at[1]:
		return "%s: done, go back" % asked["who"]
	match what["kind"]:
		"bring": return "%s: %s %d/%d" % [asked["who"], ItemDefs.display_name(what["item"]), at[0], at[1]]
		"defeat": return "%s: %s %d/%d" % [asked["who"], String(what["what"]).capitalize(), at[0], at[1]]
		"build": return "%s: build %s %d/%d" % [asked["who"], String(what["piece"]).to_lower(), at[0], at[1]]
		"find": return "%s: find the %s" % [asked["who"], what["called"]]
	return "%s: walk to %s" % [asked["who"], asked["place"]]


# --- Creative mode ------------------------------------------------------------------------------------

func more_hearts(one: Person) -> void:
	var known := notes(one)
	known["points"] = 0 if hearts(one) >= HEARTS else (hearts(one) + 1) * HEART


func new_stock(one: Person) -> void:
	notes(one)["fresh"] = int(notes(one).get("fresh", 0)) + 1


func new_request(one: Person) -> void:
	decline(one)
	notes(one)["next_day"] = 0


## Something of theirs that lies in the grass and glints.
class LostThing extends Node2D:
	var _picture := Sprite2D.new()
	var _t := 0.0

	func _init(id: String, at: Vector2) -> void:
		position = at
		_picture.texture = Icons.texture(id)
		add_child(ContactShadow.new(10, 1.0))
		add_child(_picture)

	func _process(delta: float) -> void:
		_t += delta
		_picture.position.y = roundf(-7.0 - absf(sin(_t * 2.0)) * 2.0)
		queue_redraw()

	func _draw() -> void:
		var glint := fmod(_t, 1.6) / 0.5
		if glint < 1.0:
			var arm := roundf(sin(glint * PI) * 3.0)
			var at := Vector2(5, -15)
			draw_rect(Rect2(at - Vector2(arm, 0), Vector2(arm * 2.0 + 1.0, 1)), Color("fff6cf"))
			draw_rect(Rect2(at - Vector2(0, arm), Vector2(1, arm * 2.0 + 1.0)), Color("fff6cf"))
