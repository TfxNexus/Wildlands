class_name Weather
extends Node2D
## The weather (3.4, D-161). Nothing of it is saved: it follows from the seed, the place and the
## time, like the map. Fronts drift over the land from west to east, so you can walk out of one.
## What each kind does is in data/weather.json. Here is also what you see and hear of it: the air
## (weather.gdshader), the colour of the light and the lightning.

const PATH := "res://data/weather.json"
const DRIFT := Vector2(1.5, 0.5)     # tiles a second: the way the wind blows
const WIDE := 190.0                  # tiles: about the size of a front
const CHANGE := 0.12                 # how fast a front itself changes
const PATCH := 32                    # tiles: land this size has one climate
const KEEP := 2.0                    # seconds of game time an answer is good for
const FADE := 0.22                   # of full strength a second, when the weather changes
const LOOK := 0.5                    # seconds between looks at where you stand
const STAYS := 2.0                   # seconds it must last before you are told
const SEEN: Array[String] = ["rain", "snow", "sand", "fog", "heat"]
const MASK := Vector2i(80, 48)       # cells round you: where a roof keeps it out
const DAWN := 0.22
const MORNING := 0.40
## How likely: a noise above these, from -1 to 1 (tests/weather_test.gd counts them).
const HEAT := -0.50
const CLOUDS := 0.14
const RAIN := 0.28
const STORM := 0.60
const FOG := 0.24

## Off in the tests, which turn it on when they want it: everywhere else the sky stays clear.
static var enabled := not OS.get_cmdline_args().has("-s")
static var _data := {}

var forced := ""             # creative mode: one kind everywhere
var ahead := 0.0             # seconds past the clock, while a night goes by (sleeping.gd)
var kind := "clear"          # where you are
var shown := {"rain": 0.0, "snow": 0.0, "sand": 0.0, "fog": 0.0, "heat": 0.0}

var _world: Node2D
var _noise := FastNoiseLite.new()
var _mist := FastNoiseLite.new()
var _lands := {}             # patch -> biome, "" for the sea
var _known := {}             # patch -> kind, for a moment
var _known_at := -INF
var _shade := Color.WHITE
var _wait := 0.0
var _new := ""               # kind that may have begun, and for how long
var _new_for := 0.0
var _told := {}
var _next_strike := 6.0
var _beaten := 0.0           # seconds on the sea in a storm
var _air := ColorRect.new()
var _cover: ImageTexture
var _roofed := Image.create_empty(MASK.x, MASK.y, false, Image.FORMAT_R8)
var _cover_at := Vector2i.ZERO


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


static func kinds() -> Array:
	return data()["kinds"].keys()


## One number of a kind, or what it is on a clear day.
static func of(which: String, what: String, normal: float = 1.0) -> float:
	return float(data()["kinds"][which].get(what, normal))


func _init(world: Node2D) -> void:
	_world = world
	z_index = 9   # above trees and leaves, below the lights of the interface
	for noise: FastNoiseLite in [_noise, _mist]:
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_octaves = 1
		noise.frequency = 1.0 / WIDE
	_noise.seed = world.world_seed + 51
	_mist.seed = world.world_seed + 52


func _ready() -> void:
	var look := ShaderMaterial.new()
	look.shader = load("res://weather.gdshader")
	_air.material = look
	_air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_air.visible = false
	add_child(_air)
	_cover = ImageTexture.create_from_image(_roofed)
	look.set_shader_parameter("cover", _cover)
	look.set_shader_parameter("cover_size", Vector2(MASK))


# --- What the weather is ---------------------------------------------------------------------

## Seconds since the world began.
func now() -> float:
	return _world.clock.days() * DayNight.DAY_SECONDS + ahead


## Which weather a cell on the surface has. Its answer for a cave is that of the land above.
func at(cell: Vector2i) -> String:
	if forced != "":
		return forced
	if not enabled:
		return "clear"
	var time := now()
	if absf(time - _known_at) > KEEP:
		_known.clear()
		_known_at = time
	var patch := _patch(cell)
	if not _known.has(patch):
		_known[patch] = _work_out(patch, time)
	return _known[patch]


static func _patch(cell: Vector2i) -> Vector2i:
	return Vector2i((Vector2(Levels.flat(cell)) / PATCH).floor())


func _work_out(patch: Vector2i, time: float) -> String:
	var day := time / DayNight.DAY_SECONDS
	if day < 2.0:
		return "clear"   # the first day is always fair
	var spot := (Vector2(patch) + Vector2(0.5, 0.5)) * PATCH - DRIFT * time
	return kind_for(land_of(patch), _noise.get_noise_3d(spot.x, spot.y, time * CHANGE), _mist.get_noise_3d(spot.x, spot.y, time * CHANGE), fposmod(day, 1.0), _world.seasons)


## `wet`, `mist`: from -1 to 1. `hour`: 0 to 1, as on the clock. `year`: the season makes some
## of it likelier, and in winter rain falls as snow.
static func kind_for(land: String, wet: float, mist: float, hour: float, year: Seasons = null) -> String:
	var found := "clear"
	var hot := HEAT
	if year != null:
		wet += year.value("wet")
		mist += year.value("mist")
		hot += year.value("heat") + year.value("wet")
	if wet > STORM:
		found = "storm"
	elif wet > RAIN:
		found = "rain"
	elif mist > FOG and (hour > DAWN and hour < MORNING or land == "swamp"):
		found = "fog"
	elif wet > CLOUDS:
		found = "cloudy"
	elif wet < hot and hour > 0.35 and hour < 0.72:
		found = "heat"
	found = data()["lands"].get(land, {}).get(found, found)
	if year != null and year.is_snowy(land):
		found = {"rain": "snow", "storm": "blizzard"}.get(found, found)
	return found


## The land there is most of in a patch.
func land_of(patch: Vector2i) -> String:
	if not _lands.has(patch):
		var count := {}
		for x: int in [5, 16, 27]:
			for y: int in [5, 16, 27]:
				var cell := patch * PATCH + Vector2i(x, y)
				var type: int = _world.map.generator.roughly(cell) if _world.map != null else _world._base.get(cell, _world.T.WATER)
				var land: String = TileDefs.get_def(type).get("biome", "")
				count[land] = count.get(land, 0) + 1
		var most := ""
		for land: String in count:
			if count[land] > count.get(most, 0):
				most = land
		_lands[patch] = most
	return _lands[patch]


## Does the sky reach this cell?
func is_open(cell: Vector2i) -> bool:
	if Levels.is_cave(cell) or (Levels.is_inside(cell) and not _world.storeys.has(cell) and not _world.heights.decks.has(cell)):
		return false
	return not _world.roofs.covers(cell) and not _world.storeys.is_covered(cell)


## What this weather does to a cell, nothing if it is covered.
func effect(cell: Vector2i, what: String, normal: float = 1.0) -> float:
	var which := at(cell)
	return of(which, what, normal) if which != "clear" and is_open(cell) else normal


func wets(cell: Vector2i) -> bool:
	return bool(data()["kinds"][at(cell)].get("wets", false)) and is_open(cell)


## Do people go indoors?
func hides(cell: Vector2i) -> bool:
	return bool(data()["kinds"][at(cell)].get("hides", false))


## Are you out in it?
func is_outside() -> bool:
	return not _world.player.diving and is_open(_world.world_to_cell(_world.player.position))


## Where you stand, as a number of the weather there.
func here(what: String, normal: float = 1.0) -> float:
	return of(kind, what, normal) if is_outside() else normal


# --- At sea --------------------------------------------------------------------------------------

## How much faster (or slower) a sail goes that way.
func sail(way: Vector2) -> float:
	return 1.0 + maxf(0.0, of(kind, "wind") - 1.0) * float(data()["sea"]["sail"]) * way.normalized().dot(DRIFT.normalized())


## What a storm does to a boat on open water, in times walking speed.
func push() -> Vector2:
	if kind != "storm" or not _on_open_sea():
		return Vector2.ZERO
	return DRIFT.normalized() * float(data()["sea"]["push"]) * (0.6 + 0.4 * sin(now() * 1.3))


func _on_open_sea() -> bool:
	var player: Player = _world.player
	return player.boating and not player.diving and _world.level == 0 and _world.water_depth(_world.world_to_cell(player.position)) > Seabed.ROCK_DEPTH


func _batter(delta: float) -> void:
	if kind != "storm" or not _on_open_sea():
		_beaten = 0.0
		return
	var rules: Dictionary = data()["sea"]
	_beaten += delta
	if _beaten < float(rules["every"]):
		return
	_beaten -= float(rules["every"])
	if _world.boats.takes(float(rules["damage"])) and not _told.has("sea"):
		_told["sea"] = true
		_world.hud.toast("The storm batters your boat. Sail for land or a harbour", 3.5)


# --- As time goes by --------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _world.is_over():
		advance(delta)


func advance(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK
		_look()
	_notice(delta)
	_blend(FADE * delta)
	_batter(delta)
	_thunder(delta)
	_draw_air()


func _look() -> void:
	var cell := Levels.flat(_world.world_to_cell(_world.player.position))
	kind = at(cell)
	_world.hud.set_weather(kind)
	if _air.visible or kind != "clear":
		_mask()


## Everything as it should be now, without fading: after a jump, and for the tests.
func settle() -> void:
	_known.clear()
	_look()
	_blend(1.0)
	_draw_air()


## Says what a kind of weather does, the first time you meet it.
func _notice(delta: float) -> void:
	if kind != _new:
		_new = kind
		_new_for = 0.0
	_new_for += delta
	var say := String(data()["kinds"][kind].get("say", ""))
	if _new_for > STAYS and say != "" and not _told.has(kind) and _world.level == 0:
		_told[kind] = true
		_world.hud.toast(say, 5.0)


func _blend(step: float) -> void:
	var below: bool = _world.level < 0 or _world.in_hill() and not _world.storeys.has(_world.world_to_cell(_world.player.position))
	for one in SEEN:
		shown[one] = move_toward(shown[one], of(kind, one, 0.0), step)
	var shade := Color(data()["kinds"][kind].get("shade", "ffffff"))
	_shade = Color(move_toward(_shade.r, shade.r, step), move_toward(_shade.g, shade.g, step), move_toward(_shade.b, shade.b, step))
	_world.clock.set_shade(_shade)
	var loud := 0.0 if below or _world.player.diving else 1.0 if is_outside() else 0.4
	_world.audio.set_ambience("rain", shown["rain"] * loud)
	_world.audio.set_ambience("wind", clampf(maxf(shown["sand"], maxf(shown["rain"], shown["snow"]) * 1.6 - 0.9), 0.0, 1.0) * loud)
	_air.visible = not below and not _world.player.diving and SEEN.any(func(one: String) -> bool: return shown[one] > 0.01)


func _draw_air() -> void:
	if not _air.visible:
		return
	var middle := ViewZoom.centre_of(_world)
	var half := (ViewZoom.half_view() + Vector2(12, 12)).ceil()
	_air.position = (middle - half).floor()
	_air.size = half * 2.0
	var look := _air.material as ShaderMaterial
	for one in SEEN:
		look.set_shader_parameter(one, shown[one])
	look.set_shader_parameter("lift", clampf(0.62 / maxf(0.2, _world.clock.color.get_luminance()), 1.0, 1.9))
	look.set_shader_parameter("you", _world.player.position)
	look.set_shader_parameter("corner", Vector2(_cover_at))


## The roofs you stand under keep it out, so it doesn't rain into the room you see.
func _mask() -> void:
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	_roofed.fill(Color.BLACK)
	_cover_at = Levels.flat(here) - MASK / 2
	if not is_open(here):
		var floor_of := Levels.of(here)
		for x in MASK.x:
			for y in MASK.y:
				var cell := Levels.on(_cover_at + Vector2i(x, y), floor_of)
				if GameState.roofs.has(cell) or _world.storeys.is_covered(cell):
					_roofed.set_pixel(x, y, Color.WHITE)
	_cover.update(_roofed)


# --- Lightning ----------------------------------------------------------------------------------------

func _thunder(delta: float) -> void:
	if kind != "storm" or _world.level != 0 or _world.player.diving:
		return
	_next_strike -= delta
	if _next_strike > 0.0:
		return
	var rules: Dictionary = data()["lightning"]
	_next_strike = randf_range(rules["every"][0], rules["every"][1])
	var close := randf() < float(rules["near"]) and is_outside()
	strike(_world.player.position + Vector2.from_angle(randf() * TAU) * (randf_range(0.0, 26.0) if close else randf_range(60.0, 190.0)))


## Lightning comes down here in a moment, unless there is a roof.
func strike(at_spot: Vector2) -> Lightning:
	if not is_open(_world.cell_on(at_spot, 0)):
		return null
	var bolt := Lightning.new(_world, at_spot)
	_world.add_child(bolt)
	return bolt
