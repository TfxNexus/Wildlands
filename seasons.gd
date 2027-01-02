class_name Seasons
extends RefCounted
## The four seasons (3.4, D-162): ten days each, beginning with spring. They change how the land
## looks (season.gdshaderinc), what grows, the warmth, the weather, and each has a plant you only
## find then and one special day. Numbers are in data/seasons.json.
## Nothing but the finds is saved: the season follows from the day. Switched off it is a summer
## without any effects, as the game was before.

const PATH := "res://data/seasons.json"
const SHEET := "res://assets/art/seasons.png"   # 13 px pictures, in the order of the seasons
const TURNS := 1.0        # days in which one season turns into the next
const LOOK := 1.0         # seconds between looks at the land around you
const SNOW_AT := 0.5      # share of winter from which trees stand in snow
const TREES_A_TICK := 5   # trees that change in one go, so it goes on around you
const REACH := 3          # blocks each way that get finds
const TRIES := 5
const TREE_ROW := 1       # of trees.png: in snow, the same four shapes

## Off in the tests, which turn it on when they want it.
static var enabled := not OS.get_cmdline_args().has("-s")
static var _data := {}

var forced := ""          # creative mode
var forced_feast := false
var in_snow := false      # do the trees stand in snow?

var _world: Node2D
var _wait := 0.0
var _first := true        # the first look may put finds where you can see it
var _shown := Vector4(-1, 0, 0, 0)
var _to_turn: Array[Vector2i] = []
var _paces := {}          # cell -> how fast it grows back, see pace()
var _paces_for := []


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


static func names() -> Array:
	return data()["order"]


static func length() -> int:
	return int(data()["days"])


## Which season a day is in: 0 spring to 3 winter.
static func of_day(day: int) -> int:
	return ((maxi(1, day) - 1) / length()) % 4


static func title(season: String) -> String:
	return String(data()["seasons"][season]["name"])


## "spring and autumn", "not summer": when a crop grows well.
static func words_for(id: String) -> String:
	var good: Array = Farm.rule(id).get("seasons", names())
	if good.size() == 3:
		return "not " + String(names().filter(func(one: String) -> bool: return not one in good)[0])
	return " and ".join(PackedStringArray(good))


func _init(world: Node2D) -> void:
	_world = world


# --- What time of the year it is ------------------------------------------------------------------

func is_on() -> bool:
	return forced != "" or (enabled and GameSettings.seasons)


func index() -> int:
	if forced != "":
		return names().find(forced)
	return of_day(_world.clock.day) if is_on() else 1


func now() -> String:
	return names()[index()]


## 1 to 10.
func day_in() -> int:
	return (_world.clock.day - 1) % length() + 1


## The special day of this season, from one morning to the next.
func is_feast() -> bool:
	if not is_on():
		return false
	return forced_feast or (forced == "" and day_in() == int(data()["feast_day"]))


func is_feast_of(season: String) -> bool:
	return is_feast() and now() == season


## A number of this season, or `normal` if seasons are off.
func value(what: String, normal: float = 0.0) -> float:
	return float(data()["seasons"][now()].get(what, normal)) if is_on() else normal


func is_mild(land: String) -> bool:
	return land in data()["mild"]


## Does snow fall there instead of rain?
func is_snowy(land: String) -> bool:
	return is_on() and now() == "winter" and not is_mild(land)


## How much warmer it is. Mild lands feel the winter half.
func warmth(land: String) -> float:
	var much := value("warm")
	return much * 0.5 if much < 0.0 and is_mild(land) else much


## What the morning says about the year, or "".
func news() -> String:
	if not is_on() or forced != "":
		return ""
	var season: Dictionary = data()["seasons"][now()]
	if day_in() == 1:
		return season["say"]
	if is_feast():
		return season["feast"]["say"]
	if day_in() == int(data()["feast_day"]) - 1:
		return "Tomorrow is %s" % season["feast"]["name"]
	return "One more day of %s" % now() if day_in() == length() else ""


# --- What grows -----------------------------------------------------------------------------------------

## How fast a crop grows now because of the season. Under glass it is always the right one.
func grows(id: String, cell: Vector2i) -> float:
	if not is_on() or _world.farm.under_glass(cell):
		return 1.0
	var rules: Dictionary = data()["crops"]
	var fast := 1.0
	if not now() in Farm.rule(id).get("seasons", names()):
		fast = float(rules["winter" if is_snowy(_land(cell)) else "out"])
	return fast * (float(rules["blossom"]) if is_feast_of("spring") else 1.0)


## How fast picked plants grow back. Trees and rocks take no notice.
func regrows(cell: Vector2i, rule: Dictionary) -> float:
	if not is_on() or rule.get("sound", "") in ["chop", "mine", "pick"] or Levels.is_cave(cell):
		return 1.0
	if is_feast_of("spring"):
		return float(data()["blossom_regrow"])
	return 1.0 if now() == "winter" and is_mild(_land(cell)) else value("regrow", 1.0)


## The same for what stood on a cell, remembered until the season or the special day is over.
func pace(cell: Vector2i) -> float:
	if not is_on():
		return 1.0
	var when := [number(), is_feast()]
	if when != _paces_for:
		_paces_for = when
		_paces.clear()
	if not _paces.has(cell):
		_paces[cell] = regrows(cell, TileDefs.harvest(_world.original_tile(cell)))
	return _paces[cell]


func _land(cell: Vector2i) -> String:
	return _world.weather.land_of(Weather._patch(cell))


# --- How it looks -------------------------------------------------------------------------------------------

## How much of each season there is. On its first day one runs into the next.
func share() -> Vector4:
	var out := Vector4.ZERO
	var at := index()
	out[at] = 1.0
	if is_on() and forced == "" and day_in() == 1 and _world.clock.day > 1:
		var turned := clampf(_world.clock.since_dawn() / TURNS, 0.0, 1.0)
		out[at] = turned
		out[(at + 3) % 4] = 1.0 - turned
	return out


func show_now() -> void:
	var shares := share()
	if shares.is_equal_approx(_shown):
		return
	_shown = shares
	RenderingServer.global_shader_parameter_set("season", shares)
	if in_snow != (shares.w >= SNOW_AT):
		in_snow = not in_snow
		_to_turn.clear()
		for cell: Vector2i in _world._chunks.objects:
			if turns_white(_world.get_tile(cell)):
				_to_turn.append(cell)
		_to_turn.shuffle()
	_world.hud.set_season(index() if is_on() else -1, is_feast())


## Trees of the forest have a picture of their own for winter.
static func turns_white(type: int) -> bool:
	var art: Dictionary = TileDefs.get_def(type).get("object", {})
	return art.get("sheet", "") == "trees" and int(art["row"]) == 0


# --- As time goes by --------------------------------------------------------------------------------------------

func update(delta: float) -> void:
	for i in mini(TREES_A_TICK, _to_turn.size()):
		var cell: Vector2i = _to_turn.pop_back()
		if _world._chunks.objects.has(cell):
			_world.redraw(cell)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = LOOK
	show_now()
	_tidy()
	if is_on() and _world.map != null and _world.level == 0:
		for x in range(-REACH, REACH + 1):
			for y in range(-REACH, REACH + 1):
				_grow_in(_block_of(Levels.flat(_world.world_to_cell(_world.player.position))) + Vector2i(x, y))
		_first = false


## At once, after a jump in time.
func settle() -> void:
	show_now()
	while not _to_turn.is_empty():
		_world.redraw(_to_turn.pop_back())
	_wait = 0.0


# --- Finds ---------------------------------------------------------------------------------------------------------

## Counts the seasons since the world began, so that every one has its own places.
func number() -> int:
	return -1 if not is_on() else (names().find(forced) + 4000 if forced != "" else (_world.clock.day - 1) / length())


static func _block_of(cell: Vector2i) -> Vector2i:
	return Vector2i((Vector2(cell) / float(data()["finds"]["block"])).floor())


## When the season is over, what you did not pick is gone.
func _tidy() -> void:
	if GameState.finds_of == number():
		return
	GameState.finds_of = number()
	for block: Vector2i in GameState.finds:
		_take_away(GameState.finds[block])
	GameState.finds = {}
	_first = false


func _take_away(cell: Vector2i) -> void:
	if not _world.data.places.has(cell) or not TileDefs.get_def(WorldData.top(_world.data.places[cell])).has("find"):
		return
	if _world._grid.has(cell):
		clear(cell)
	else:
		_world.data.places.erase(cell)   # far away: the land is as it was made


## Takes a find off the ground it stands on.
func clear(cell: Vector2i) -> void:
	_world.set_tile(cell, _world.data.below_top(cell))


func _grow_in(block: Vector2i) -> void:
	if GameState.finds.has(block):
		return
	var rules: Dictionary = data()["finds"]
	var size := int(rules["block"])
	var salt := 7000 + number() * 7
	if WorldGenerator.cell_rand(_world.world_seed, block, salt) % 100 >= int(float(rules["chance"]) * 100.0):
		return
	var type := TileDefs.id_of(data()["seasons"][now()]["find"])
	for i in TRIES:
		var cell := block * size + Vector2i(WorldGenerator.cell_rand(_world.world_seed, block, salt + 1 + i) % size, WorldGenerator.cell_rand(_world.world_seed, block, salt + 20 + i) % size)
		if not _world._grid.has(cell):
			return   # not loaded yet: later
		if not _suits(cell, type):
			continue
		if not _first and _in_view(cell):
			return   # never before your eyes
		GameState.finds[block] = cell
		_world.set_place(cell, [_world.ground_type(cell), WorldData.NOTHING, type])
		return


func _in_view(cell: Vector2i) -> bool:
	var far: Vector2 = (_world.cell_to_world(cell) - ViewZoom.centre_of(_world)).abs() - ViewZoom.half_view()
	return far.x < 24.0 and far.y < 24.0


func _suits(cell: Vector2i, type: int) -> bool:
	return not _world.data.places.has(cell) and TileDefs.get_def(_world.get_tile(cell))["name"] in TileDefs.get_def(type)["find"] \
		and not _world.heights.is_edge(cell) and not _world.heights.is_slope(cell) and not _world.landmarks.blocks(cell) \
		and not _world.settlement.owns(cell) and _world.landmarks.homes.owner_of(cell).is_empty() \
		and _world.building.is_free(cell) and _world.world_to_cell(_world.player.position) != cell


static func to_rows(finds: Dictionary) -> Array:
	var rows: Array = []
	for block: Vector2i in finds:
		rows.append([finds[block].x, finds[block].y])
	return rows


static func from_rows(rows: Array) -> Dictionary:
	var out := {}
	for row: Array in rows:
		var cell := Vector2i(int(row[0]), int(row[1]))
		out[_block_of(cell)] = cell
	return out
