class_name Currents
extends Node2D
## Currents in the open sea (3.1, D-149): bands of moving water that carry a raft, a boat or a diver
## along. Everything comes from the seed. White lines on the water show where they go. With a rod in
## your hand, in a menu and near docks you lie at anchor.

const WIDE := 0.055             # of the noise: how broad a band is
const STRONG := 0.7             # times walking speed, in the middle of a band
const UNDER := 0.5              # of that for divers
const CALM := 4                 # tiles round a dock where nothing flows
const LINES := 130
const TRAIL := 15               # points of a line
const STEP := 2.0               # px between them
const FAR := Vector2(360, 220)  # px from you where lines are drawn
const COLOUR := Color(0.86, 0.96, 1.0)

var _world: Node2D
var _noise := FastNoiseLite.new()
var _still := {}                # cell -> true where nothing can flow
var _lines: Array[Dictionary] = []   # {"points", "age", "life"}


func _init(world: Node2D) -> void:
	_world = world
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_octaves = 1
	_noise.seed = world.world_seed + 34
	_noise.frequency = 0.013
	_world.tile_changed.connect(func(_cell: Vector2i, _old: int, _new: int) -> void: _still.clear())


## Where the water goes, and how fast: 1 is walking speed. The bands follow the lines of equal
## height of a noise, so they wind along without an end.
func flow(at: Vector2) -> Vector2:
	if _world.map == null:
		return Vector2.ZERO
	var spot := at / 16.0
	var strength := 1.0 - absf(_noise.get_noise_2dv(spot)) / WIDE
	if strength <= 0.0 or _is_still(_world.cell_on(at, 0)):
		return Vector2.ZERO
	var slope := Vector2(_noise.get_noise_2d(spot.x + 1.0, spot.y) - _noise.get_noise_2d(spot.x - 1.0, spot.y),
		_noise.get_noise_2d(spot.x, spot.y + 1.0) - _noise.get_noise_2d(spot.x, spot.y - 1.0))
	return slope.orthogonal().normalized() * STRONG * minf(1.0, strength * 2.0)


func _is_still(cell: Vector2i) -> bool:
	if not _still.has(cell):
		if _still.size() > 6000:
			_still.clear()
		_still[cell] = _world.get_tile(cell) != _world.T.WATER or _world.water_depth(cell) <= Seabed.ROCK_DEPTH or _world.seabed.is_bank(cell) \
			or not _world.seabed.is_sea(cell) or _has_dock(cell)
	return _still[cell]


func _has_dock(cell: Vector2i) -> bool:
	for x in range(-CALM, CALM + 1):
		for y in range(-CALM, CALM + 1):
			if Docks.is_dock(_world, cell + Vector2i(x, y)):
				return true
	return false


## What carries you now, in times walking speed.
func push() -> Vector2:
	var player: Player = _world.player
	if _world.level != 0 or not player.boating or _world.fishing.active or ItemDefs.tool_kind(_world.inventory.held()) == "fish":
		return Vector2.ZERO
	return flow(player.position) * (UNDER if player.diving else 1.0)


## The middle of a current in open sea, for creative mode.
func nearest(from: Vector2i) -> Vector2i:
	for ring in range(0, 120):
		for i in maxi(1, ring * 6):
			var at := from + Vector2i((Vector2.from_angle(TAU * i / (ring * 6.0)) * ring * 6.0).round() if ring > 0 else Vector2.ZERO)
			if _world.map != null and absf(_noise.get_noise_2d(at.x, at.y)) < WIDE * 0.2 and _world.map.generator.is_water(at) \
					and not _world.seabed.is_bank(at) and _world.seabed._is_open_sea(at) and _runs_on(_world.cell_to_world(at)):
				return at
	return Seabed.NOWHERE


## Does it go on for a while from here?
func _runs_on(at: Vector2) -> bool:
	for i in 24:
		var way := flow(at)
		if way.length() < STRONG * 0.5:
			return false
		at += way.normalized() * 10.0
	return true


func _process(delta: float) -> void:
	if _world.level != 0 or _world.map == null:
		visible = false
		return
	visible = true
	var middle: Vector2 = ViewZoom.centre_of(_world)
	for i in 24:
		if _lines.size() >= LINES:
			break
		var at := middle + Vector2(randf_range(-FAR.x, FAR.x), randf_range(-FAR.y, FAR.y))
		if flow(at).length() > 0.25:
			_lines.append({"points": [at], "age": 0.0, "life": randf_range(1.4, 2.6)})
	for line in _lines:
		line["age"] += delta
		var points: Array = line["points"]
		var at: Vector2 = line.get("at", points[0])
		at += flow(at) * Player.SPEED * delta
		line["at"] = at
		if at.distance_to(points[0]) >= STEP:
			points.push_front(at)
			if points.size() > TRAIL:
				points.pop_back()
	_lines = _lines.filter(func(line: Dictionary) -> bool: return line["age"] < line["life"] and (line["at"] - middle).abs() < FAR * 1.3)
	queue_redraw()


func _draw() -> void:
	for line in _lines:
		var age: float = line["age"] / line["life"]
		var shine := 0.75 * sin(PI * age)
		var points: Array = line["points"]
		for i in points.size():
			var thin := 1.0 - i / float(TRAIL)
			draw_rect(Rect2((points[i] as Vector2).floor(), Vector2(2, 1)), Color(COLOUR, shine * thin))
