class_name ChunkRenderer
extends RefCounted
## Draws only the chunks near the player. The map data stays complete in world.gd;
## this creates and frees the tiles and sprites as you move.

const CHUNK := 16          # tiles per side
const LOAD_RADIUS := Vector2i(2, 1)  # chunks each way; the screen is wider than tall
const KEEP_RADIUS := Vector2i(3, 2)  # further than this is freed (the gap stops flicker at borders)
const TILE := 16

var objects := {}  # Vector2i -> Sprite2D (trees, rocks, bushes) in drawn chunks

var _world: Node2D  # world.gd: tile data, and the parent of the sprites for y-sorting
var _loaded := {}   # chunk Vector2i -> true
var _center := Vector2i(-9999, -9999)
var _texture: Texture2D


func _init(world: Node2D) -> void:
	_world = world
	_texture = TileArt.objects_texture()


static func chunk_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(cell.x / float(CHUNK)), floori(cell.y / float(CHUNK)))


func is_drawn(cell: Vector2i) -> bool:
	return _loaded.has(chunk_of(cell))


func loaded_count() -> int:
	return _loaded.size()


## Loads and frees chunks for a viewer standing on this cell. Cheap if nothing changed.
func update_around(cell: Vector2i) -> void:
	var center := chunk_of(cell)
	if center == _center:
		return
	_center = center
	for chunk: Vector2i in _loaded.keys():
		if absi(chunk.x - center.x) > KEEP_RADIUS.x or absi(chunk.y - center.y) > KEEP_RADIUS.y:
			_unload(chunk)
	for x in range(center.x - LOAD_RADIUS.x, center.x + LOAD_RADIUS.x + 1):
		for y in range(center.y - LOAD_RADIUS.y, center.y + LOAD_RADIUS.y + 1):
			if not _loaded.has(Vector2i(x, y)):
				_load(Vector2i(x, y))


## Redraws one cell after it changed. Cells in unloaded chunks are drawn when they load.
func refresh(cell: Vector2i) -> void:
	if is_drawn(cell):
		_render_cell(cell)


func _load(chunk: Vector2i) -> void:
	_loaded[chunk] = true
	for cell in _cells(chunk):
		_render_cell(cell)
		if _world.get_tile(cell) == _world.T.WATER:
			var mask := _shore_mask(cell)
			if mask > 0:
				_world.shore.set_cell(cell, 0, Vector2i(mask & 15, mask >> 4))


func _unload(chunk: Vector2i) -> void:
	_loaded.erase(chunk)
	for cell in _cells(chunk):
		_world.ground.erase_cell(cell)
		_world.shore.erase_cell(cell)
		_remove_object(cell)


## The cells of a chunk that are inside the map.
func _cells(chunk: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in range(chunk.x * CHUNK, (chunk.x + 1) * CHUNK):
		for y in range(chunk.y * CHUNK, (chunk.y + 1) * CHUNK):
			if x >= 0 and y >= 0 and x < _world.MAP_W and y < _world.MAP_H:
				cells.append(Vector2i(x, y))
	return cells


func _render_cell(cell: Vector2i) -> void:
	var def := TileDefs.get_def(_world.get_tile(cell))
	var r := _rand(cell, 1)
	var coords := Vector2i.ZERO
	var row: Variant = def["ground"]
	if typeof(row) != TYPE_STRING:
		coords = Vector2i(r % 4, int(row))
	elif row == "water":
		coords = Vector2i(0, 0 if _world.water_depth(cell) <= 2 else 1)
	else:  # grass, sometimes with flowers
		var g := _rand(cell, 2)
		if g % 100 < 10:
			coords = Vector2i(5 + (g >> 8) % 3, 3)
		else:
			coords = Vector2i((g >> 8) % 5, 3)
	_world.ground.set_cell(cell, 0, coords)
	_set_object(cell, def)


func _set_object(cell: Vector2i, def: Dictionary) -> void:
	_remove_object(cell)
	if not def.has("object"):
		return
	var art: Dictionary = def["object"]
	var col := int(art["col"]) + _rand(cell, 3) % int(art["variants"])
	var s := Sprite2D.new()
	s.texture = _texture
	s.region_enabled = true
	s.region_rect = Rect2(col * TILE, int(art["row"]) * TILE, TILE, TILE)
	s.position = _world.ground.map_to_local(cell) + Vector2(0, 6)  # y-sort point near the base
	s.offset = Vector2(0, -6)
	_world.add_child(s)
	objects[cell] = s


func _remove_object(cell: Vector2i) -> void:
	if not objects.has(cell):
		return
	var old: Sprite2D = objects[cell]
	old.hide()
	old.queue_free()
	objects.erase(cell)


func _rand(cell: Vector2i, salt: int) -> int:
	return WorldGenerator.cell_rand(_world.world_seed, cell, salt)


func _is_land(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < _world.MAP_W and cell.y < _world.MAP_H \
		and _world.get_tile(cell) != _world.T.WATER


## 8-bit mask of land around a water cell (bit layout matches tools/generate_art.py):
## bits 0-3 = land N, E, S, W; bits 4-7 = land only on the NE, SE, SW, NW diagonal.
func _shore_mask(cell: Vector2i) -> int:
	var n := _is_land(cell + Vector2i(0, -1))
	var e := _is_land(cell + Vector2i(1, 0))
	var s := _is_land(cell + Vector2i(0, 1))
	var w := _is_land(cell + Vector2i(-1, 0))
	var mask := 0
	if n: mask |= 1
	if e: mask |= 2
	if s: mask |= 4
	if w: mask |= 8
	if _is_land(cell + Vector2i(1, -1)) and not n and not e: mask |= 16
	if _is_land(cell + Vector2i(1, 1)) and not e and not s: mask |= 32
	if _is_land(cell + Vector2i(-1, 1)) and not s and not w: mask |= 64
	if _is_land(cell + Vector2i(-1, -1)) and not n and not w: mask |= 128
	return mask
