class_name Cliffs
extends Node2D
## Draws the hills (2.5, heights.gd) over the ground, so that you always see which side is
## higher (D-088): rock faces to the south, walls to the east and west, a light rim on the
## high side, a dark band all around on the low side, and a gap in it where a slope leads up.
## Every level that is not yours is tinted, with all that stands on it: higher is lighter,
## lower is cooler and darker. The pictures are in cliffs.png and slopes.png
## (tools/draw_cliffs.py). Slopes are see-through: the real ground shows.

const TILE := 16
const LANDS: Array[String] = ["grassland", "forest", "desert", "snow", "swamp", "mountains"]
const BLEND := 16     # columns in cliffs.png
const EDGES := 6      # first row of the edges
const SHADE := 12     # row of the dark band
const SLOPE_ROWS := 3 # rows of slopes.png for each land
const LOOK := 4       # tiles each way that decide the kind of rock, so small patches don't
const LOWER := Color(0.05, 0.08, 0.24, 0.2)    # per level
const HIGHER := Color(1.0, 0.98, 0.86, 0.12)
const LOWER_THINGS := Color(0.82, 0.84, 0.91)  # the same for trees and rocks
const HIGHER_THINGS := Color(1.1, 1.09, 1.05)
const TINT_SECONDS := 0.4
const MIRROR := TileSetAtlasSource.TRANSFORM_FLIP_H

var _world: Node2D
var _heights: Heights
var _tints: Array[TileMapLayer] = []  # one per level
var _rim := TileMapLayer.new()        # on the grid shifted by half a tile
var _faces := TileMapLayer.new()
var _shade := TileMapLayer.new()      # like _rim
var _blends := TileMapLayer.new()
var _slopes := TileMapLayer.new()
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
	_shade.tile_set = pictures
	_shade.position = ChunkRenderer.CORNER_OFFSET
	_faces.tile_set = pictures
	_blends.tile_set = pictures
	_slopes.tile_set = _tiles(load("res://assets/art/slopes.png"))
	for layer: TileMapLayer in [_shade, _rim, _faces, _blends, _slopes]:
		add_child(layer)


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
	for cell: Vector2i in _world._chunks.objects:
		tint(cell, _world._chunks.objects[cell])


## Colours what stands on a cell like the ground there. Leaves see-through trees see-through.
func tint(cell: Vector2i, thing: Sprite2D) -> void:
	var apart := _heights.at(cell) - maxi(0, _level)
	var step := HIGHER_THINGS if apart > 0 else LOWER_THINGS
	var colour := Color.WHITE
	for i in absi(apart):
		colour *= step
	colour.a = thing.modulate.a
	thing.modulate = colour


## Which row of the pictures fits the land here: what most of the ground around it is.
func land_row(cell: Vector2i) -> int:
	var votes := {}
	for step: Vector2i in [Vector2i.ZERO, Vector2i(-LOOK, 0), Vector2i(LOOK, 0), Vector2i(0, -LOOK), Vector2i(0, LOOK)]:
		var row := maxi(0, LANDS.find(_world.biome_at(cell + step).replace("beach", "desert")))
		votes[row] = int(votes.get(row, 0)) + 1
	var best: int = votes.keys()[0]
	for row: int in votes:
		if votes[row] > votes[best]:
			best = row
	return best


func render(cell: Vector2i) -> void:
	if CaveGenerator.is_under(cell):
		return
	_tints[_heights.at(cell) - (1 if _heights.is_face(cell) else 0)].set_cell(cell, 0, Vector2i.ZERO)
	_render_slope(cell)
	if _heights.is_face(cell) and not _heights.is_ramp(cell):
		_render_face(cell)


func _render_face(cell: Vector2i) -> void:
	var level := _heights.at(cell)
	var row := land_row(cell + Vector2i.UP)
	var ends := 0
	if _heights.at(cell + Vector2i.LEFT) < level:  # not against more of the hill
		ends |= 1
	if _heights.at(cell + Vector2i.RIGHT) < level:
		ends |= 2
	_faces.set_cell(cell, 0, Vector2i(posmod(cell.x, 4) + 4 * ends, row))
	var next := cell + Vector2i.RIGHT
	if _heights.is_face(next) and _heights.at(next) == level:
		var other := land_row(next + Vector2i.UP)
		if other != row:
			_blends.set_cell(cell, 0, Vector2i(BLEND + posmod(cell.x, 4), other))


## A natural way up covers three tiles: the ground above it, the slope, and its foot.
func _render_slope(cell: Vector2i) -> void:
	for down: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]:
		for part in 3:
			var ramp := cell - down * (part - 1)
			if _heights.ramp_way(ramp) != down:
				continue
			var first: bool = _heights.is_ramp_start(ramp) if down == Vector2i.DOWN else _heights.is_first_half(ramp)
			var half := 0 if first else 1
			var start := ramp - (Vector2i.ZERO if first else Heights._along(down))
			var at := Vector2i(half, part)
			if down.x != 0:
				at = Vector2i(2 + part, half)
			elif down == Vector2i.UP:
				at = Vector2i(5 + half, 2 - part)
			at.y += SLOPE_ROWS * land_row(start - down)
			_slopes.set_cell(cell, 0, at, MIRROR if down == Vector2i.LEFT else 0)
			return


## The edge where four cells meet: the highest of them has a rim, the others lie in its shade.
func render_corner(at: Vector2i) -> void:
	if CaveGenerator.is_under(at):
		return
	var seen: Array[int] = []   # the level of what you see: a rock face belongs to its foot
	var solid: Array[int] = []  # the level of the land
	for step in ChunkRenderer.QUAD:
		var cell := at + step
		var level := _heights.at(cell)
		var down := _heights.ramp_way(cell)
		if down != Vector2i.ZERO:  # high where it begins and low where it ends: no edge across it
			var side := -step * 2 - Vector2i.ONE
			if side.x * down.x + side.y * down.y > 0:
				level -= 1
			seen.append(level)
		else:
			seen.append(level - (1 if _heights.is_face(cell) else 0))
		solid.append(level)
	var mask := _mask(seen)
	if mask > 0:
		_rim.set_cell(at, 0, Vector2i(mask, EDGES + land_row(at + ChunkRenderer.QUAD[seen.find(seen.max())])))
	mask = _mask(solid)
	if mask > 0:
		_shade.set_cell(at, 0, Vector2i(mask, SHADE))


static func _mask(levels: Array[int]) -> int:
	var top: int = levels.max()
	if levels.min() == top:
		return 0
	var mask := 0
	for i in 4:
		if levels[i] == top:
			mask |= 1 << i
	return mask


func erase(cell: Vector2i) -> void:
	for layer: TileMapLayer in _tints + [_rim, _shade, _faces, _blends, _slopes]:
		layer.erase_cell(cell)
