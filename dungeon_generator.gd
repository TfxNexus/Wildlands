class_name DungeonGenerator
extends RefCounted
## The level of the dungeons (-4, D-167): solid rock, with at most one dungeon in each area of 64
## by 64 tiles. What leads to it lies somewhere above in the same area: the old crypt on the
## surface (surface_places.gd), a gate in the caves or one in the Deeps. Nothing else gets there:
## no shaft, lift or chasm.

const GEN := 21             # worlds from here on have them
const AREA := 64
const INSET := Vector2i(2, 4)
const TRIES := 80
const GATES := {Levels.CAVES: "TEMPLE_GATE", Levels.DEEPS: "VAULT_GATE"}

var chasms: Chasms          # none, but every level has one to ask
var cracks: Cracks
var places: CavePlaces
var _seed: int
var _caves: CaveGenerator
var _plans := {}            # area -> DungeonPlan, or null
var _gates := {}            # area -> cell in the caves or the Deeps, or null


func _init(world_seed: int, caves: CaveGenerator) -> void:
	_seed = world_seed
	_caves = caves
	var never := func(_cell: Vector2i) -> bool: return false
	chasms = Chasms.new(world_seed, never, func(_cell: Vector2i, _what: String) -> bool: return false)
	cracks = Cracks.new(world_seed, never, never)
	places = CavePlaces.new(world_seed, CaveRegions.DUNGEON_NAMES, region_at, never, never, func(_area: Vector2i) -> bool: return true)


static func area_of(cell: Vector2i) -> Vector2i:
	return Vector2i((Vector2(Levels.flat(cell)) / AREA).floor())


## The kind of dungeon an area has, or {}. Nothing says yet that there is a way to it.
func kind_in(area: Vector2i) -> Dictionary:
	if CaveGenerator.rules < GEN:
		return {}
	var roll := WorldGenerator.cell_rand(_seed, area, 4990) % 100
	for kind: Dictionary in DungeonPlan.kinds():
		roll -= int(kind["percent"])
		if roll < 0:
			return kind
	return {}


func plan_in(area: Vector2i) -> DungeonPlan:
	if not _plans.has(area):
		var kind := kind_in(area)
		_plans[area] = null if kind.is_empty() else DungeonPlan.new(_seed, area, kind, Levels.on(area * AREA + INSET, Levels.DUNGEONS))
	return _plans[area]


func tile_at(cell: Vector2i) -> int:
	var plan := plan_in(area_of(cell))
	return TileDefs.id_of(plan.tiles.get(cell, "CAVE_WALL") if plan != null else "CAVE_WALL")


## The look of the rock: a place in CaveRegions.DUNGEON_NAMES.
func region_at(cell: Vector2i) -> int:
	return maxi(0, CaveRegions.DUNGEON_NAMES.find(kind_in(area_of(cell)).get("region", "")))


# --- The gates -----------------------------------------------------------------------------------------

## The gate in the caves or the Deeps that leads to the dungeon of an area, or null.
func gate_in(area: Vector2i) -> Variant:
	if not _gates.has(area):
		_gates[area] = null
		var level := int(kind_in(area).get("from", 0))
		for i in TRIES if level < 0 else 0:
			var cell := Levels.on(area * AREA + Vector2i(6 + WorldGenerator.cell_rand(_seed, area, 4800 + i * 2) % (AREA - 12),
				6 + WorldGenerator.cell_rand(_seed, area, 4801 + i * 2) % (AREA - 12)), level)
			if _has_room(cell, level):
				_gates[area] = cell
				break
	return _gates[area]


## The tile of a gate, bare floor right around it, and "" everywhere else.
func gate_tile(cell: Vector2i) -> String:
	if CaveGenerator.rules < GEN:
		return ""
	var gate: Variant = gate_in(area_of(cell))
	if gate == null or Levels.of(gate) != Levels.of(cell) or maxi(absi(gate.x - cell.x), absi(gate.y - cell.y)) > 1:
		return ""
	return GATES[Levels.of(cell)] if gate == cell else "CAVE_FLOOR"


func _has_room(cell: Vector2i, level: int) -> bool:
	if level == Levels.DEEPS:
		return _caves.deeps.has_room_for_shaft(cell) and not _caves.deeps.core.is_near_shaft(cell)
	var shaft: Variant = _caves.deeps.shaft_in(DeepGenerator.region_of(cell))
	if shaft != null and maxi(absi(shaft.x - cell.x), absi(shaft.y - cell.y)) < 6:
		return false
	for x in range(-2, 3):
		for y in range(-2, 3):
			if not _caves.is_plain(cell + Vector2i(x, y)):
				return false
	return true
