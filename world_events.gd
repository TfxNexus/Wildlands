class_name WorldEvents
extends Node2D
## World events (3.4, D-164): falling stars, northern lights, herds on the move, a night of slimes.
## One day in three or so has one. Which follows from the seed and the day, so only the star that
## came down is saved (GameState.star_day). Numbers are in data/events.json.

const PATH := "res://data/events.json"
const SHEET := "res://assets/art/events.png"   # 13 px pictures, in the order of the kinds
const STAR := "FALLEN_STAR"
const MARK := "Fallen star"    # its name on the map
const FADE := 0.2              # of the lights, each second
const TRIES := 6               # places looked at in one go: each may have to be made first
const LOOK := 0.5
const SALT := 9100
const NOWHERE := Vector2i.MAX
const AGAIN := 5.0             # seconds until herds look for room again
const WAYS: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2(0.8, 0.6), Vector2(-0.8, 0.6), Vector2(0.8, -0.6), Vector2(-0.8, -0.6)]

## Off in the tests, which turn it on when they want it.
static var enabled := not OS.get_cmdline_args().has("-s")
static var _data := {}

var forced := ""          # creative mode
var lights := 0.0         # how bright the northern lights are, 0 to 1

var _world: Node2D
var _air := ColorRect.new()
var _wait := 0.0
var _was := ""
var _next_spark := 2.0    # seconds until a small star crosses the sky
var _next_herd := 3.0
var _falls_in := -1.0     # creative mode: seconds until a star comes down
var _owed := false        # one fell while you slept: it still needs a place
var _falling: FallingStar


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


static func kinds() -> Array:
	return data()["kinds"].keys()


static func rule(kind: String) -> Dictionary:
	return data()["kinds"][kind]


func _init(world: Node2D) -> void:
	_world = world
	z_index = 9   # as the weather: over trees, under the interface


func _ready() -> void:
	var look := ShaderMaterial.new()
	look.shader = load("res://aurora.gdshader")
	_air.material = look
	_air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_air.visible = false
	add_child(_air)


# --- Which event it is -------------------------------------------------------------------------------

## The event of a day and the night after it, or "".
func of_day(day: int) -> String:
	var all := data()
	if day < int(all["from_day"]) or _roll(day, 0) % 100 >= int(float(all["chance"]) * 100.0):
		return ""
	var year: Seasons = _world.seasons
	if year.is_on() and (day - 1) % Seasons.length() + 1 == int(Seasons.data()["feast_day"]):
		return ""   # that day is special already
	var winter: bool = year.is_on() and Seasons.names()[Seasons.of_day(day)] == "winter"
	var weights := {}
	var total := 0.0
	for kind: String in kinds():
		if day >= int(rule(kind).get("from_day", 0)):
			weights[kind] = float(rule(kind)["weight"]) * (float(rule(kind).get("winter", 1)) if winter else 1.0)
			total += weights[kind]
	var at := _roll(day, 1) % 1000 / 1000.0 * total
	for kind: String in weights:
		at -= weights[kind]
		if at < 0.0:
			return kind
	return ""


func _roll(day: int, salt: int) -> int:
	return WorldGenerator.cell_rand(_world.world_seed, Vector2i(day, 77), SALT + salt)


func is_running() -> bool:
	return enabled and GameSettings.events


## What is going on at this moment, or "".
func now() -> String:
	if forced != "":
		return forced
	if not is_running():
		return ""
	var kind := of_day(_world.clock.day)
	if kind == "":
		return ""
	if rule(kind)["night"]:
		return kind if _world.clock.is_night() else ""
	var hours: Array = rule(kind)["hours"]
	return kind if _world.clock.time >= float(hours[0]) and _world.clock.time < float(hours[1]) else ""


func is_on(kind: String) -> bool:
	return now() == kind


## A number of an event while it lasts, or `normal`.
func value(kind: String, what: String, normal: float = 1.0) -> float:
	return float(rule(kind)[what]) if is_on(kind) else normal


## Creative mode: an event now, whatever the day; "" goes back to what comes by itself.
func start(kind: String) -> void:
	forced = kind
	_falls_in = 3.0 if kind == "meteor" else -1.0
	_next_herd = 0.0
	_wait = 0.0


# --- As time goes by -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _world.is_over():
		advance(delta)


func advance(delta: float) -> void:
	var kind := now()
	if kind != _was:
		_was = kind
		_world.hud.set_event(kinds().find(kind))
		if kind != "" and _world.level == 0:
			_world.hud.toast(rule(kind)["say"], 5.0)
	_glow(delta, kind == "aurora")
	if kind == "meteor":
		_sparkle(delta)
	elif kind == "migration":
		_bring_herds(delta)
	if _falls_in > 0.0:
		_falls_in -= delta
		if _falls_in <= 0.0 and not drop_star():
			_falls_in = 0.3
	_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK
		_look(kind)


func _look(kind: String) -> void:
	if _owed:
		_owed = not drop_star(true)
	elif kind == "meteor" and forced == "" and GameState.star_day != _world.clock.day and _night() >= _hour():
		if drop_star():
			GameState.star_day = _world.clock.day
	for point: Dictionary in GameState.waypoints.duplicate():
		if point["name"] == MARK and _world._grid.has(point["cell"]) and _world.get_tile(point["cell"]) != TileDefs.id_of(STAR):
			Waypoints.remove(point)   # it has been dug up


## How much of the night is over, 0 to 1.
func _night() -> float:
	return fposmod(_world.clock.time - DayNight.NIGHT_START, 1.0) / fposmod(DayNight.NIGHT_END - DayNight.NIGHT_START, 1.0)


## When the star of tonight comes down.
func _hour() -> float:
	return float(rule("meteor")["from_hour"]) + _roll(_world.clock.day, 2) % 100 / 100.0 * float(rule("meteor")["spread"])


## You may have slept through it.
func at_dawn() -> void:
	var night: int = _world.clock.day - 1
	if is_running() and forced == "" and of_day(night) == "meteor" and GameState.star_day != night:
		GameState.star_day = night
		_owed = true


# --- Falling stars ----------------------------------------------------------------------------------------

func _sparkle(delta: float) -> void:
	_next_spark -= delta
	if _next_spark > 0.0:
		return
	var every: Array = rule("meteor")["every"]
	_next_spark = randf_range(every[0], every[1])
	if _sees_sky():
		var half := ViewZoom.half_view()
		var from := ViewZoom.centre_of(_world) + Vector2(randf_range(-0.6, 1.1) * half.x, -randf_range(0.2, 1.0) * half.y)
		_world.add_child(FallingStar.new(from, from + Vector2(-1.0, 0.55) * randf_range(60, 130), 0.5))


func _sees_sky() -> bool:
	return _world.level >= 0 and _world.weather.is_outside()


## One comes down somewhere around you. `quiet`: it did so a while ago. False: no room for it yet.
func drop_star(quiet: bool = false) -> bool:
	if is_instance_valid(_falling):
		return false
	var cell := _spot_for_star()
	if cell == NOWHERE:
		return false
	if quiet or not _sees_sky():
		land(cell)
		_world.hud.toast("A star fell while you slept. It is on your map" if quiet else "The ground shakes. A star fell, it is on your map", 5.0)
		return true
	var to: Vector2 = _world.cell_to_world(cell)
	var you: Vector2 = _world.player.position
	var way := you.direction_to(to)
	_falling = FallingStar.new(you - way * ViewZoom.half_view().x * 1.2 + Vector2(0, -ViewZoom.half_view().y * 1.1), to, 2.4, true)
	_falling.light = _world.lights.make_light(150.0, 0.8, FallingStar.GLOW)
	_falling.landed.connect(func() -> void:
		land(cell)
		_world.hud.toast("A star came down (%s). It is on your map" % Waypoints.bearing(Levels.flat(_world.world_to_cell(_world.player.position)), cell), 5.0))
	_world.add_child(_falling)
	return true


func _spot_for_star() -> Vector2i:
	var far: Array = rule("meteor")["tiles"]
	var here := Levels.flat(_world.world_to_cell(_world.player.position))
	for i in TRIES:
		var cell := here + Vector2i(Vector2.from_angle(randf() * TAU) * randf_range(far[0], far[1]))
		if _world.map != null:
			_world.map.ensure(cell)
		if _world._grid.has(cell) and _world.seasons._suits(cell, TileDefs.id_of(STAR)):
			return cell
	return NOWHERE


func land(cell: Vector2i) -> void:
	_world.set_place(cell, [_world.ground_type(cell), WorldData.NOTHING, TileDefs.id_of(STAR)])
	Waypoints.add(cell, MARK, "star", 3)
	_world.audio.play("boom")
	_world.impacts.shake(Impacts.HURT_SHAKE)
	var at: Vector2 = _world.cell_to_world(cell)
	for one: Creature in _world.creatures():
		if not one.is_dying() and one.level == 0 and one.position.distance_to(at) < 40.0:
			one.hurt(12, one.position - at)


# --- Northern lights -------------------------------------------------------------------------------------------

func _glow(delta: float, on: bool) -> void:
	lights = move_toward(lights, 1.0 if on and _sees_sky() and not _world.player.diving else 0.0, FADE * delta)
	_air.visible = lights > 0.0
	if not _air.visible:
		return
	var half := (ViewZoom.half_view() + Vector2(12, 12)).ceil()
	_air.position = (ViewZoom.centre_of(_world) - half).floor()
	_air.size = half * 2.0
	(_air.material as ShaderMaterial).set_shader_parameter("strength", lights)


# --- Herds on the move --------------------------------------------------------------------------------------------

func _bring_herds(delta: float) -> void:
	_next_herd -= delta
	if _next_herd > 0.0 or not _world.animals.enabled or _world.level != 0 or _world.player.diving:
		return
	var every: Array = rule("migration")["every"]
	_next_herd = randf_range(every[0], every[1]) if not bring_herd().is_empty() else AGAIN


## Which way they all go today.
func way() -> Vector2:
	return WAYS[_roll(_world.clock.day, 3) % WAYS.size()]


## A herd that comes into view on one side and leaves on the other.
func bring_herd() -> Array:
	var rules := rule("migration")
	if _world.animals.animals().filter(func(one: Animal) -> bool: return one.travels != Vector2.ZERO).size() > int(rules["most"]) / 2:
		return []
	var kinds_here: Array = data()["herds"].get(_world.biome_at(_world.world_to_cell(_world.player.position)), [])
	if kinds_here.is_empty():
		return []
	var who: Array = kinds_here.pick_random()
	var go := way()
	var half := ViewZoom.half_view()
	# as far back as the edge of the view is that way, and a bit
	var back := minf(half.x / maxf(0.01, absf(go.x)), half.y / maxf(0.01, absf(go.y))) + 50.0
	var start: Vector2 = ViewZoom.centre_of(_world) - go * back + go.orthogonal() * randf_range(-50, 50)
	var herd: Array = []
	for i in randi_range(rules["size"][0], rules["size"][1]):
		for attempt in 14:
			var spot := start + Vector2(randf_range(-76, 76), randf_range(-56, 56))
			if (spot - ViewZoom.centre_of(_world)).abs() < half:
				continue
			var one: Animal = _world.animals.spawn_at(_world.cell_on(spot, 0), who[0] if herd.is_empty() else who[1])
			if one != null:
				herd.append(one)
				one.herd = herd
				one.travels = go
				one.trek = float(rules["pace"])
				break
	return herd
