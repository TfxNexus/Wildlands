class_name ChunkRenderer
extends RefCounted
## Draws only the chunks near the player. The map data stays complete in world.gd;
## this creates and frees the tiles and sprites as you move.

const CHUNK := 16          # tiles per side
const LOAD_RADIUS := Vector2i(2, 1)  # chunks each way; the screen is wider than tall
const KEEP_RADIUS := Vector2i(3, 2)  # further than this is freed (the gap stops flicker at borders)
const TILE := 16
const DECOR_PERCENT := 14
const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const CORNERS: Array[Vector2i] = [Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]
const FADE_ALPHA := 0.45   # a tree in front of the player turns see-through
const FRAME_SECONDS := 0.16  # campfire flicker

var objects := {}  # Vector2i -> Sprite2D (trees, rocks, bushes) in drawn chunks

var _world: Node2D  # world.gd: tile data, and the parent of the sprites for y-sorting
var _loaded := {}   # chunk Vector2i -> true
var _center := Vector2i(-9999, -9999)
var _sheets := {}    # sheet name -> {"texture", "cell"}
var _animated := {}  # Vector2i -> [first column, frame count]
var _time := 0.0
var _edges: Array[TileMapLayer] = []  # one layer per terrain, lowest priority first
var _decor := TileMapLayer.new()
var _faded: Array[Sprite2D] = []
var _wind := _make_wind()  # shared by every tree and bush


static func _make_wind() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void vertex() {
	// only the upper vertices move, in whole pixels; position gives each plant its own phase
	float top = step(VERTEX.y, -16.0);
	float phase = MODEL_MATRIX[3].x * 0.05 + MODEL_MATRIX[3].y * 0.03;
	// a steady breeze plus a slower gust
	VERTEX.x += top * round(sin(TIME * 1.4 + phase) + 0.6 * sin(TIME * 0.45 + phase * 0.3));
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


func _init(world: Node2D) -> void:
	_world = world
	var edge_set := TileArt.edge_tileset()
	for i in TileArt.EDGE_KINDS:
		var layer := TileMapLayer.new()
		layer.tile_set = edge_set
		layer.z_index = -2  # same as the ground, drawn after it
		_world.add_child(layer)
		_edges.append(layer)
	_decor.tile_set = TileArt.decor_tileset()
	_decor.z_index = -1
	_world.add_child(_decor)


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
	# the neighbours' transitions depend on this cell too
	for offset in SIDES + CORNERS:
		if is_drawn(cell + offset):
			_render_edges(cell + offset)


## Makes big sprites see-through when they cover the player, or anything in `others`
## (campfires, slimes, rabbits).
func fade_around(pos: Vector2, others: Array[Vector2] = []) -> void:
	for s in _faded:
		if is_instance_valid(s):
			s.modulate.a = 1.0
	_faded.clear()
	_fade_covering(pos)
	for other in others:
		_fade_covering(other)


func _fade_covering(pos: Vector2) -> void:
	var here: Vector2i = _world.world_to_cell(pos)
	for x in range(-2, 3):
		for y in range(0, 5):
			var s: Sprite2D = objects.get(here + Vector2i(x, y))
			if s == null or s.region_rect.size.y <= TILE or s.position.y <= pos.y:
				continue
			var size: float = s.region_rect.size.y
			if absf(s.position.x + s.offset.x - pos.x) < size * 0.35 and s.position.y - pos.y < size * 0.8:
				s.modulate.a = FADE_ALPHA
				_faded.append(s)


## Steps the frames of animated objects (campfires).
func animate(delta: float) -> void:
	_time += delta
	for cell: Vector2i in _animated:
		var s: Sprite2D = objects[cell]
		var info: Array = _animated[cell]
		var frame := int(_time / FRAME_SECONDS) % int(info[1])
		s.region_rect.position.x = (int(info[0]) + frame) * s.region_rect.size.x


func _render_edges(cell: Vector2i) -> void:
	for layer in _edges:
		layer.erase_cell(cell)
	if cell.x < 0 or cell.y < 0 or cell.x >= _world.MAP_W or cell.y >= _world.MAP_H:
		return
	if _world.get_tile(cell) == _world.T.WATER:
		return
	var own := int(TileDefs.get_def(_world.get_tile(cell)).get("edge", -1))
	var masks := {}
	for i in 4:
		var kind := _edge_of(cell + SIDES[i])
		if kind > own:
			masks[kind] = int(masks.get(kind, 0)) | (1 << i)
	for i in 4:
		var kind := _edge_of(cell + CORNERS[i])
		# a corner only matters when neither side next to it already covers it
		if kind > own and int(masks.get(kind, 0)) & ((1 << i) | (1 << ((i + 1) % 4))) == 0:
			masks[kind] = int(masks.get(kind, 0)) | (16 << i)
	for kind: int in masks:
		var mask: int = masks[kind]
		_edges[kind].set_cell(cell, 0, Vector2i(mask & 15, kind * 16 + (mask >> 4)))


func _edge_of(cell: Vector2i) -> int:
	return int(TileDefs.get_def(_world.get_tile(cell)).get("edge", -1))


func _load(chunk: Vector2i) -> void:
	_loaded[chunk] = true
	for cell in _cells(chunk):
		_render_cell(cell)
		_render_edges(cell)
		if _world.get_tile(cell) == _world.T.WATER:
			var mask := _shore_mask(cell)
			if mask > 0:
				_world.shore.set_cell(cell, 0, Vector2i(mask & 15, mask >> 4))


func _unload(chunk: Vector2i) -> void:
	_loaded.erase(chunk)
	for cell in _cells(chunk):
		_world.ground.erase_cell(cell)
		_world.shore.erase_cell(cell)
		_decor.erase_cell(cell)
		for layer in _edges:
			layer.erase_cell(cell)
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
	_decor.erase_cell(cell)
	if def.has("decor") and _rand(cell, 4) % 100 < DECOR_PERCENT:
		_decor.set_cell(cell, 0, Vector2i(_rand(cell, 5) % 8, int(def["decor"])))


func _set_object(cell: Vector2i, def: Dictionary) -> void:
	_remove_object(cell)
	if not def.has("object"):
		return
	var art: Dictionary = def["object"]
	var col := int(art["col"]) + _rand(cell, 3) % int(art["variants"])
	var sheet_name: String = art.get("sheet", "")
	if not _sheets.has(sheet_name):
		_sheets[sheet_name] = TileArt.object_sheet(sheet_name)
	var size: int = _sheets[sheet_name]["cell"]
	var s := Sprite2D.new()
	s.texture = _sheets[sheet_name]["texture"]
	s.region_enabled = true
	s.region_rect = Rect2(col * size, int(art["row"]) * size, size, size)
	s.position = _world.ground.map_to_local(cell) + Vector2(0, 6)  # y-sort point near the base
	s.offset = Vector2(0, 2 - size / 2.0)  # the bottom of the art sits at the bottom of the cell
	if size > TILE:  # nudge and mirror so forests don't look like a grid
		s.offset.x = _rand(cell, 6) % 7 - 3
		s.flip_h = _rand(cell, 8) % 2 == 0
	if art.get("sway", false):
		s.material = _wind
	if art.has("frames"):
		_animated[cell] = [col, int(art["frames"])]
	_world.add_child(s)
	objects[cell] = s


func _remove_object(cell: Vector2i) -> void:
	if not objects.has(cell):
		return
	var old: Sprite2D = objects[cell]
	old.hide()
	old.queue_free()
	objects.erase(cell)
	_animated.erase(cell)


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
