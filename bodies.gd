class_name Bodies
extends RefCounted
## Who fits where (A-07, A-08). Everyone who walks is a small box at their feet, and
## everything solid is a box too: a whole tile, or the "solid" size of an object in
## data/tiles.json, moved along with its picture. Big places bring their own boxes
## (data/places.json). Used only for walking: building and digging still think in tiles.

const PLAYER := Vector2(10, 6)
const PLAYER_FOOT := 4.0    # px from the player's origin down to the soles
const CREATURE_FOOT := 2.0
const OVERHANG := 4.0       # px: how far a nudged object can stick out of its tile
const TILE := Vector2(16, 16)
const ROCK_RIM := 4.0       # px; no more than OVERHANG

var _world: Node2D


func _init(world: Node2D) -> void:
	_world = world


## Where the player may go: water on the raft, open ground on foot. If something already
## overlaps you (a wall you just built, an older save), you can still walk out of it.
func player_can_go(to: Vector2) -> bool:
	if _world.player.boating:
		return _world.can_stand(to)
	return _fits(to, PLAYER, PLAYER_FOOT, false) \
		or (_world.can_stand(to) and not _fits(_world.player.position, PLAYER, PLAYER_FOOT, false))


## The same for slimes and animals, who can't use doors.
func creature_can_go(one: Creature, to: Vector2) -> bool:
	return _fits(to, one.body, CREATURE_FOOT, true) or (_open_tile(to) \
		and not _fits(one.global_position, one.body, CREATURE_FOOT, true))


func _open_tile(at: Vector2) -> bool:
	var type: int = _world.get_tile(_world.world_to_cell(at))
	return not _world.heights.is_cliff(_world.world_to_cell(at)) and TileDefs.is_walkable(type) and not TileDefs.is_door(type)


func _fits(at: Vector2, size: Vector2, foot: float, creature: bool) -> bool:
	var box := Rect2(at.x - size.x / 2.0, at.y + foot - size.y, size.x, size.y)
	var from: Vector2i = _world.world_to_cell(box.position - Vector2(OVERHANG, OVERHANG))
	var to: Vector2i = _world.world_to_cell(box.end + Vector2(OVERHANG, OVERHANG))
	if _world.heights.hilly and not _on_one_level(box, creature):
		return false
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			var cell := Vector2i(x, y)
			if solid_box(cell, creature).intersects(box):
				return false
			for solid: Rect2 in _world.landmarks.solids.get(cell, []):
				if solid.intersects(box):
					return false
	return true


## False if the box reaches over an edge, onto a cliff or over the side of a ramp.
## Creatures can't use ladders.
func _on_one_level(box: Rect2, creature: bool) -> bool:
	var here: Vector2i = _world.world_to_cell(box.get_center())
	var from: Vector2i = _world.world_to_cell(box.position)
	var to: Vector2i = _world.world_to_cell(box.end - Vector2(0.01, 0.01))
	if _world.heights.is_cliff(here):
		return false
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			if not _world.heights.joined(here, Vector2i(x, y)) or (creature and not _world.heights.climbs.get(Vector2i(x, y), true)):
				return false
	return true


## The solid part of a tile in the world. Empty when you can walk over it.
func solid_box(cell: Vector2i, creature: bool = false) -> Rect2:
	var type: int = _world.get_tile(cell)
	var def := TileDefs.get_def(type)
	if def["walkable"] and not (creature and TileDefs.is_door(type)):
		return Rect2()
	var middle: Vector2 = _world.ground.map_to_local(cell)
	var object: Dictionary = def.get("object", {})
	if def.get("rock", false) and not TileDefs.get_def(_world.get_tile(cell + Vector2i.UP)).get("rock", false):
		# its rim stands up above the tile: keep back a little, or it hides your legs
		return Rect2(middle - TILE / 2.0 - Vector2(0, ROCK_RIM), TILE + Vector2(0, ROCK_RIM))
	if not object.has("solid"):
		return Rect2(middle - TILE / 2.0, TILE)
	var size: Array = object["solid"]  # width, depth, and how far above the picture's bottom
	var foot: Vector2 = _world._chunks.foot_of(cell, object.get("sheet", ""))
	return Rect2(foot.x - size[0] / 2.0, foot.y + 2.0 - size[2] - size[1], size[0], size[1])
