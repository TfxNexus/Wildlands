class_name Moods
extends RefCounted
## How settlers feel (3.0, D-141): one number per person, one face to see it by. It moves slowly
## towards what their life adds up to: needs, meals, work and one wish. Happy ones work faster;
## who stays unhappy says so, and leaves two days later. Numbers and words: data/moods.json.
##
## In GameState.folk each has "mood" (0-100), "wish" (what they would love), "liked" (it is there),
## "meal" (the last thing they ate was one) and "leaves" (the day they go, 0 if they stay).

const PATH := "res://data/moods.json"
const SHEET := "res://assets/art/moods.png"
const SIZE := 11
const FRAMES: Array[String] = ["happy", "fine", "sad", "leave"]

static var _data := {}
static var _faces := {}       # name -> AtlasTexture


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


## What they would love: always the same for the same person.
static func wish_for(key: Vector2i, person: String) -> String:
	var from: Array = data()["of"][person]
	return from[posmod(hash(key), from.size())]


static func wish(id: String) -> Dictionary:
	for one: Dictionary in data()["wishes"]:
		if one["id"] == id:
			return one
	return {}


## What makes up their mood: [what, points], the worst first.
static func parts(one: Dictionary) -> Array:
	var out := []
	var points: Dictionary = data()["parts"]
	var short := Settlers.lacks(one)
	for need in short:
		out.append([need, int(points[need])])
	if one["meal"] and not "food" in short:
		out.append(["meal", int(points["meal"])])
	if Settlers.is_good_at(one, one["job"]):
		out.append(["work", int(points["work"])])
	if one["liked"]:
		out.append(["wish", int(points["wish"])])
	if Works.has(one["town"], "great_hall"):
		out.append(["hall", int(points["hall"])])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	return out


## Where their mood is going.
static func aim(one: Dictionary) -> float:
	var sum := float(data()["base"])
	for part: Array in parts(one):
		sum += part[1]
	return clampf(sum, 0.0, 100.0)


## "happy", "fine" or "sad".
static func face(one: Dictionary) -> Dictionary:
	var out: Dictionary = data()["faces"][0]
	for each: Dictionary in data()["faces"]:
		if one["mood"] >= each["from"]:
			out = each
	return out


static func is_happy(one: Dictionary) -> bool:
	return face(one)["id"] == "happy"


static func is_sad(one: Dictionary) -> bool:
	return face(one)["id"] == "sad"


static func picture(one: Dictionary) -> Texture2D:
	return frame("leave" if one["leaves"] > 0 else face(one)["id"])


static func frame(id: String) -> Texture2D:
	if not _faces.has(id):
		var made := AtlasTexture.new()
		made.atlas = load(SHEET)
		made.region = Rect2(FRAMES.find(id) * SIZE, 0, SIZE, SIZE)
		_faces[id] = made
	return _faces[id]


## `seconds` go by. Returns "leave" when they decide to go, "stay" when they change their mind.
static func feel(one: Dictionary, seconds: float, day: int) -> String:
	one["mood"] = move_toward(one["mood"], aim(one), float(data()["a_day"]) * seconds / DayNight.DAY_SECONDS)
	if one["leaves"] == 0 and one["mood"] <= data()["leave"] and aim(one) <= data()["leave"]:
		one["leaves"] = day + int(data()["notice"])
		return "leave"
	if one["leaves"] > 0 and one["mood"] >= data()["stay"]:
		one["leaves"] = 0
		return "stay"
	return ""


## A gift, a talk, something done for them.
static func lift(one: Dictionary, points: int) -> void:
	one["mood"] = clampf(one["mood"] + points, 0.0, 100.0)


## Is what they would love near their bed? It looks at what is saved, so it works far away too.
static func has_wish(one: Dictionary) -> bool:
	var bed: Vector2i = one["bed"]
	if bed == Settlement.NONE:
		return false
	var want := wish(one["wish"])
	var tiles: Array = want.get("tiles", []).duplicate()
	for group: String in want.get("groups", []):
		tiles.append_array(Rooms.GROUPS[group])
	var reach := int(data()["near"])
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var cell := bed + Vector2i(x, y)
			if GameState.places.has(cell):
				var tile: String = TileDefs.get_def(WorldData.top(GameState.places[cell]))["name"]
				if tile in tiles or want.get("ends", []).any(func(end: String) -> bool: return tile.ends_with(end)):
					return true
			if GameState.hung.has(cell) and Hangings.kind_of(GameState.hung[cell][0]) in want.get("hung", []):
				return true
			if want.has("flowers") and GameState.farm.has(cell) and GameState.farm[cell]["crop"] != "" and Farm.rule(GameState.farm[cell]["crop"]).get("flower", false):
				return true
	return false


# --- In words -----------------------------------------------------------------------------------

## Why they are unhappy: "no bed and nothing to eat".
static func troubles(one: Dictionary) -> String:
	return " and ".join(Settlers.lacks(one).map(func(need: String) -> String: return data()["words"][need][0]))


static func days_left(one: Dictionary, day: int) -> String:
	var left: int = one["leaves"] - day
	return "today" if left <= 0 else "tomorrow" if left == 1 else "in %d days" % left


## The whole sum in a line: "Content, 65 of 100: good meals +15, no bed -30".
static func sum_of(one: Dictionary) -> String:
	var bits := parts(one).map(func(part: Array) -> String:
		var words: String = wish(one["wish"])["name"] if part[0] == "wish" else data()["words"][part[0]][int(part[1] > 0)]
		return "%s %+d" % [words, part[1]])
	var way := aim(one) - float(one["mood"])
	return "%s, %d of 100%s. %s" % [face(one)["name"], roundi(one["mood"]), ", rising" if way > 1.0 else ", falling" if way < -1.0 else "",
		_big(", ".join(bits)) if not bits.is_empty() else "Nothing special, good or bad"]


static func _big(words: String) -> String:
	return words.left(1).to_upper() + words.substr(1)


## "9 settlers: 5 happy, 1 unhappy".
static func count(town: Vector2i) -> String:
	var all := Settlers.of_town(town).filter(func(key: Vector2i) -> bool: return GameState.folk[key]["comes"] == 0)
	var bits: Array[String] = []
	var happy := all.filter(func(key: Vector2i) -> bool: return is_happy(GameState.folk[key])).size()
	var sad := all.filter(func(key: Vector2i) -> bool: return is_sad(GameState.folk[key])).size()
	if happy > 0:
		bits.append("%d happy" % happy)
	if sad > 0:
		bits.append("%d unhappy" % sad)
	return ", ".join(bits)
