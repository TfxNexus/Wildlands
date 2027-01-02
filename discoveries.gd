class_name Discoveries
extends RefCounted
## The places you have found (2.8, D-132). What the map shows is found: a place goes on the map as
## soon as its spot is uncovered, underground when you are in it or next to it. They are kept in
## GameState.found: cell -> {"type", "name" (of a village or who lives there), "day", "been", "land"}.
## The map draws their icons, journal_menu.gd lists them.

const TICK := 0.4               # seconds between looks
const BEEN := 8.0               # tiles: this close you have been there
const SHAFT_NEAR := 7.0
const SAME := 4.0               # tiles: a waypoint this close already marks it
const NAME_MAX := 40
const GROUPS: Array[String] = ["All", "People", "Places", "Ways down", "Caves"]
const HOME := "'s home"
const SHEET := "res://assets/art/map_icons.png"
const ICON := 11

static var _icons: Array = []
static var _sheet: Texture2D   # held here: a sheet that nobody keeps is gone before it is drawn
static var _data := {}
static var _infos := {}

var _world: Node2D
var _wait := 0.0


func _init(world: Node2D) -> void:
	_world = world


# --- Kinds of places ---------------------------------------------------------------------------

static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/journal.json"))
		_icons = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_icons.json"))
	return _data


## What the journal says about a kind of place: "name", "group", "icon", "about", "good".
static func info(type: String) -> Dictionary:
	if not _infos.has(type):
		_infos[type] = _describe(type)
	return _infos[type]


static func _describe(type: String) -> Dictionary:
	if data()["kinds"].has(type):
		var made: Dictionary = data()["kinds"][type].duplicate()
		made["icon"] = type
		return made
	if type.ends_with(HOME):
		var who := type.trim_suffix(HOME)
		return {"name": "Home of a " + who, "group": "People", "icon": "home", "about": data()["people"].get(who, "Someone lives here."),
			"good": "Trade, requests and gifts"}
	if type in SurfacePlaces.ids():
		var place := SurfacePlaces.def_of(type)
		return {"name": _first_big(type), "group": "Places", "icon": type, "about": String(place["found"]) + ".", "good": data()["uses"].get(place["use"], "")}
	if type in CavePlaces.ids():
		var def := CavePlaces.def_of(type)
		return {"name": _first_big(type), "group": "Caves", "icon": "cave house" if def.has("blueprint") else "cave place",
			"about": "%s, in the %s." % [_first_big(String(def["name"])), String(def["region"]).to_lower()], "good": "A chest, if you get past its guards"}
	return {}


static func _first_big(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## Every kind that can be found.
static func kinds() -> Array[String]:
	var all: Array[String] = []
	all.assign(data()["kinds"].keys() + SurfacePlaces.ids() + CavePlaces.ids() + data()["people"].keys().map(func(id: String) -> String: return id + HOME))
	return all


static func icon_at(type: String) -> Rect2:
	return Rect2(maxi(0, _icons.find(info(type)["icon"])) * ICON, 0, ICON, ICON)


static func region_of(icon: String) -> Rect2:
	data()
	return Rect2(maxi(0, _icons.find(icon)) * ICON, 0, ICON, ICON)


## Draws the icon of a kind of place, centred on `at`.
static func draw_icon(on: CanvasItem, type: String, at: Vector2, tint: Color = Color.WHITE) -> void:
	if _sheet == null:
		_sheet = load(SHEET)
	on.draw_texture_rect_region(_sheet, Rect2(at.floor() - Vector2(5, 5), Vector2(ICON, ICON)), icon_at(type), tint)


## A picture by the name of its icon, also of what isn't a place.
static func picture_of(icon: String) -> AtlasTexture:
	var made := AtlasTexture.new()
	made.atlas = load(SHEET)
	made.region = region_of(icon)
	return made


static func picture(type: String) -> AtlasTexture:
	var made := AtlasTexture.new()
	made.atlas = load(SHEET)
	made.region = icon_at(type)
	return made


# --- What you found ----------------------------------------------------------------------------

## What a found place is called: its own name if it has one.
static func title(one: Dictionary) -> String:
	if one["name"] == "":
		return info(one["type"])["name"]
	return one["name"] + HOME if String(one["type"]).ends_with(HOME) else one["name"]


## Found places on the same layer as `cell`, without those that a waypoint of yours marks already.
static func shown_with(cell: Vector2i) -> Array[Vector2i]:
	var layer := Levels.layer(cell)
	var own := Waypoints.shown_with(cell)
	var found: Array[Vector2i] = []
	for at: Vector2i in GameState.found:
		if Levels.layer(at) == layer and not own.any(func(p: Dictionary) -> bool: return Vector2(p["cell"] - at).length() < SAME):
			found.append(at)
	return found


## Leaves out icons that would lie on another; a village comes before all else. `spots`: cell -> px.
static func uncrowded(spots: Dictionary, apart: float) -> Dictionary:
	var kept := {}
	for first: bool in [true, false]:
		for cell: Vector2i in spots:
			var at: Vector2 = spots[cell]
			if (GameState.found[cell]["type"] == "village") == first \
					and not kept.values().any(func(other: Vector2) -> bool: return maxf(absf(other.x - at.x), absf(other.y - at.y)) < apart):
				kept[cell] = at
	return kept


## Call every frame.
func update(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = TICK
	look_around()


## Takes in everything that is on your map by now.
func look_around() -> void:
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	var fresh: Array[Vector2i] = []
	if _world.level < 0:
		_look_below(here, fresh)
	else:
		var at := Levels.flat(here)
		for site: Dictionary in _world.landmarks.sites:
			var cell: Vector2i = site["cell"]
			if GameState.found.has(cell):
				if not GameState.found[cell]["been"] and Vector2(cell - at).length() < BEEN:
					GameState.found[cell]["been"] = true
			elif not info(site["type"]).is_empty() and _world.minimap.is_explored(cell):
				_add(cell, site["type"], String(site.get("biome", "")), Vector2(cell - at).length() < BEEN, fresh)
	if not fresh.is_empty():
		_say(fresh)


func _look_below(here: Vector2i, fresh: Array[Vector2i]) -> void:
	var spot: Array = _world.caves.whole_place_at(here)
	if not spot.is_empty() and not GameState.found.has(spot[1]):
		_add(spot[1], spot[0], "", true, fresh)
	if _world.map == null:
		return
	var gate: Variant = _world.map.generator.dungeons().gate_in(DungeonGenerator.area_of(here))
	if gate != null and Levels.of(gate) == Levels.of(here) and not GameState.found.has(gate) and Vector2(gate - here).length() < SHAFT_NEAR:
		_add(gate, _world.map.generator.dungeons().kind_in(DungeonGenerator.area_of(here))["id"], "", true, fresh)
	if Levels.is_core(here):
		return
	var on: bool = Levels.is_deep(here)   # the next shaft leads to the Core
	var shaft: Variant = _world.map.generator.core_shaft_in(CoreGenerator.shaft_region(here)) if on else _world.map.generator.shaft_in(DeepGenerator.region_of(here))
	if shaft != null and not GameState.found.has(shaft) and Vector2(shaft - here).length() < SHAFT_NEAR:
		_add(shaft, "core shaft" if on else "deep shaft", "", true, fresh)


func _add(cell: Vector2i, type: String, land: String, been: bool, fresh: Array[Vector2i]) -> void:
	var named := ""
	if type.ends_with(HOME):
		var home := home_at(cell)
		if home.has("village"):
			return   # the village is in the journal, with everyone in it
		named = String(home.get("name", ""))
	elif type == "village":
		named = _village_at(cell)
	GameState.found[cell] = {"type": type, "name": named, "day": _world.clock.day, "been": been, "land": land}
	fresh.append(cell)


## Something that isn't a site of landmarks.gd, such as a lighthouse at sea.
func note(cell: Vector2i, type: String, been: bool) -> void:
	if GameState.found.has(cell):
		GameState.found[cell]["been"] = GameState.found[cell]["been"] or been
		return
	var fresh: Array[Vector2i] = []
	_add(cell, type, "", been, fresh)
	_say(fresh)


## The home with its door on a cell, or {}.
func home_at(cell: Vector2i) -> Dictionary:
	for made: Dictionary in _world.landmarks.homes.all.values():
		if made.get("door") == cell and made["person"] != "":
			return made
	return {}


func _village_at(cell: Vector2i) -> String:
	for one: Dictionary in _world.landmarks.villages.all.values():
		if (one["box"] as Rect2i).has_point(cell):
			return one["name"]
	return ""


## The homes of the people of a village that is loaded.
func homes_of(village: String) -> Array:
	return _world.landmarks.homes.all.values().filter(func(made: Dictionary) -> bool: return made.get("village", "") == village and made["person"] != "")


func _say(fresh: Array[Vector2i]) -> void:
	var one: Dictionary = GameState.found[fresh[0]]
	if fresh.size() > 1:
		_world.hud.discovered(picture(one["type"]), "%d places on your map" % fresh.size())
		return
	_world.hud.discovered(picture(one["type"]), title(one))
	if GameState.found.values().filter(func(other: Dictionary) -> bool: return other["type"] == one["type"]).size() == 1:
		_world.audio.play("chime")   # the first of its kind


## Days until there is something to get again: 0 now, -1 never again, null where nothing is to be had.
func days_left(cell: Vector2i) -> Variant:
	var one: Dictionary = GameState.found[cell]
	if one["type"] in ["ruin", "wreck"]:
		return _world.landmarks.old.days_left({"type": one["type"], "cell": cell})
	if one["type"] in SurfacePlaces.ids():
		var place := SurfacePlaces.def_of(one["type"])
		if place["use"] in ["search", "bless", "brew"]:
			return _world.landmarks.places.days_left({"type": one["type"], "cell": cell, "place": place})
	return null


# --- Saving --------------------------------------------------------------------------------------

static func to_rows() -> Array:
	return GameState.found.keys().map(func(cell: Vector2i) -> Array:
		var one: Dictionary = GameState.found[cell]
		return Levels.to_row(cell) + [one["type"], one["name"], one["day"], one["been"], one["land"]])


## A kind that this version doesn't know is left out.
static func from_rows(rows: Array) -> Dictionary:
	var found := {}
	for row: Array in rows:
		if not info(row[3]).is_empty():
			found[Levels.from_row(row)] = {"type": String(row[3]), "name": String(row[4]).left(NAME_MAX), "day": int(row[5]),
				"been": bool(row[6]), "land": String(row[7])}
	return found
