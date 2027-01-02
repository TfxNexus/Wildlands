class_name GroundBlocks
extends RefCounted
## Ground you carry and lay (2.3): which block each ground gives, laying blocks, and water
## that runs into pits. Digging itself is in digging.gd. In data/tiles.json, "block" is the
## item a ground gives and "soil" the three blocks below it, from the top down.
##
## GameState.laid remembers every cell where a block was laid, with the blocks that lie
## below its surface, deepest first. So what you put in a hole is what you dig out again.

const FLOW := 7            # tiles that water runs from a natural sea or pond
const FLOODS: Array[String] = ["DIG_2", "DIG_3"]  # pits deep enough for water
const DEFAULT_SOIL := ["dirt_block", "dirt_block", "dirt_block"]

const CREEP_TICK := 5.0    # seconds between two looks at where grass can grow

static var _grounds := {}  # item id -> tile name

var _world: Node2D
var _waiting := {}         # pits with someone in them: the water comes when they step out
var _told_water := false
var _creep_wait := 0.0


func _init(world: Node2D) -> void:
	_world = world


# --- Which block is which -----------------------------------------------------------

static func is_block(id: String) -> bool:
	if _grounds.is_empty():
		for tile in TileDefs.names():
			var block: String = TileDefs.get_def(TileDefs.id_of(tile)).get("block", "")
			if block != "" and not _grounds.has(block):   # black sand gives sand too, but sand comes first
				_grounds[block] = tile
	return _grounds.has(id)


static func ground_of(id: String) -> int:
	return TileDefs.id_of(_grounds[id]) if is_block(id) else -1


## The block digging brings up. Takes laid blocks off the pile.
func dig_out(cell: Vector2i) -> String:
	var id := next_block(cell)
	if not TileDefs.get_def(_world.get_tile(cell)).has("block"):
		GameState.laid.get(cell, []).pop_back()
	return id


## The tool that digs this ground: "mine" for stone and ice, "dig" for everything softer.
func tool_for(cell: Vector2i) -> String:
	return TileDefs.get_def(ground_of(next_block(cell))).get("dig_tool", "dig")


## The block that comes up next.
func next_block(cell: Vector2i) -> String:
	var def := TileDefs.get_def(_world.get_tile(cell))
	if def.has("block"):
		return def["block"]
	var pile: Array = GameState.laid.get(cell, [])
	if not pile.is_empty():
		return pile.back()
	var natural := TileDefs.get_def(_world.digging.ground_before(cell))
	return natural.get("soil", DEFAULT_SOIL)[int(def["dig"])]


# --- Laying -------------------------------------------------------------------------

## "" if this block can go on a cell, otherwise why not.
func why_not(id: String, cell: Vector2i) -> String:
	if Levels.is_dungeon(cell) and not GameState.creative:
		return Building.NOT_IN_DUNGEONS
	var type: int = _world.get_tile(cell)
	var def := TileDefs.get_def(type)
	if _world.heights.is_slope(cell):
		return "Not on a slope"
	if def.has("chasm") and not def.has("span"):
		return "Far too deep to fill"
	if def.has("bridge") or def.has("span"):
		return "Not on a bridge"
	if not _world.in_bounds(cell) or _world.landmarks.blocks(cell):
		return "Something is in the way"
	if type == _world.T.WATER or def.has("dig") or def.has("hazard") or type == _world.T.CAVE_FLOOR:
		return ""
	if not def.has("block"):
		return "Something is in the way"
	if def["block"] == id:
		return "That is already here"
	if not Crafting.costless and not ItemDefs.owns_tool(tool_for(cell), _world.inventory):
		return "You need a %s to swap this ground" % Digging.TOOLS[tool_for(cell)]
	return ""


## Lays one block. On dug earth it fills one step, on water it makes land, and on open
## ground it takes the place of what is there, which you get back.
func lay(id: String, cell: Vector2i) -> bool:
	if why_not(id, cell) != "":
		return false
	if not Crafting.costless and not _world.inventory.remove(id, 1):
		return false
	var type: int = _world.get_tile(cell)
	var def := TileDefs.get_def(type)
	var pile: Array = GameState.laid.get(cell, [])
	if Levels.of(cell) == 0:  # in there a block just lies on the rock
		GameState.laid[cell] = pile
	_world.effects.clear(cell)
	_world.regrow_timers.erase(cell)
	if int(def.get("dig", 0)) > 0:
		pile.append(id)
		if type == _world.T.DUG_HOLE:
			_world.digging.close_below(cell)
		_world.set_tile(cell, TileDefs.id_of("DIG_%d" % int(def["dig"])))
	else:
		if def.has("block") and not Crafting.costless:
			_give(def["block"], cell)
		_world.set_tile(cell, ground_of(id))
	_world.effects.puff(cell)
	_world.audio.play("chop")
	return true


func _give(id: String, cell: Vector2i) -> void:
	_world._gathering.give([{"item": id, "min": 1, "max": 1}], _world.cell_to_world(cell))


# --- Grass ---------------------------------------------------------------------------

## Grass creeps from a neighbour over bare dirt. Not in caves or rooms, nor under a path.
## Only in the loaded part of the map. `delta` can be a whole night.
func creep(delta: float) -> void:
	_creep_wait += delta
	if _creep_wait < CREEP_TICK:
		return
	var chance := 1.0 - exp(-_creep_wait / Balance.num("ground", "creep_seconds"))
	_creep_wait = 0.0
	var grown := {}
	for cell: Vector2i in _world.data.places:
		# "tiles" is only the loaded part: get_tile() would load the map around every old place
		if int(_world.data.tiles.get(cell, 0)) != _world.T.DIRT \
				or Levels.of(cell) != 0 or randf() >= chance or not _world.landmarks.homes.owner_of(cell).is_empty():   # fields stay
			continue
		var around: Array = _world.DIRS4.map(func(step: Vector2i) -> int: return _world.ground_type(cell + step)) \
			.filter(func(type: int) -> bool: return TileDefs.get_def(type).get("creeps", false))
		if not around.is_empty() and not _world.building.is_enclosed(cell):
			grown[cell] = around.pick_random()
	for cell: Vector2i in grown:
		_world.set_tile(cell, grown[cell])


# --- Water --------------------------------------------------------------------------

## Lets water into a pit, and from there into the pits beside it.
func flood(start: Vector2i) -> void:
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		if _world.get_tile(cell) != _world.T.WATER:
			if not _is_pit(cell) or not _is_fed(cell):
				continue
			if _is_occupied(cell):
				_waiting[cell] = true
				continue
			GameState.laid.erase(cell)
			_world.effects.clear(cell)
			_world.set_tile(cell, _world.T.WATER)
			if not _told_water:
				_told_water = true
				_world.hud.toast("Water runs into the pit", 2.0)
		for step: Vector2i in _world.DIRS4:
			if _is_pit(cell + step):
				queue.append(cell + step)


## Call every frame: water reaches the pits that people have stepped out of.
func update() -> void:
	for cell: Vector2i in _waiting.keys():
		if not _is_occupied(cell):
			_waiting.erase(cell)
			flood(cell)


func _is_pit(cell: Vector2i) -> bool:
	return TileDefs.get_def(_world.get_tile(cell))["name"] in FLOODS


## True if natural water is at most FLOW tiles away through water.
func _is_fed(cell: Vector2i) -> bool:
	var ring: Array[Vector2i] = [cell]
	var seen := {cell: true}
	for distance in FLOW:
		var next_ring: Array[Vector2i] = []
		for at in ring:
			for step: Vector2i in _world.DIRS4:
				var next: Vector2i = at + step
				if seen.has(next) or _world.get_tile(next) != _world.T.WATER:
					continue
				if _world.original_tile(next) == _world.T.WATER:
					return true
				seen[next] = true
				next_ring.append(next)
		ring = next_ring
	return false


func _is_occupied(cell: Vector2i) -> bool:
	if _world.world_to_cell(_world.player.position) == cell:
		return true
	return _world.creatures().any(func(c: Node2D) -> bool: return _world.cell_of(c) == cell)
