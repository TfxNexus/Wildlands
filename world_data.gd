class_name WorldData
extends RefCounted
## What is on every tile (2.3, D-057). A tile has three slots: the ground, a cover lying on
## it (floor, path) and an object standing on it (wall, bed, chest). Natural things such as
## trees, ore and pits are part of the ground they came with.
## Only this script writes the changes; world.gd passes on get_tile() and set_tile(), which
## work with the topmost thing on a tile.

const GROUND := 0
const COVER := 1
const OBJECT := 2
const NOTHING := -1  # an empty slot; as ground it means "whatever the map has here"

var tiles := {}  # Vector2i -> the topmost tile type, for the loaded part of the map
var base := {}   # the same as it was generated
var floors := {} # Vector2i -> the floor that came with the land there (places underground)
var places := {} # Vector2i -> [ground, cover, object] where it differs: GameState.places


static func slot_of(type: int) -> int:
	var def := TileDefs.get_def(type)
	if def.get("slot", "") == "cover":
		return COVER
	return OBJECT if def.get("built", false) else GROUND


## The topmost thing of a place [ground, cover, object], or NOTHING.
static func top(place: Array) -> int:
	for slot: int in [OBJECT, COVER, GROUND]:
		if int(place[slot]) != NOTHING:
			return int(place[slot])
	return NOTHING


## The three slots of a cell.
func at(cell: Vector2i) -> Array:
	if places.has(cell):
		var place: Array = places[cell].duplicate()
		if place[GROUND] == NOTHING:
			place[GROUND] = _bare(_land(cell, int(base.get(cell, 0)))[GROUND])
		return place
	return _land(cell, int(tiles.get(cell, 0)))


## A tile as the map made it. Furniture in a place underground (cave_places.gd) stands on the floor.
func _land(cell: Vector2i, type: int) -> Array:
	if Levels.is_cave(cell) and slot_of(type) == OBJECT:
		return [TileDefs.id_of("CAVE_FLOOR"), floors.get(cell, NOTHING), type]
	if Levels.is_cave(cell) and slot_of(type) == COVER:
		return [TileDefs.id_of("CAVE_FLOOR"), type, NOTHING]
	return [type, NOTHING, NOTHING]


func ground(cell: Vector2i) -> int:
	return at(cell)[GROUND] if places.has(cell) or Levels.is_cave(cell) else int(tiles.get(cell, 0))


func cover(cell: Vector2i) -> int:
	if places.has(cell) and (places[cell][COVER] != NOTHING or not floors.has(cell)):
		return places[cell][COVER]
	if not floors.has(cell):
		return NOTHING
	# a chest or big thing of a place is ground, with the floor of the room showing around it
	return floors[cell] if TileDefs.get_def(int(tiles.get(cell, 0))).has("on_floor") else at(cell)[COVER]


## Puts a tile in its slot. What lies below it stays, what was above it goes.
func put(cell: Vector2i, type: int) -> void:
	var place := at(cell)
	var slot := slot_of(type)
	if slot != GROUND and TileDefs.get_def(place[GROUND]).has("harvest"):
		place[GROUND] = _bare(place[GROUND])  # nothing is built on top of a tree
	place[slot] = type
	for above in range(slot + 1, 3):
		place[above] = NOTHING
	tiles[cell] = type
	if place == _land(cell, int(base.get(cell, 0))):
		places.erase(cell)
	else:
		places[cell] = place


## What shows when the topmost thing on a cell is taken away.
func below_top(cell: Vector2i) -> int:
	var place := at(cell)
	if place[OBJECT] != NOTHING:
		place[OBJECT] = NOTHING
	else:
		place[COVER] = NOTHING
	return top(place)


## Puts the player's changes over freshly generated tiles (before anything is drawn).
static func apply_changes(cells: Dictionary, changes: Dictionary) -> void:
	if changes.size() > cells.size():
		for cell: Vector2i in cells:
			if changes.has(cell):
				cells[cell] = top(changes[cell])
		return
	for cell: Vector2i in changes:
		if cells.has(cell):
			cells[cell] = top(changes[cell])


## The open ground of a natural tile: without the tree, bush or rock on it.
static func _bare(type: int) -> int:
	for i in 3:  # at most tree, stump, bare ground
		var def := TileDefs.get_def(type)
		if def.has("harvest"):
			type = TileDefs.id_of(def["harvest"]["becomes"])
		elif def.has("stump"):
			type = TileDefs.id_of(def["dig_next"])
	var bare := TileDefs.get_def(type)
	return type if bare["walkable"] and not bare.has("hazard") else TileDefs.id_of("STONE_FLOOR")


# --- Saving -------------------------------------------------------------------

## One row per changed tile: [x, y, level, ground, cover, object].
static func to_rows(changes: Dictionary) -> Array:
	var rows: Array = []
	for cell: Vector2i in changes:
		rows.append(Levels.to_row(cell) + changes[cell])
	return rows


## Tiles this version doesn't know are left out.
static func from_rows(rows: Array) -> Dictionary:
	var found := {}
	for row: Array in rows:
		var place: Array = [NOTHING, NOTHING, NOTHING]
		for slot in 3:
			var type := int(row[3 + slot])
			if type != NOTHING and TileDefs.exists(type):
				place[slot] = type
		if top(place) != NOTHING:
			found[Levels.from_row(row)] = place
	return found


## To version 7. Version 6 kept the topmost tile and, apart from it, a list of what was below.
static func rows_from_v6(tops: Array, under: Array) -> Array:
	var rows := {}
	for row: Array in under + tops:  # from the bottom up
		var key := "%d,%d" % [int(row[0]), int(row[1])]
		if not rows.has(key):
			rows[key] = [int(row[0]), int(row[1]), NOTHING, NOTHING, NOTHING]
		var slot := slot_of(int(row[2]))
		rows[key][2 + slot] = int(row[2])
	return rows.values()
