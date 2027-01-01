class_name Beacons
extends Node
## Old lighthouses out at sea (3.1, D-149). They stand on a rock among others that wreck boats, and
## their lamps went out long ago. Bring fuel and light one: it draws the sea around on your map,
## keeps sharks away and tells you where the next one is. Where they stand comes from the seed, so
## old worlds have them too; GameState.beacons holds the ones you lit. Pictures: tools/draw_docks.py.

const KIND := "sea lighthouse"
const SHEET := "res://assets/art/sea_lighthouse.png"
const CELL := Vector2i(112, 168)
const FOOT := 26                # px from the lower edge of the picture to the middle of the rock
const NOWHERE := Seabed.NOWHERE
const REGION := 96              # tiles: at most one in each
const CHANCE := 90              # percent
const ROOM := Rect2i(-9, -7, 19, 16)   # open sea around it
const BODY := Rect2(-45, -18, 90, 32)  # px that no boat gets through
const PICTURE := Rect2(-45, -128, 90, 142)
const REACH := 44.0             # px from that to your boat
const RING := [5.0, 9.0]        # tiles: other rocks around it
const LAMP := Vector2(0, -100)
const FUEL := {"resin": 6, "torch": 1}
const SHINES := 40              # tiles: no sharks
const SHOWS := 70.0             # tiles on your map
const TELLS := 4                # regions: how far it knows of others
const HAIL := 150.0             # px
const TRIES := 120              # spots it looks at in a region
const LOOK := 0.5               # seconds between two looks

var _world: Node2D
var _spots := {}                # region -> cell, or NOWHERE
var _shown := {}                # cell -> Sprite2D
var _lamps := {}                # cell -> [glow, beam]
var _hailed := {}               # cell -> true: you were told what it needs
var _look := 0.0
var _time := 0.0


func _init(world: Node2D) -> void:
	_world = world


# --- Where they stand --------------------------------------------------------------------------

static func region_of(cell: Vector2i) -> Vector2i:
	return Vector2i((Vector2(cell) / REGION).floor())


func spot_in(region: Vector2i) -> Vector2i:
	if not _spots.has(region):
		_spots[region] = _find(region)
	return _spots[region]


func _find(region: Vector2i) -> Vector2i:
	if _world.map == null or _roll(region, 71) % 100 >= CHANCE:
		return NOWHERE
	for i in TRIES:
		var room := REGION - 24
		var at := region * REGION + Vector2i(12 + _roll(region, 72 + i) % room, 12 + _roll(region, 272 + i) % room)
		if _is_sea(at) and not _has_wreck(at):
			return at
	return NOWHERE


func _roll(region: Vector2i, salt: int) -> int:
	return WorldGenerator.cell_rand(_world.world_seed, region, salt)


func _is_sea(at: Vector2i) -> bool:
	var generator: EndlessGenerator = _world.map.generator
	for x in range(ROOM.position.x, ROOM.end.x, 3):   # a quick look first
		for y in range(ROOM.position.y, ROOM.end.y, 3):
			if not generator.is_water(at + Vector2i(x, y)):
				return false
	return BuildTools.filled(ROOM).all(func(step: Vector2i) -> bool: return generator.is_water(at + step))


func _has_wreck(at: Vector2i) -> bool:
	for step in BuildTools.filled(Rect2i(-1, -1, 3, 3)):
		var ship: Vector2i = _world.seabed.wreck_in(Vector2i((Vector2(at) / Seabed.REGION).floor()) + step)
		if ship != NOWHERE and Vector2(ship - at).length() < 18.0:
			return true
	return false


## The one in the region of a cell. They stand well inside it, so nothing of one is in the next.
func near(cell: Vector2i) -> Vector2i:
	return spot_in(region_of(cell))


## Rocks lie around it, but the way in from the south is free.
func has_rocks(cell: Vector2i) -> bool:
	var at := near(cell)
	if at == NOWHERE:
		return false
	var off := cell - at
	return off.length() >= RING[0] and off.length() <= RING[1]


## No rock at its foot nor in the way in, so a boat can always come close.
func is_free(cell: Vector2i) -> bool:
	var at := near(cell)
	if at == NOWHERE:
		return false
	var off := cell - at
	return off.length() < RING[0] or (absi(off.x) < 4 and off.y > 0 and off.y < 12)


func is_in(at: Vector2) -> bool:
	var spot := near(_world.cell_on(at, 0)) if _world.map != null else NOWHERE
	return spot != NOWHERE and BODY.has_point(at - _world.cell_to_world(spot))


func is_lit(spot: Vector2i) -> bool:
	return GameState.beacons.has(spot)


## In the light of a lamp that burns?
func shines_on(cell: Vector2i) -> bool:
	return GameState.beacons.any(func(spot: Vector2i) -> bool: return Vector2(spot - Levels.flat(cell)).length() <= SHINES)


## The closest one, lit or not, without those in `but`.
func nearest(from: Vector2i, but: Array = [], far: int = 8) -> Vector2i:
	var best := NOWHERE
	for step in BuildTools.filled(Rect2i(-far, -far, far * 2 + 1, far * 2 + 1)):
		var spot := spot_in(region_of(from) + step)
		if spot != NOWHERE and not but.has(spot) and (best == NOWHERE or (spot - from).length_squared() < (best - from).length_squared()):
			best = spot
	return best


# --- Lighting one ----------------------------------------------------------------------------------

## The one you point at from close by, or NOWHERE.
func aimed(cell: Vector2i) -> Vector2i:
	if _world.level != 0 or _world.map == null or GameState.diving or not _world.player.boating:
		return NOWHERE
	var mouse: bool = _world.controls.mouse_aim
	var at: Vector2 = _world.get_global_mouse_position() if mouse else _world.cell_to_world(cell)
	for spot: Vector2i in _shown:
		var foot: Vector2 = _world.cell_to_world(spot)
		var body := Rect2(BODY.position + foot, BODY.size)
		var gap: Vector2 = (_world.player.position - _world.player.position.clamp(body.position, body.end)).abs() - _world.player.hull
		if gap.max(Vector2.ZERO).length() <= REACH and (PICTURE if mouse else BODY.grow(8)).has_point(at - foot):
			return spot
	return NOWHERE


func use(cell: Vector2i) -> bool:
	var spot := aimed(cell)
	if spot == NOWHERE:
		return false
	if is_lit(spot):
		_world.hud.toast("Its lamp burns. No shark comes into its light", 2.5)
	elif _world.boats.can_pay(FUEL):
		_world.boats.pay(FUEL)
		light(spot)
	else:
		_world.hud.toast("The lamp is out. It needs %s" % Boats.in_words(FUEL), 3.0)
	return true


func light(spot: Vector2i) -> void:
	GameState.beacons.append(spot)
	GameState.count("beacons")
	_dress(spot)
	_world.minimap.reveal_ring(spot, 0.0, SHOWS)
	_world.discoveries.note(spot, KIND, true)
	_world._gathering.give(DropTables.roll("lighthouse"), _world.player.position, true)
	_world.audio.play("chime")
	_world.effects.puff(spot)
	var next := nearest(spot, GameState.beacons, TELLS)
	if next == NOWHERE:
		_tell("The lamp burns again!")
		return
	_world.minimap.reveal_ring(next, 0.0, 6.0)
	_world.discoveries.note(next, KIND, false)
	_tell("The lamp burns again! Its keeper wrote of another, %s of here. It is on your map" % Waypoints.bearing(spot, next))


## A moment later, when what you found has been counted.
func _tell(what: String) -> void:
	var wait := create_tween()
	wait.tween_interval(1.5)
	wait.tween_callback(_world.hud.toast.bind(what, 6.0))


# --- What you see -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_look -= delta
	if _look <= 0.0:
		_look = LOOK
		refresh()
	var dark := CampfireLights.darkness(_world.clock.color)
	for spot: Vector2i in _shown:
		var s: Sprite2D = _shown[spot]
		s.visible = _world.sees(spot) and not GameState.diving
		s.region_rect.position.y = CELL.y if fmod(_time, 1.8) > 0.9 else 0
		var away: Vector2 = _world.player.position - s.position
		var hides := away.y < BODY.position.y and away.y > -120.0 and absf(away.x) < 32.0
		s.modulate.a = move_toward(s.modulate.a, 0.45 if hides else 1.0, delta * 4.0)
		if _lamps.has(spot):
			(_lamps[spot][0] as PointLight2D).energy = 0.9 * dark
			(_lamps[spot][1] as PointLight2D).energy = 1.1 * dark
			(_lamps[spot][1] as PointLight2D).enabled = dark > 0.05
			(_lamps[spot][1] as PointLight2D).rotation += Works.TURN * delta
		elif not is_lit(spot) and not _hailed.has(spot) and _world.player.boating and not GameState.diving and away.length() < HAIL:
			_hailed[spot] = true
			_world.hud.toast("An old lighthouse. Its lamp is out: right click it with %s" % Boats.in_words(FUEL), 4.0)


## Puts up the ones on the drawn part of the map and takes the others away.
func refresh() -> void:
	if _world.map == null:
		return
	for spot: Vector2i in _shown.keys():
		if not _world._chunks.is_drawn(spot):
			(_shown[spot] as Node).queue_free()
			_shown.erase(spot)
			_lamps.erase(spot)
	if _world.level != 0:
		return
	var here: Vector2i = Levels.flat(_world.world_to_cell(_world.player.position))
	var new := 1
	if not _shown.is_empty():   # soon you may ask for the next one
		_look_further(region_of(here))
	for step in BuildTools.filled(Rect2i(-1, -1, 3, 3)):
		var region := region_of(here) + step
		if step != Vector2i.ZERO and not _spots.has(region):
			if new == 0:
				continue   # one at a look, so it never stutters
			new -= 1
		var spot := spot_in(region)
		if spot == NOWHERE or not _world._chunks.is_drawn(spot):
			continue
		if not _shown.has(spot):
			_put_up(spot)
		if not GameState.found.has(spot) and _world.minimap.is_explored(spot):
			_world.discoveries.note(spot, KIND, false)
		elif GameState.found.has(spot) and Vector2(spot - here).length() < Discoveries.BEEN:
			GameState.found[spot]["been"] = true


func _look_further(from: Vector2i) -> void:
	for step in BuildTools.filled(Rect2i(-TELLS, -TELLS, TELLS * 2 + 1, TELLS * 2 + 1)):
		if not _spots.has(from + step):
			spot_in(from + step)
			return


func _put_up(spot: Vector2i) -> void:
	var s := Sprite2D.new()
	s.texture = load(SHEET)
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, CELL.x, CELL.y)
	s.offset = Vector2(0, FOOT - CELL.y / 2.0)
	s.position = _world.cell_to_world(spot)
	_world.add_child(s)
	_shown[spot] = s
	_dress(spot)


func _dress(spot: Vector2i) -> void:
	if not _shown.has(spot) or not is_lit(spot) or _lamps.has(spot):
		return
	var s: Sprite2D = _shown[spot]
	s.region_rect.position.x = CELL.x
	if _world.lights == null:
		return
	var glow: PointLight2D = _world.lights.make_light(150.0, 0.0, Color(1.0, 0.86, 0.6))
	glow.position = LAMP
	var beam := Works.make_beam()
	beam.position = Vector2(0, -24)
	s.add_child(glow)
	s.add_child(beam)
	_lamps[spot] = [glow, beam]


# --- In a save ----------------------------------------------------------------------------------------

static func to_rows() -> Array:
	return GameState.beacons.map(func(spot: Vector2i) -> Array: return [spot.x, spot.y])


static func from_rows(rows: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for row: Array in rows:
		out.append(Vector2i(int(row[0]), int(row[1])))
	return out
