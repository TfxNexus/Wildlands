class_name Chasms
extends RefCounted
## What cuts through the rock of the caves and the Deeps (2.7, D-119): rivers that wind along with
## banks on both sides, chasms, and the old bridges over them. Like all land it comes from the
## seed alone. One of these for each level.

const GEN := 13            # worlds from here on have them
const RIVER := 0.034       # half the width of a river, in noise
const BANK := 0.036        # of the floor beside it
const CHASM := 0.085       # half the width of a chasm in its middle; it narrows to nothing
const RIM := 0.05
const APART := 0.13        # a chasm keeps this far from a river
const BRIDGE_AREA := 18    # tiles: at most one old bridge in every second one
const BRIDGE_EDGE := 3     # tiles from the border of that area to look for a place
const BRIDGE_TRIES := 24
const LONGEST := 9         # tiles of an old bridge
const NOTHING := ""        # what at() says of a cell that none of this touches
const FLOOR := "CAVE_FLOOR"

var _seed: int
var _river: FastNoiseLite
var _crack: FastNoiseLite
var _where: FastNoiseLite
var _is_floor: Callable    # cell -> can you stand there, bridges aside?
var _wanted: Callable      # (cell, "WATER" or "CHASM") -> does this part of the level have them?
var _bridges := {}         # area -> {cell: tile name}
var _known := {}           # cell -> at()


func _init(world_seed: int, is_floor: Callable, wanted: Callable) -> void:
	_seed = world_seed
	_is_floor = is_floor
	_wanted = wanted
	_river = WorldGenerator._noise(world_seed + 71, 0.0055)
	_river.fractal_octaves = 2
	_crack = WorldGenerator._noise(world_seed + 72, 0.013)
	_crack.fractal_octaves = 2
	_where = WorldGenerator._noise(world_seed + 73, 0.014)
	_where.fractal_octaves = 1


## "WATER", "CHASM", the floor beside them, or NOTHING.
func at(cell: Vector2i) -> String:
	if CaveGenerator.rules < GEN:
		return NOTHING
	if not _known.has(cell):
		if _known.size() > 40000:
			_known.clear()
		_known[cell] = _find(cell)
	return _known[cell]


func is_gap(cell: Vector2i) -> bool:
	return at(cell) in ["WATER", "CHASM"]


func _find(cell: Vector2i) -> String:
	var river := absf(_river.get_noise_2d(cell.x, cell.y))
	if river < RIVER + BANK and _wanted.call(cell, "WATER"):
		return "WATER" if river < RIVER else FLOOR
	if river < APART:
		return NOTHING
	var half := CHASM * smoothstep(0.12, 0.4, _where.get_noise_2d(cell.x, cell.y))
	if half < 0.012:
		return NOTHING
	var crack := absf(_crack.get_noise_2d(cell.x, cell.y))
	if crack < half + RIM and _wanted.call(cell, "CHASM"):
		return "CHASM" if crack < half else FLOOR
	return NOTHING


## The tile of an old bridge on this cell, or "".
func bridge_at(cell: Vector2i) -> String:
	if not is_gap(cell):
		return ""
	var area := Vector2i((Vector2(cell) / BRIDGE_AREA).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			var tile: String = _bridge_of(area + Vector2i(x, y)).get(cell, "")
			if tile != "":
				return tile
	return ""


func _bridge_of(area: Vector2i) -> Dictionary:
	if not _bridges.has(area):
		_bridges[area] = {}
		for i in BRIDGE_TRIES if posmod(area.x + area.y, 2) == 0 else 0:
			var cell := area * BRIDGE_AREA + Vector2i.ONE * BRIDGE_EDGE + Vector2i(WorldGenerator.cell_rand(_seed, area, 200 + i * 2), WorldGenerator.cell_rand(_seed, area, 201 + i * 2)) % (BRIDGE_AREA - 2 * BRIDGE_EDGE)
			if not is_gap(cell):
				continue
			var east := _across(cell, Vector2i.RIGHT)
			var south := _across(cell, Vector2i.DOWN)
			var best := east if south.is_empty() or (not east.is_empty() and east.size() <= south.size()) else south
			var whole := Rect2i(area * BRIDGE_AREA, Vector2i.ONE * BRIDGE_AREA)
			if best.is_empty() or not whole.has_point(best[0]) or not whole.has_point(best[-1]):   # so no two meet
				continue
			for one in best:
				_bridges[area][one] = tile_for(at(one), Vector2i.RIGHT if best == east else Vector2i.DOWN)
			break
	return _bridges[area]


static func tile_for(over: String, way: Vector2i) -> String:
	return ("RIVER_BRIDGE" if over == "WATER" else "CHASM_BRIDGE") + ("" if way.x != 0 else "_NS")


## All cells from edge to edge through this one, or [] if it is too far or there is no floor.
func _across(cell: Vector2i, way: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	while is_gap(cell - way) and cells.size() <= LONGEST:
		cell -= way
		cells.append(cell)   # only to count
	var first := cell
	cells.clear()
	while is_gap(cell) and cells.size() <= LONGEST:
		cells.append(cell)
		cell += way
	if cells.size() < 2 or cells.size() > LONGEST or not _is_floor.call(first - way) or not _is_floor.call(cell):
		return []
	return cells
