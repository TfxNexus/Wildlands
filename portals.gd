class_name Portals
extends Node2D
## Portals between places you have built (3.5, D-168). Right click on one opens the list of all others
## (portal_menu.gd); choose one, stand still for a moment, and you step out of it. One portal alone
## sleeps. Each has a name and a colour in GameState.portals: cell -> {"name", "colour"}.

const TILE := "PORTAL"
const NAME_MAX := 20
const FRAME := Vector2(48, 64)     # of portal.png, one row per colour
const ASLEEP := 6                  # the row after the colours
## The same as in tools/draw_portal.py: dark, middle and light.
const COLOURS: Array[Array] = [
	[Color("3a2080"), Color("9464f0"), Color("f4e8ff")], [Color("104878"), Color("3cb4ec"), Color("eafcff")],
	[Color("14583a"), Color("4cc87c"), Color("eefff0")], [Color("7c2c08"), Color("f08c28"), Color("fff6d4")],
	[Color("781430"), Color("ec5478"), Color("fff0f0")], [Color("6c5c18"), Color("dcc848"), Color("fffff0")]]
const LAYERS: Array[String] = ["Surface", "Caves", "Deeps", "Core", "Dungeon"]
const STEP_AWAY := 5.0             # px: further than this and you have changed your mind
const SPARKS := 14

var going: Variant = null          # the cell of the portal you are on your way to

var _world: Node2D
var _left := 0.0
var _from := Vector2.ZERO
var _health := 0.0


func _init(world: Node2D) -> void:
	_world = world
	z_index = 2
	world.tile_changed.connect(_on_tile_changed)


static func seconds() -> float:
	return Balance.num("portals", "seconds")


static func is_portal(tile: int) -> bool:
	return tile == TileDefs.id_of(TILE)


static func are_awake() -> bool:
	return GameState.portals.size() > 1


## Its row in portal.png.
static func row(cell: Vector2i) -> int:
	return int(GameState.portals[cell]["colour"]) if are_awake() and GameState.portals.has(cell) else ASLEEP


static func is_lit(cell: Vector2i) -> bool:
	return row(cell) != ASLEEP


static func light(cell: Vector2i) -> Color:
	return COLOURS[row(cell)][1]


## Why there can't be one on this cell, or "".
static func problem(cell: Vector2i) -> String:
	return "Not inside a hill or upstairs" if Levels.of(cell) > 0 else ""


## All others, the nearest first.
static func others(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.assign(GameState.portals.keys().filter(func(one: Vector2i) -> bool: return one != cell))
	var here := Levels.flat(cell)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (Levels.flat(a) - here).length_squared() < (Levels.flat(b) - here).length_squared())
	return out


## "Caves, 120 NE"
static func where(cell: Vector2i, from: Vector2i) -> String:
	var way := Waypoints.bearing(from, cell)
	return "%s, %s" % [LAYERS[-Levels.layer(cell)], way if way != "here" else "right above" if Levels.layer(cell) > Levels.layer(from) else "right below"]


# --- Built and taken down ---------------------------------------------------------------------------

func _on_tile_changed(cell: Vector2i, _was: int, now: int) -> void:
	if _world.creative != null and _world.creative.rooms.inside:
		return   # only on show (showrooms.gd)
	var known := GameState.portals.has(cell)
	if is_portal(now) == known:
		return
	var before := are_awake()
	if known:
		GameState.portals.erase(cell)
	else:
		GameState.portals[cell] = {"name": _name_for(cell), "colour": _colour_for()}
	if are_awake() != before:
		for one: Vector2i in GameState.portals:
			if one != cell:
				_world.redraw(one)
	if not known:
		_world.redraw(cell)   # it was drawn before it had a colour
		_world.hud.toast("The portals wake up. Right click one to travel" if are_awake() and not before
			else "It sleeps. Build a second portal somewhere else to wake it" if not before else "Right click it to travel", 4.0)


## The settlement it is on or the land around it, with a number if that is taken.
func _name_for(cell: Vector2i) -> String:
	var town := Settlement.at(cell) if Levels.layer(cell) == 0 else Settlement.NONE
	var named: String = GameState.settlements[town]["name"] if town != Settlement.NONE \
		else String(_world.biome_at(cell)).capitalize() if Levels.layer(cell) == 0 else LAYERS[-Levels.layer(cell)]
	named = named.left(NAME_MAX - 3) if named != "" else "Portal"
	var taken := GameState.portals.values().map(func(one: Dictionary) -> String: return one["name"])
	var number := 1
	var out := named
	while out in taken:
		number += 1
		out = "%s %d" % [named, number]
	return out


## The colour that the fewest have.
func _colour_for() -> int:
	var many := []
	for i in COLOURS.size():
		many.append(GameState.portals.values().filter(func(one: Dictionary) -> bool: return one["colour"] == i).size())
	return many.find(many.min())


func rename(cell: Vector2i, to: String) -> void:
	var named := to.strip_edges().left(NAME_MAX)
	if named != "" and GameState.portals.has(cell):
		GameState.portals[cell]["name"] = named


func paint(cell: Vector2i, colour: int) -> void:
	if GameState.portals.has(cell):
		GameState.portals[cell]["colour"] = clampi(colour, 0, COLOURS.size() - 1)
		_world.redraw(cell)


# --- Travelling ---------------------------------------------------------------------------------------

## Right click. Returns true if this was one.
func interact(cell: Vector2i) -> bool:
	if not is_portal(_world.get_tile(cell)) or not GameState.portals.has(cell):
		return false
	_world.portal_menu.open(cell)
	return true


## Why you can't leave now, or "".
func why_not() -> String:
	if _world.bosses.alive():
		return "Not while a boss is after you"
	if _world.player.boating:
		return "Get out of the boat first"
	return ""


## You stand still for a moment, and then you are there.
func go(to: Vector2i) -> void:
	if why_not() != "":
		_world.hud.toast(why_not(), 2.0)
		return
	if not GameState.portals.has(to):
		return
	going = to
	_left = seconds()
	_from = _world.player.position
	_health = _world.stats.health
	_world.audio.play("chime", 0.7)


func stop(why: String) -> void:
	going = null
	queue_redraw()
	if why != "":
		_world.hud.toast(why, 1.5)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if going == null:
		return
	if _world.is_over() or _world.player.dead or not GameState.portals.has(going):
		stop("")
	elif _world.stats.health < _health - 1.0:
		stop("You were hit. The portal let go of you")
	elif _world.player.position.distance_to(_from) > STEP_AWAY:
		stop("You stepped away")
	else:
		_left -= delta
		queue_redraw()
		if _left <= 0.0:
			_arrive()


func _arrive() -> void:
	var to: Vector2i = going
	going = null
	queue_redraw()
	_world.caves.arrive(to + Vector2i.DOWN)
	_world.audio.play("chime", 1.2)
	_world.effects.puff(_world.world_to_cell(_world.player.position))
	_world.hud.toast(String(GameState.portals[to]["name"]), 2.0)


## Sparks in the colour of the place you go to close in on you.
func _draw() -> void:
	if going == null:
		return
	var done := 1.0 - _left / seconds()
	var colours: Array = COLOURS[int(GameState.portals[going]["colour"])]
	var middle: Vector2 = _world.player.position + Vector2(0, -8)
	for i in SPARKS:
		var way := TAU * i / SPARKS + done * 5.0
		var far := lerpf(26.0, 5.0, done) + (4.0 if i % 2 else 0.0)
		var at := (middle + Vector2(cos(way), sin(way) * 0.8) * far).round()
		var big := 2.0 if i % 2 else 3.0
		draw_rect(Rect2(at - Vector2.ONE, Vector2.ONE * (big + 2.0)), Color(colours[0], minf(1.0, done * 4.0)))
		draw_rect(Rect2(at, Vector2.ONE * big), Color(colours[1] if i % 2 else colours[2], minf(1.0, done * 4.0)))


# --- Trying it out (creative mode) ----------------------------------------------------------------------

## One beside you and one where your game began, or further on if that is here. False without room.
func make_pair(here: Vector2i) -> bool:
	var start: Vector2i = Levels.flat(_world.world_to_cell(_world._find_spawn()))
	if (start - Levels.flat(here)).length() < 20.0:
		start += Vector2i(40, 0)
	var spots := [_room_near(here, 6), _room_near(start, 30)]
	if spots.has(null):
		return false
	for spot: Vector2i in spots:
		_world.set_tile(spot, TileDefs.id_of(TILE))
	return true


func _room_near(cell: Vector2i, reach: int) -> Variant:
	for far in range(2, reach):
		for step: Vector2i in BuildTools.filled(Rect2i(-far, -far, far * 2 + 1, far * 2 + 1)):
			if maxi(absi(step.x), absi(step.y)) == far and BuildTools.filled(Rect2i(-1, -1, 3, 3)).all(func(by: Vector2i) -> bool:
					return _world.is_open(_world.heights.real(cell + step + by)) and Levels.of(_world.heights.real(cell + step + by)) <= 0):
				return cell + step
	return null


# --- Saving -----------------------------------------------------------------------------------------------

## [x, y, level, name, colour] each.
static func to_rows() -> Array:
	return GameState.portals.keys().map(func(cell: Vector2i) -> Array:
		return Levels.to_row(cell) + [GameState.portals[cell]["name"], GameState.portals[cell]["colour"]])


## Only those that still stand in `places`.
static func from_rows(rows: Array, places: Dictionary) -> Dictionary:
	var found := {}
	for row: Array in rows:
		var cell := Levels.from_row(row)
		if places.has(cell) and is_portal(int(places[cell][WorldData.OBJECT])):
			found[cell] = {"name": String(row[3]).left(NAME_MAX), "colour": clampi(int(row[4]), 0, COLOURS.size() - 1)}
	return found
