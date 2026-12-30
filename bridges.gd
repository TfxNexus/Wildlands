class_name Bridges
extends RefCounted
## Rope bridges (2.5, D-098). A deck is a place of its own above the ground: on level k you
## walk at height k - 1, just as inside a hill, so nothing below it changes and you can walk,
## sail and build under it. A bridge goes straight from edge to edge, over lower ground or
## water, and is put up and taken down as a whole. Heights.decks knows every tile of it.

const LONGEST := 16         # tiles
const SHEET := 48           # px, a cell of bridges.png; the tile is its middle
const CLIFF := 2            # tiles of screen that one level is high: where the shadow falls
const FADED := 0.4          # of a bridge you are under
const ON_DECK := 2          # z_index of whoever is on one: above the deck, below its front rope

## A bridge that could be built.
class Plan:
	var cells: Array[Vector2i] = []
	var tile := ""
	var why := ""

var _world: Node2D
var _shadows := Node2D.new()
var _decks := Node2D.new()
var _ropes := Node2D.new()
var _parts := {}            # first cell of a bridge -> [Sprite2D]
var _dirty := true
var _faded := NONE

const NONE := Vector2i(1 << 30, 0)


func _init(world: Node2D) -> void:
	_world = world
	_shadows.z_index = -1
	_decks.z_index = 1
	_ropes.z_index = ON_DECK + 1
	for holder: Node2D in [_shadows, _decks, _ropes]:
		world.add_child(holder)


static func is_deck(type: int) -> bool:
	return TileDefs.get_def(type).has("bridge")


## Which way a bridge goes, from its first tile to its last.
static func way_of(type: int) -> Vector2i:
	return Vector2i.RIGHT if TileDefs.get_def(type)["bridge"] == "east" else Vector2i.DOWN


## A bridge that lies low, over a chasm or water in the caves (D-119): a tile like any other.
static func is_span(type: int) -> bool:
	return TileDefs.get_def(type).has("span")


## Its picture, a column of bridges.png.
func column_of(cell: Vector2i) -> int:
	var cells := whole(cell)
	var i := cells.find(cell)
	return 4 if cells.size() == 1 else 0 if i == 0 else 3 if i == cells.size() - 1 else 1 + i % 2


func _whole_span(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var span: String = TileDefs.get_def(_world.get_tile(cell))["span"]
	var way := Vector2i.RIGHT if span == "east" else Vector2i.DOWN
	var goes_on := func(at: Vector2i) -> bool: return TileDefs.get_def(_world.get_tile(at)).get("span", "") == span
	while goes_on.call(cell - way):
		cell -= way
	while goes_on.call(cell):
		out.append(cell)
		cell += way
	return out


## In the caves: over chasms and water, as far as the next floor.
func _plan_below(here: Vector2i, way: Vector2i) -> Plan:
	var found := Plan.new()
	for i in Aim.REACH + LONGEST:
		here += way
		if _world.get_tile(here) in [_world.T.WATER, TileDefs.id_of("CHASM")]:
			found.cells.append(here)
		elif not found.cells.is_empty() or i >= Aim.REACH or not _world.is_open(here):
			break
	found.tile = "BRIDGE" if way.x != 0 else "BRIDGE_NS"
	if found.cells.is_empty():
		found.why = "Point across a chasm or water from its edge"
	elif found.cells.size() > LONGEST:
		found.cells.resize(LONGEST)
		found.why = "No ground within %d tiles" % LONGEST
	elif not _world.is_open(here):
		found.why = "There is no room to land on the other side"
	return found


## The deck above this place, the lowest one, or the cell itself if it is one. NONE without any.
func over(cell: Vector2i) -> Vector2i:
	if _world.heights.decks.is_empty() or Levels.is_cave(cell):
		return NONE
	for level in range(maxi(1, Levels.of(cell)), Levels.HIGHEST + 1):
		if is_deck(_world.heights.decks.get(Levels.on(cell, level), 0)):
			return Levels.on(cell, level)
	return NONE


## Every tile of the bridge that this one belongs to, in order.
func whole(cell: Vector2i) -> Array[Vector2i]:
	if is_span(_world.get_tile(cell)):
		return _whole_span(cell)
	var out: Array[Vector2i] = []
	var type: int = _world.heights.decks[cell]
	var way := way_of(type)
	while _world.heights.decks.get(cell - way, -1) == type:
		cell -= way
	while _world.heights.decks.get(cell, -1) == type:
		out.append(cell)
		cell += way
	return out


# --- Building -------------------------------------------------------------------------

## The bridge from where you stand, straight towards the cell you point at.
func plan(toward: Vector2i) -> Plan:
	var here := Levels.flat(_world.world_to_cell(_world.player.position))
	var away := Levels.flat(toward) - here
	var way := Vector2i(signi(away.x), 0) if absi(away.x) > absi(away.y) else Vector2i(0, signi(away.y))
	var found := Plan.new()
	var height: int = _world.bodies.floor_of(_world.level, _world.player.position)
	if _world.map == null:
		found.why = "The ground is too soft here. New worlds have bridges"
	elif _world.level < 0:
		if way == Vector2i.ZERO or _world.player.boating:
			found.why = "Stand at the edge"
			return found
		return _plan_below(_world.world_to_cell(_world.player.position), way)
	elif height == Bodies.NONE or way == Vector2i.ZERO or _world.player.boating:
		found.why = "Stand at the edge, on level ground"
	if found.why != "":
		return found
	for i in Aim.REACH:
		here += way
		if _is_gap(here, height):
			return _span(here, way, height)
		if not _can_stand(here, height):
			break
	found.why = "Point across a gap or water from its edge"
	return found


## The bridge over a gap through this cell, whichever height fits: for the creative brush.
func plan_over(cell: Vector2i, tile: String) -> Plan:
	var way := way_of(TileDefs.id_of(tile))
	var found := Plan.new()
	found.why = "No two edges of the same height here"
	for height in range(0, Heights.TOP + 1):
		var first := cell
		var steps := 0
		while _is_gap(first, height) and steps <= LONGEST:
			first -= way
			steps += 1
		if steps == 0 or steps > LONGEST or not _can_stand(first, height):
			continue
		var one := _span(first + way, way, height)
		if one.why == "":
			return one
	return found


func _span(first: Vector2i, way: Vector2i, height: int) -> Plan:
	var found := Plan.new()
	found.tile = "BRIDGE" if way.x != 0 else "BRIDGE_NS"
	var at := first
	while _is_gap(at, height):
		if found.cells.size() == LONGEST:
			found.why = "No ground as high as this within %d tiles" % LONGEST
			return found
		if _world.heights.slope_on(at) != null or _world.landmarks.blocks(at) or _world.heights.climbs.has(_world.heights.foot(at)) \
				or _world.heights.decks.has(Levels.on(at, height + 1)):
			found.why = "Something is in the way"
			return found
		found.cells.append(Levels.on(at, height + 1))
		at += way
	if not _can_stand(at, height):
		found.why = "There is no room to land on the other side"
	return found


## Lower ground, the rock of an edge, or water.
func _is_gap(top: Vector2i, height: int) -> bool:
	var there: int = _world.heights.at(top)
	return there < height or (there == height and (_world.heights.is_face(top) or _world.get_tile(top) == _world.T.WATER))


## Ground of this height with nothing on it, or a tunnel that opens there.
func _can_stand(top: Vector2i, height: int) -> bool:
	var cell := top
	if _world.heights.at(top) > height:
		cell = Levels.on(top, height + 1)
		if not _world.inside.is_dug(cell):
			return false
	elif _world.heights.at(top) != height or _world.heights.slope_on(top) != null:
		return false
	return _world.is_open(cell) and not TileDefs.is_door(_world.get_tile(cell))


## Puts one up with what you carry.
func build(toward: Vector2i) -> void:
	var found := plan(toward)
	var need := found.cells.size()
	if found.why == "" and not Crafting.costless and _world.inventory.count("bridge") < need:
		found.why = "This gap takes %d pieces of bridge" % need
	if found.why != "":
		_world.hud.toast(found.why, 2.0)
		return
	if not Crafting.costless:
		_world.inventory.remove("bridge", need)
	GameState.build_choice = "bridge"
	put(found)
	_world.audio.play("chop")
	_world.hud.toast("Built a bridge of %d" % need)


func put(found: Plan) -> void:
	for cell in found.cells:
		var tile := found.tile
		if Levels.is_cave(cell):
			tile = Chasms.tile_for("WATER" if _world.get_tile(cell) == _world.T.WATER else "CHASM", way_of(TileDefs.id_of(tile)))
		_world.set_tile(cell, TileDefs.id_of(tile))


## Is anyone on it?
func is_used(cells: Array[Vector2i]) -> bool:
	return cells.has(_world.world_to_cell(_world.player.position)) \
		or _world.creatures().any(func(one: Creature) -> bool: return cells.has(_world.cell_of(one)))


## Takes the whole bridge down and gives its pieces back.
func take_down(cell: Vector2i) -> void:
	var cells := whole(cell)
	for one in cells:
		var type: int = _world.get_tile(one)
		_world.set_tile(one, TileDefs.id_of(TileDefs.get_def(type)["over"]) if is_span(type) else _world.original_tile(one))
		_world.effects.puff(one)
	_world.audio.play("chop")
	_world._gathering.give([{"item": "bridge", "min": cells.size(), "max": cells.size()}], _world.player.position)


# --- Drawing --------------------------------------------------------------------------

func changed() -> void:
	_dirty = true


## Call every frame.
func update() -> void:
	if _dirty:
		_dirty = false
		_draw_all()
	var open: bool = _world.level >= 0
	for holder: Node2D in [_shadows, _decks, _ropes]:
		holder.visible = open
	if not _world.player.noclip:
		_world.player.z_index = lift(_world.level, _world.player.position)
	if _world.heights.decks.is_empty():
		return
	for one: Node2D in _world.creatures() + _world.drops.all():
		one.z_index = lift(one.level, one.position)
	_fade(_above_player())


## The z_index of someone there: over a deck that they are on, or right beside.
func lift(level: int, at: Vector2) -> int:
	if _world.heights.decks.is_empty() or level < 0:
		return 0
	var ground: int = _world.bodies.floor_of(level, at)
	if ground == Bodies.NONE:
		return 0
	var here: Vector2i = _world.cell_on(at, ground + 1)
	for x in range(-1, 2):
		for y in range(-1, 2):
			if is_deck(_world.heights.decks.get(here + Vector2i(x, y), 0)):
				return ON_DECK
	return 0


## The first cell of a bridge that hides you, or NONE.
func _above_player() -> Vector2i:
	if _world.player.z_index >= ON_DECK or _world.level < 0:
		return NONE
	var here := Levels.flat(_world.world_to_cell(_world.player.position))
	for up in 2:
		var deck := over(here + Vector2i.UP * up)
		if deck != NONE:
			return whole(deck)[0]
	return NONE


func _fade(first: Vector2i) -> void:
	if first == _faded:
		return
	for one: Array in [[_faded, 1.0], [first, FADED]]:
		for part: Sprite2D in _parts.get(one[0], []):
			part.modulate.a = one[1]
	_faded = first


func _draw_all() -> void:
	for holder: Node2D in [_shadows, _decks, _ropes]:
		for part in holder.get_children():
			part.free()
	_parts = {}
	_faded = NONE
	var seen := {}
	for cell: Vector2i in _world.heights.decks:
		if seen.has(cell) or not is_deck(_world.heights.decks[cell]):
			continue
		var cells := whole(cell)
		_parts[cells[0]] = []
		for i in cells.size():
			seen[cells[i]] = true
			_draw(cells, i)


## Columns: left or upper end, two middles, the other end, both ends in one. Rows: east-west,
## its front rope, north-south, and the shadows of both.
func _draw(cells: Array[Vector2i], i: int) -> void:
	var cell := cells[i]
	var many := cells.size()
	var across := way_of(_world.heights.decks[cell]).x != 0
	var column := 4 if many == 1 else 0 if i == 0 else 3 if i == many - 1 else 1 + i % 2
	var sag := roundf(minf(3.0, many * 0.5) * sin(PI * (i + 0.5) / many)) if across else 0.0
	var at: Vector2 = _world.cell_to_world(cell)
	_parts[cells[0]].append(_picture(_decks, column, 0 if across else 2, at + Vector2(0, sag)))
	if across:
		_parts[cells[0]].append(_picture(_ropes, column, 1, at + Vector2(0, sag)))
	# the shadow lies as far down the screen as the bridge is high
	var top := Levels.flat(cell)
	var high: int = Levels.of(cell) - 1 - _world.heights.at(top)
	var low := top + Vector2i.DOWN * high * CLIFF
	if _world.heights.is_face(top) or _world.heights.at(low) != _world.heights.at(top) or _world.heights.is_face(low) or _world.heights.slope_on(low) != null:
		return
	_picture(_shadows, 0 if across else 1, 3, at + Vector2(3, 32 * high if high > 0 else 6))


func _picture(holder: Node2D, column: int, row: int, at: Vector2) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = load("res://assets/art/bridges.png")
	part.region_enabled = true
	part.region_rect = Rect2(column * SHEET, row * SHEET, SHEET, SHEET)
	part.position = at
	holder.add_child(part)
	return part
