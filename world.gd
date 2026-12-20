extends Node2D

const TILE := 16
const MAP_W := 128
const MAP_H := 128

enum T { WATER, SAND, GRASS, FOREST, ROCK }
const COLORS := [
	Color("2b5fa8"), Color("e0cf8f"), Color("4c9a3b"),
	Color("2d6a2a"), Color("7d7d85"),
]

@export var world_seed: int = 0

var layer := TileMapLayer.new()
var player := Player.new()
var _grid := {}  # Vector2i -> T


func _ready() -> void:
	if world_seed == 0:
		world_seed = randi()
	layer.tile_set = _make_tileset()
	add_child(layer)
	_generate()
	add_child(player)
	player.position = _find_spawn()


func _make_tileset() -> TileSet:
	var img := Image.create(TILE * COLORS.size(), TILE, false, Image.FORMAT_RGBA8)
	for i in COLORS.size():
		img.fill_rect(Rect2i(i * TILE, 0, TILE, TILE), COLORS[i])
	var atlas := TileSetAtlasSource.new()
	atlas.texture = ImageTexture.create_from_image(img)
	atlas.texture_region_size = Vector2i(TILE, TILE)
	for i in COLORS.size():
		atlas.create_tile(Vector2i(i, 0))
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_source(atlas)
	return ts


func _generate() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = world_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.03
	noise.fractal_octaves = 4
	var center := Vector2(MAP_W / 2.0, MAP_H / 2.0)
	for x in MAP_W:
		for y in MAP_H:
			var d := Vector2(x, y).distance_to(center) / (MAP_W / 2.0)
			var h := noise.get_noise_2d(x, y) + 0.3 - d * d  # island falloff
			var t := T.ROCK
			if h < -0.15: t = T.WATER
			elif h < -0.05: t = T.SAND
			elif h < 0.3: t = T.GRASS
			elif h < 0.5: t = T.FOREST
			_grid[Vector2i(x, y)] = t
			layer.set_cell(Vector2i(x, y), 0, Vector2i(t, 0))


func is_walkable(world_pos: Vector2) -> bool:
	var cell := layer.local_to_map(layer.to_local(world_pos))
	var t = _grid.get(cell, T.WATER)
	return t != T.WATER and t != T.ROCK


func _find_spawn() -> Vector2:
	var center := Vector2i(MAP_W / 2, MAP_H / 2)
	var best := center
	var best_d := INF
	for cell in _grid.keys():
		if _grid[cell] == T.GRASS:
			var d: float = Vector2(cell - center).length()
			if d < best_d:
				best_d = d
				best = cell
	return layer.map_to_local(best)
