class_name Building
extends RefCounted
## Things you put down: walls, doors, floors, beds, chests, campfires and lean-tos.
## Placing, choosing, breaking (which gives the item back), using, rooms and the bed you wake in.

## Items that can be placed, and the tile each one becomes.
const PIECES := {"campfire": "CAMPFIRE", "leanto": "LEANTO", "wall": "WALL", "door": "DOOR",
	"floor": "FLOOR", "bed": "BED", "storage": "STORAGE", "furnace": "FURNACE", "torch": "TORCH",
	"anvil": "ANVIL"}
## Hits to break each piece by hand, so one stray swing doesn't wreck a base.
const HITS := {"campfire": 2, "leanto": 3, "wall": 4, "door": 4, "floor": 3, "bed": 3, "storage": 3,
	"furnace": 5, "torch": 2, "anvil": 5}
const ROOM_LIMIT := 64     # tiles: a bigger space than this does not count as indoors
const WAKE_REACH := 8      # tiles searched around the bed for somewhere to stand

var _world: Node2D
var _rooms := {}  # cell -> bool, cleared whenever the map changes


func _init(world: Node2D) -> void:
	_world = world
	_world.tile_changed.connect(func(_cell: Vector2i, _old: int, _new: int) -> void: _rooms.clear())


# --- Choosing and placing -----------------------------------------------------

func held() -> Array[String]:
	var out: Array[String] = []
	for id in ItemDefs.order():
		if PIECES.has(id) and _world.inventory.count(id) > 0:
			out.append(id)
	return out


## The piece that gets placed: the chosen one while you still have it, otherwise the first you carry.
func choice() -> String:
	var pieces := held()
	if pieces.has(GameState.build_choice):
		return GameState.build_choice
	return pieces[0] if not pieces.is_empty() else ""


## V: the next piece you carry.
func cycle() -> void:
	if _world.is_over():
		return
	var pieces := held()
	if pieces.is_empty():
		_world.hud.toast("Nothing to place")
		return
	GameState.build_choice = pieces[(pieces.find(choice()) + 1) % pieces.size()]
	_world.hud.toast("Placing: %s" % ItemDefs.display_name(GameState.build_choice))


## Q: puts the chosen piece on the tile you face.
func place() -> void:
	var id := choice()
	if id == "":
		_world.hud.toast("Nothing to place")
		return
	var cell: Vector2i = _world.target_cell()
	if not can_place(id, cell):
		_world.hud.toast("Can't place that here")
		return
	GameState.build_choice = id  # keep placing the same thing
	if not Crafting.costless:
		_world.inventory.remove(id, 1)
	# remember what is underneath, so taking it back leaves the ground as it was
	var layers: Array = GameState.under.get(cell, [])
	layers.append(_world.get_tile(cell))
	GameState.under[cell] = layers
	_world.effects.clear(cell)  # hits on a floor don't carry over to what stands on it
	_world.set_tile(cell, TileDefs.id_of(PIECES[id]))
	_world.effects.puff(cell)
	_world.effects.pop(_world._chunks.objects.get(cell))
	_world.audio.play("chop")
	if id == "bed":
		GameState.bed = cell
		_world.hud.toast("No second chances in hardcore" if GameState.hardcore else "You will wake here", 2.0)
	else:
		_world.hud.toast("Placed %s" % ItemDefs.display_name(id))


## Open ground (or your own floor), with nobody standing on it.
func can_place(id: String, cell: Vector2i) -> bool:
	var type: int = _world.get_tile(cell)
	var def := TileDefs.get_def(type)
	if not def["walkable"] or def.has("hazard") or type == _world.T.DOOR or _world.landmarks.blocks(cell):
		return false
	if id == "floor" and type == _world.T.FLOOR:
		return false
	if _world.world_to_cell(_world.player.position) == cell:
		return false
	for creature: Node2D in _world.creatures():
		if _world.world_to_cell(creature.position) == cell:
			return false
	return true


# --- Breaking -----------------------------------------------------------------

## One hit on the piece on a cell. The last hit breaks it. Does nothing to anything else.
## `quiet` leaves out the messages about why it did not work.
func strike(cell: Vector2i, quiet: bool = false) -> void:
	var id := piece_at(cell)
	if id == "":
		return
	var why := ""
	if id == "storage" and not GameState.storage.get(cell, {}).is_empty():
		why = "Empty the chest first"
	elif _world.world_to_cell(_world.player.position) == cell and id != "floor":
		why = "Step out of it first"
	if why != "":
		if not quiet:
			_world.hud.toast(why)
		return
	if _world.effects.strike(cell, hits_needed(id)):
		_take_back(cell, id)
	else:
		_world.audio.play("chop")


## An axe in hand needs fewer hits, but never only one.
func hits_needed(id: String) -> int:
	return maxi(2, int(HITS[id]) - mini(2, ItemDefs.tool_bonus("chop", _world.inventory)))


## Removes a piece, puts back what was under it and returns the item.
func _take_back(cell: Vector2i, id: String) -> void:
	var layers: Array = GameState.under.get(cell, [])
	var below: int = layers.pop_back() if not layers.is_empty() else _bare_ground(cell)
	if layers.is_empty():
		GameState.under.erase(cell)
	GameState.storage.erase(cell)
	_world.set_tile(cell, below)
	_world.effects.puff(cell)
	_world.audio.play("chop")
	_world._gathering.give([{"item": id, "min": 1, "max": 1}], _world.ground.map_to_local(cell))
	if GameState.bed == cell:
		_choose_other_bed()


## The item id of the placed piece on a cell, or "".
func piece_at(cell: Vector2i) -> String:
	var type: int = _world.get_tile(cell)
	for id: String in PIECES:
		if TileDefs.id_of(PIECES[id]) == type:
			return id
	return ""


## For pieces placed before buildings remembered the ground.
func _bare_ground(cell: Vector2i) -> int:
	var original: int = _world.original_tile(cell)
	var def := TileDefs.get_def(original)
	return original if def["walkable"] and not def.has("hazard") else TileDefs.id_of("STONE_FLOOR")


func _choose_other_bed() -> void:
	GameState.bed = GameState.NO_BED
	var bed := TileDefs.id_of("BED")
	for cell: Vector2i in GameState.changed_tiles:
		if GameState.changed_tiles[cell] == bed:
			GameState.bed = cell


# --- Using --------------------------------------------------------------------

## Use on something you built. Returns true if there was something to do.
func interact(cell: Vector2i) -> bool:
	var type: int = _world.get_tile(cell)
	if type == _world.T.STORAGE:
		_world.effects.pop(_world._chunks.objects.get(cell))
		_world.storage_menu.open_chest(cell)
		return true
	if type == _world.T.BED:
		GameState.bed = cell
		if not _world.sleeping.start() and not _world.sleeping.asleep:
			_world.effects.use("sleep", "")
			_world.hud.toast(_world.sleeping.why_not() if GameState.hardcore
				else "You will wake here. " + _world.sleeping.why_not(), 3.0)
		return true
	return false


## A walkable spot to wake up on, next to the bed. Vector2.ZERO if there is none.
func wake_position() -> Vector2:
	if not GameState.has_bed():
		return Vector2.ZERO
	# breadth first, so a bed in a room wakes you inside that room
	var queue: Array[Vector2i] = [GameState.bed]
	var seen := {GameState.bed: true}
	var i := 0
	while i < queue.size():
		var cell := queue[i]
		i += 1
		var type: int = _world.get_tile(cell)
		var pos: Vector2 = _world.ground.map_to_local(cell)
		if _world.is_walkable(pos) and type != _world.T.DOOR and not TileDefs.get_def(type).has("hazard"):
			return pos
		for step: Vector2i in _world.DIRS4:
			var next := cell + step
			var wall: bool = _world.get_tile(next) == _world.T.WALL or _world.get_tile(next) == _world.T.DOOR
			if not seen.has(next) and not wall and Vector2(next - GameState.bed).length() <= WAKE_REACH:
				seen[next] = true
				queue.append(next)
	return Vector2.ZERO


# --- Rooms --------------------------------------------------------------------

## True if walls and doors close this cell into a space of at most ROOM_LIMIT tiles.
func is_enclosed(cell: Vector2i) -> bool:
	if not _rooms.has(cell):
		_rooms[cell] = _flood_room(cell)
	return _rooms[cell]


func _flood_room(start: Vector2i) -> bool:
	if _is_boundary(start):
		return false
	var queue: Array[Vector2i] = [start]
	var seen := {start: true}
	var i := 0
	while i < queue.size():
		for step: Vector2i in _world.DIRS4:
			var next: Vector2i = queue[i] + step
			if seen.has(next) or _is_boundary(next):
				continue
			if queue.size() >= ROOM_LIMIT:
				return false
			seen[next] = true
			queue.append(next)
		i += 1
	return true


func _is_boundary(cell: Vector2i) -> bool:
	var type: int = _world.get_tile(cell)
	return type == _world.T.WALL or type == _world.T.DOOR
