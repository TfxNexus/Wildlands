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
const CLEAR := 6.0          # px you are kept from the sides of a slope
const MIDDLE := Vector2(0, 1)  # of the player's box, from the player's origin
const ROCK_RIM := 4.0       # px; no more than OVERHANG
const FENCE_THIN := 8.0     # px: a fence that runs up or down the screen
const FENCE_ACROSS := 10    # east and west in the neighbour mask of chunk_renderer.gd
const FENCE_ALONG := 5      # north and south
const NONE := -1            # no floor of its own: a slope or ladder

var _world: Node2D


func _init(world: Node2D) -> void:
	_world = world


## Where the player may go: water on the raft, open ground on foot. If something already
## overlaps you (a wall you just built, an older save), you can still walk out of it.
func player_can_go(to: Vector2) -> bool:
	var from: Vector2 = _world.player.position
	if _world.player.boating:
		if _world.player.hull != Vector2.ZERO and not _world.player.diving and _world.boats.fits(to, _world.player.hull):
			return true
		return _world.can_stand(to) and (_world.player.hull == Vector2.ZERO or _world.player.diving or not _world.boats.fits(from, _world.player.hull)) \
			or (_world.can_stand(to, false) and not _world.can_stand(from))
	return _fits(to, PLAYER, PLAYER_FOOT, false, behind_at(to), _world.level, floor_of(_world.level, from)) \
		or (_world.can_stand(to) and not _fits(from, PLAYER, PLAYER_FOOT, false, _world.player.behind, _world.level, floor_of(_world.level, from)))


## Is there room for the player at this very spot?
func has_room(at: Vector2) -> bool:
	return _fits(at, PLAYER, PLAYER_FOOT, false, null, _world.level)


# --- Hills from the inside (D-097) -------------------------------------------------

## The height of the ground that someone on this level walks on, or NONE on a slope or ladder.
func floor_of(level: int, at: Vector2) -> int:
	if level != 0:
		return maxi(level - 1, 0)
	var cell: Vector2i = _world.cell_on(at, 0)
	return NONE if _world.heights.is_face(cell) or _world.heights.slope_at(cell, at) != null else _world.heights.at(cell)


## What a cell of the surface is to someone on this level and floor: inside a hill the rock or
## tunnel in it, and beside a hill the tunnel that opens there.
func cell_for(cell: Vector2i, level: int, ground: int) -> Vector2i:
	if level != 0:
		return _world.heights.real(Levels.on(cell, level))
	if ground != NONE and not _world.heights.decks.is_empty() and _world.heights.decks.has(Levels.on(cell, ground + 1)):
		return Levels.on(cell, ground + 1)   # onto a bridge
	if ground != NONE and _world.heights.at(cell) > ground and _world.inside.is_dug(Levels.on(cell, ground + 1)):
		return Levels.on(cell, ground + 1)
	return cell


## The level after a step from one spot to another.
func level_after(level: int, from: Vector2, to: Vector2) -> int:
	var stairs: int = _world.storeys.level_after(level, to)
	if level < 0 or not _world.heights.has_levels():
		return stairs
	return stairs if stairs != level else Levels.of(cell_for(_world.cell_on(to, 0), level, floor_of(level, from)))


## The slope the player would be hidden behind after a step to this spot, or null. Behind the
## high half of a slope to the side there is low ground that its back hides; over the low
## half you step onto it.
func behind_at(to: Vector2) -> Slope:
	if not _world.heights.hilly or _world.level != 0:
		return null
	var at := to + MIDDLE
	var from: Vector2 = _world.player.position + MIDDLE
	var slope: Slope = _world.heights.slope_at(_world.world_to_cell(at), at)
	if slope == null or slope.way.x == 0 or slope.climb != Vector2i.MAX or slope.is_low(at) or from.distance_to(at) > 16.0:
		return null
	if _world.player.behind == slope or (slope.across(from) < 0.0 and slope.along(from) > 0.0):
		return slope
	return null


## The slope the player walks on, or null.
func under_player() -> Slope:
	if not _world.heights.hilly or _world.player.behind != null:
		return null
	var at: Vector2 = _world.player.position + MIDDLE
	return _world.heights.slope_at(_world.world_to_cell(at), at)


## How high the player stands, also between two levels.
func player_height() -> float:
	var cell: Vector2i = _world.world_to_cell(_world.player.position)
	return float(_world.heights.at(cell)) if _world.player.behind != null else _world.heights.height_at(cell, _world.player.position)


## The same for slimes and animals, who can't use doors.
func creature_can_go(one: Creature, to: Vector2) -> bool:
	var ground := floor_of(one.level, one.global_position)
	return _fits(to, one.body, CREATURE_FOOT, true, null, one.level, ground) or (_open_tile(cell_for(_world.cell_on(to, 0), one.level, ground)) \
		and not _fits(one.global_position, one.body, CREATURE_FOOT, true, null, one.level, ground))


## The cells with something solid that a creature would touch, going this much further.
func in_the_way(one: Creature, step: Vector2) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var ground := floor_of(one.level, one.global_position)
	for axis: Vector2 in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		var at := one.global_position + axis
		var box := Rect2(at.x - one.body.x / 2.0, at.y + CREATURE_FOOT - one.body.y, one.body.x, one.body.y)
		var from: Vector2i = _world.cell_on(box.position, 0)
		var to: Vector2i = _world.cell_on(box.end, 0)
		for x in range(from.x, to.x + 1):
			for y in range(from.y, to.y + 1):
				var cell := cell_for(Vector2i(x, y), one.level, ground)
				if solid_box(cell, true).intersects(box):
					found.append(cell)
	return found


func _open_tile(cell: Vector2i) -> bool:
	var type: int = _world.get_tile(cell)
	return not _world.heights.is_cliff(cell) and TileDefs.is_walkable(type) and not TileDefs.is_door(type) and not TileDefs.get_def(type).has("deadly")


func _fits(at: Vector2, size: Vector2, foot: float, creature: bool, behind: Slope = null, level: int = 0, ground: int = NONE) -> bool:
	var box := Rect2(at.x - size.x / 2.0, at.y + foot - size.y, size.x, size.y)
	var from: Vector2i = _world.cell_on(box.position - Vector2(OVERHANG, OVERHANG), 0)
	var to: Vector2i = _world.cell_on(box.end + Vector2(OVERHANG, OVERHANG), 0)
	if _world.heights.has_levels() and level >= 0 and not _on_one_level(box, creature, behind, level, ground):
		return false
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			var cell := cell_for(Vector2i(x, y), level, ground)
			if solid_box(cell, creature).intersects(box) or _world.storeys.blocks(cell, box, creature):
				return false
			for solid: Rect2 in _world.landmarks.solids.get(cell, []):
				if solid.intersects(box):
					return false
	return true


## False if the box reaches over an edge, onto a cliff or over the high side of a slope.
## Creatures can't use ladders. `behind`: the slope that hides you.
func _on_one_level(box: Rect2, creature: bool, behind: Slope = null, level: int = 0, ground: int = NONE) -> bool:
	var here: Vector2i = _world.cell_on(box.get_center(), 0)
	var from: Vector2i = _world.cell_on(box.position, 0)
	var to: Vector2i = _world.cell_on(box.end - Vector2(0.01, 0.01), 0)
	var heights: Heights = _world.heights
	if Levels.is_inside(cell_for(here, level, ground)):  # what is solid in there stops you by itself
		for x in range(from.x, to.x + 1):
			for y in range(from.y, to.y + 1):
				var out := cell_for(Vector2i(x, y), level, ground)
				if not Levels.is_inside(out) and (heights.at(out) != ground or heights.is_face(out) or heights.slope_on(out) != null):
					return false
		return true
	var middle := box.get_center()
	var under := heights.slope_on(here)
	if behind != null:   # as far as the foot of its back
		if box.end.y > behind.origin.y + behind.sink:
			return false
	elif under != null and under.holds(middle):  # on a slope: only its two sides stop you
		var half := _margin(under, middle, box.size.y / 2.0 if under.way.x != 0 else box.size.x / 2.0)
		return absf(under.across(middle) - under.width / 2.0) <= under.width / 2.0 - half + 0.01 and (under.creatures or not creature)
	if behind == null and under != null and (under.is_wall(middle) or heights.is_face(here)):
		return false
	if under == null and heights.is_cliff(here):
		return false
	for corner: Vector2 in [box.position, Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y), box.end]:
		var slope := heights.slope_on(_world.cell_on(corner, 0))
		if slope == null or slope == behind:
			continue
		var ahead := slope.along(middle)
		var side := slope.across(middle)
		if (ahead <= 0.0 or ahead >= 1.0) and side >= 0.0 and side <= slope.width and (slope.creatures or not creature):
			continue  # coming in over one of its ends
		if slope.holds(corner) and (slope.is_low(corner) or (not creature and slope.climb == Vector2i.MAX and slope.way.x != 0 and side < 0.0 and ahead > 0.0)):
			continue  # over its low side, or going behind it
		if slope.is_wall(corner) or slope.holds(corner):
			return false
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			var cell := cell_for(Vector2i(x, y), level, ground)
			if Levels.is_inside(cell) or heights.slope_on(cell) != null:
				continue
			if under != null:  # the low ground behind a ridge
				if heights.at(cell) != heights.at(here) or heights.is_face(cell):
					return false
				continue
			if not _world.heights.joined(here, Vector2i(x, y)) or (creature and not _world.heights.creatures_fit(Vector2i(x, y))):
				return false
	return true


## How far your middle must stay from the side of a slope: nothing where you can step over it.
func _margin(slope: Slope, at: Vector2, half: float) -> float:
	return half if slope.climb != Vector2i.MAX else half * clampf((slope.height(at) - slope.level - Slope.STEP) * 6.0, 0.0, 1.0)


## Where a step takes you: on a slope to the side you also go down or up the screen, by the
## height of the cliff from one end to the other (D-091). Going up you are kept off its sides.
func carry(from: Vector2, step: Vector2, behind: Slope = null, level: int = _world.level) -> Vector2:
	var to := from + step
	if step == Vector2.ZERO or behind != null or level > 0 or not _world.heights.hilly:
		return to
	for spot: Vector2 in [from, to]:
		var slope: Slope = _world.heights.slope_on(_world.cell_on(spot, level))
		if slope == null:
			continue
		var sunk := to
		if step.x != 0.0:
			sunk.y += slope.sink * (clampf(slope.along(to), 0.0, 1.0) - clampf(slope.along(from), 0.0, 1.0))
		if not slope.holds(from) and not slope.holds(sunk):
			continue
		if slope.holds(from) and slope.holds(sunk) and step.dot(Vector2(slope.way)) < 0.0:
			var room := _margin(slope, sunk, CLEAR)
			var over := slope.across(sunk)
			var push := maxf(0.0, room - over) - maxf(0.0, over - slope.width + room)
			sunk += Vector2(0, push) if slope.way.x != 0 else Vector2(push, 0)
		return sunk
	return to


## Uphill is slow, downhill quick.
func pace(at: Vector2, dir: Vector2) -> float:
	if not _world.heights.hilly or dir == Vector2.ZERO:
		return 1.0
	var slope: Slope = _world.heights.slope_at(_world.world_to_cell(at), at)
	return slope.pace(dir) if slope != null and slope.climb == Vector2i.MAX else 1.0


## A fence is as thin as it looks where it runs straight. A corner fills its tile.
func _fence_box(cell: Vector2i, middle: Vector2) -> Rect2:
	var mask: int = _world._chunks.wall_mask(cell)
	if mask & FENCE_ACROSS == 0 and mask != 0:
		return Rect2(middle - Vector2(FENCE_THIN, TILE.y) / 2.0, Vector2(FENCE_THIN, TILE.y))
	if mask & FENCE_ALONG == 0:
		return Rect2(middle - Vector2(TILE.x / 2.0, 0), Vector2(TILE.x, TILE.y / 2.0))
	return Rect2(middle - TILE / 2.0, TILE)


## The solid part of a tile in the world. Empty when you can walk over it.
func solid_box(cell: Vector2i, creature: bool = false) -> Rect2:
	var type: int = _world.get_tile(cell)
	var def := TileDefs.get_def(type)
	if creature and def.has("deadly"):   # nobody but you would walk into magma
		return Rect2(_world.cell_to_world(cell) - TILE / 2.0, TILE)
	if def["walkable"] and not (creature and TileDefs.is_door(type)):
		return Rect2()
	var middle: Vector2 = _world.cell_to_world(cell)
	var object: Dictionary = def.get("object", {})
	if def.get("rock", false) and not TileDefs.get_def(_world.get_tile(cell + Vector2i.UP)).get("rock", false):
		# its rim stands up above the tile: keep back a little, or it hides your legs
		return Rect2(middle - TILE / 2.0 - Vector2(0, ROCK_RIM), TILE + Vector2(0, ROCK_RIM))
	if def.get("fence", false) and not def.get("door", false):
		return _fence_box(cell, middle)
	if not object.has("solid"):
		return Rect2(middle - TILE / 2.0, TILE)
	var size: Array = object["solid"]  # width, depth, and how far above the picture's bottom
	var foot: Vector2 = _world._chunks.foot_of(cell, object.get("sheet", ""))
	return Rect2(foot.x - size[0] / 2.0, foot.y + 2.0 - size[2] - size[1], size[0], size[1])
