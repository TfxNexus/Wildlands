class_name Cliffs
extends Node2D
## Draws the hills (2.5, heights.gd) over the ground: rock faces, ramps, the edges of high
## ground, its shadow, and a tint for every level that is not yours: higher is lighter,
## lower is cooler and darker. The pictures are in cliffs.png (tools/draw_cliffs.py).

const TILE := 16
const LANDS: Array[String] = ["grassland", "forest", "desert", "snow", "swamp", "mountains"]
const RAMP := 16      # columns in cliffs.png
const SHADOW := 18
const RAMP_TOP := 21
const SIDE_RAMP := 16  # columns next to the edges: ramps to the east (west is its mirror) ...
const BACK_RAMP := 20  # ... and to the north, each with the step that covers the edge above
const MIRROR := TileSetAtlasSource.TRANSFORM_FLIP_H
const EDGES := 6      # first row of the edges
const LOWER := Color(0.05, 0.08, 0.24, 0.14)    # per level
const HIGHER := Color(1.0, 0.98, 0.86, 0.09)
const TINT_SECONDS := 0.4

var _world: Node2D
var _heights: Heights
var _tints: Array[TileMapLayer] = []  # one per level
var _rim := TileMapLayer.new()        # on the grid shifted by half a tile
var _faces := TileMapLayer.new()
var _level := -1


func _init(world: Node2D) -> void:
	_world = world
	_heights = world.heights
	var white := Image.create(TILE, TILE, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	var plain := _tiles(ImageTexture.create_from_image(white))
	for i in Heights.TOP + 1:
		var layer := TileMapLayer.new()
		layer.tile_set = plain
		layer.modulate = Color(1, 1, 1, 0)
		_tints.append(layer)
		add_child(layer)
	var pictures := _tiles(load("res://assets/art/cliffs.png"))
	_rim.tile_set = pictures
	_rim.position = ChunkRenderer.CORNER_OFFSET
	_faces.tile_set = pictures
	add_child(_rim)
	add_child(_faces)


static func _tiles(texture: Texture2D) -> TileSet:
	var atlas := TileSetAtlasSource.new()
	atlas.texture = texture
	atlas.texture_region_size = Vector2i(TILE, TILE)
	for x in texture.get_width() / TILE:
		for y in texture.get_height() / TILE:
			atlas.create_tile(Vector2i(x, y))
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(TILE, TILE)
	tiles.add_source(atlas)
	return tiles


## The level the colours are seen from.
func look_from(level: int) -> void:
	if level == _level:
		return
	var at_once := _level < 0
	_level = level
	var fade := create_tween().set_parallel()
	for i in _tints.size():
		var colour := HIGHER if i > level else LOWER
		colour.a *= absi(i - level)
		if at_once:
			_tints[i].modulate = colour
		else:
			fade.tween_property(_tints[i], "modulate", colour, TINT_SECONDS)
	fade.tween_interval(0.01)  # a tween needs something to do


## Which row of cliffs.png fits the land here.
func land_row(cell: Vector2i) -> int:
	return maxi(0, LANDS.find(_world.biome_at(cell).replace("beach", "desert")))


func render(cell: Vector2i) -> void:
	if CaveGenerator.is_under(cell):
		return
	var level := _heights.surface(cell)
	_tints[level].set_cell(cell, 0, Vector2i.ZERO)
	if _render_side_ramp(cell):
		return
	var picture := _picture(cell, level)
	if picture.x >= 0:
		_faces.set_cell(cell, 0, picture)


## A ramp on another side than the southern one, or the ground right above it.
func _render_side_ramp(cell: Vector2i) -> bool:
	if _heights.at(cell) == 0:
		return false
	for down in Heights.SIDES:
		for over: int in [0, 1]:
			var ramp := cell + down * over
			if _heights.ramp_way(ramp) != down:
				continue
			var half := 0 if _heights.is_first_half(ramp) else 1
			var column := (BACK_RAMP if down == Vector2i.UP else SIDE_RAMP) + 2 * over + half
			_faces.set_cell(cell, 0, Vector2i(column, EDGES + land_row(cell)), MIRROR if down == Vector2i.LEFT else 0)
			return true
	return false


func _picture(cell: Vector2i, level: int) -> Vector2i:
	if _heights.is_face(cell):
		var row := land_row(cell + Vector2i.UP)
		if _heights.is_ramp(cell):
			return Vector2i(RAMP + (0 if _heights.is_ramp_start(cell) else 1), row)
		var ends := 0
		if _heights.at(cell + Vector2i.LEFT) == level:  # not against more of the hill
			ends |= 1
		if _heights.at(cell + Vector2i.RIGHT) == level:
			ends |= 2
		return Vector2i(posmod(cell.x, 4) + 4 * ends, row)
	var below := cell + Vector2i.DOWN
	if _heights.is_face(below) and _heights.is_ramp(below):
		return Vector2i(RAMP_TOP + (0 if _heights.is_ramp_start(below) else 1), land_row(cell))
	var shade := 0
	if _heights.is_face(cell + Vector2i.UP) and not _heights.is_ramp(cell + Vector2i.UP):
		shade |= 1
	if _heights.at(cell + Vector2i.LEFT) > level and _heights.way(cell + Vector2i.LEFT) != Vector2i.RIGHT:
		shade |= 2
	return Vector2i(SHADOW + shade - 1, 0) if shade > 0 else Vector2i(-1, 0)


## The edge where four cells meet: the highest of them has a rim.
func render_corner(at: Vector2i) -> void:
	if CaveGenerator.is_under(at):
		return
	var levels: Array[int] = []
	for step in ChunkRenderer.QUAD:
		levels.append(_heights.surface(at + step))
	var top: int = levels.max()
	if levels.min() == top:
		return
	var mask := 0
	for i in 4:
		if levels[i] == top:
			mask |= 1 << i
	_rim.set_cell(at, 0, Vector2i(mask, EDGES + land_row(at + ChunkRenderer.QUAD[levels.find(top)])))


func erase(cell: Vector2i) -> void:
	for layer in _tints:
		layer.erase_cell(cell)
	_rim.erase_cell(cell)
	_faces.erase_cell(cell)
