class_name CaveKinds
extends RefCounted
## Which kind of cave is where (2.7, D-117): most of what lies above decides, so ice caves are
## under snow and root caves under forest. The generator asks it for plants and ore, and
## cave_regions.gd for the look.

const UNDER := {"mountains": 0, "grassland": 0, "forest": 1, "snow": 2, "desert": 3, "swamp": 4, "beach": 5, "water": 5}
const WEIGHT: Array[int] = [6, 11, 6, 6, 14, 4]   # forest and swamp lie in small pieces between sea and rock
const AREA := 8        # tiles that share one kind
const REACH := 3       # areas each way that have a say: the land changes too often for a cave to copy it
const JITTER := 5.0    # tiles that the border between two kinds strays

var _land_at: Callable   # cell of the surface -> tile id
var _areas := {}   # area -> kind
var _lands := {}   # area -> the kind its own middle asks for, -1 for none
var _known := {}   # cell of the surface -> kind
var _stray_x: FastNoiseLite
var _stray_y: FastNoiseLite


func _init(world_seed: int, land_at: Callable) -> void:
	_land_at = land_at
	_stray_x = WorldGenerator._noise(world_seed + 61, 0.09)
	_stray_y = WorldGenerator._noise(world_seed + 62, 0.09)


## The kind of cave below (or at) a cell: a place in CaveRegions.NAMES.
func at(cell: Vector2i) -> int:
	cell = Levels.flat(cell)
	if not _known.has(cell):
		if _known.size() > 40000:
			_known.clear()
		var spot := Vector2(cell) + Vector2(_stray_x.get_noise_2d(cell.x, cell.y), _stray_y.get_noise_2d(cell.x, cell.y)) * JITTER * 2.0
		_known[cell] = _area(Vector2i((spot / AREA).floor()))
	return _known[cell]


## What most of the land above an area is.
func _area(area: Vector2i) -> int:
	if not _areas.has(area):
		var votes: Array[int] = []
		votes.resize(WEIGHT.size())
		votes.fill(0)
		for x in range(-REACH, REACH + 1):
			for y in range(-REACH, REACH + 1):
				var land := _land(area + Vector2i(x, y))
				if land >= 0:
					votes[land] += WEIGHT[land]
		_areas[area] = votes.find(votes.max())
	return _areas[area]


func _land(area: Vector2i) -> int:
	if not _lands.has(area):
		var tile: int = _land_at.call(area * AREA + Vector2i.ONE * (AREA / 2))
		_lands[area] = UNDER.get(TileDefs.get_def(tile).get("biome", ""), -1)
	return _lands[area]
