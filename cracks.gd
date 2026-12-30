class_name Cracks
extends RefCounted
## Where the rock of the caves and the Deeps is cracked (2.7, D-125): small patches in walls that
## face you, from the seed alone. One of these for each level. What happens there: cave_ins.gd.

const TILE := "CRACKED_ROCK"
const AREA := 15           # tiles: at most one patch in each
const PERCENT := 50
const EDGE := 3            # tiles from the border of that area, so patches never touch
const TRIES := 40
const AROUND: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i(-1, -1), Vector2i(1, -1)]

var _seed: int
var _is_rock: Callable     # cell -> plain rock, with nothing in it?
var _is_floor: Callable    # cell -> bare floor?
var _patches := {}         # area -> {cell: true}


func _init(world_seed: int, is_rock: Callable, is_floor: Callable) -> void:
	_seed = world_seed
	_is_rock = is_rock
	_is_floor = is_floor


static func area_of(cell: Vector2i) -> Vector2i:
	return Vector2i((Vector2(cell) / AREA).floor())


func has(cell: Vector2i) -> bool:
	return CaveGenerator.rules >= Chasms.GEN and Levels.is_cave(cell) and patch_of(area_of(cell)).has(cell)


## The cracked cells of an area; none in many.
func patch_of(area: Vector2i) -> Dictionary:
	if not _patches.has(area):
		if _patches.size() > 4000:
			_patches.clear()
		_patches[area] = _find(area)
	return _patches[area]


func _find(area: Vector2i) -> Dictionary:
	if WorldGenerator.cell_rand(_seed, area, 300) % 100 >= PERCENT:
		return {}
	for i in TRIES:
		var cell := area * AREA + Vector2i.ONE * EDGE + Vector2i(WorldGenerator.cell_rand(_seed, area, 301 + i * 2) % (AREA - 2 * EDGE),
			WorldGenerator.cell_rand(_seed, area, 302 + i * 2) % (AREA - 2 * EDGE))
		if not _is_rock.call(cell) or not _is_floor.call(cell + Vector2i.DOWN) or not _is_floor.call(cell + Vector2i.DOWN * 2):
			continue
		var patch := {cell: true}
		for step in AROUND:
			if _is_rock.call(cell + step) and WorldGenerator.cell_rand(_seed, cell + step, 303) % 100 < 90:
				patch[cell + step] = true
		if patch.size() >= 3:
			return patch
	return {}
