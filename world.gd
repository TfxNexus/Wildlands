extends Node2D

signal tile_changed(cell: Vector2i, old_type: int, new_type: int)

const TILE := 16
const MAP_W := 128
const MAP_H := 128

enum T { WATER, SAND, GRASS, FOREST, ROCK }
const COLORS := [
	Color("2b5fa8"), Color("e0cf8f"), Color("4c9a3b"),
	Color("2d6a2a"), Color("7d7d85"),
]


## Outline drawn on the tile the player is facing.
class TargetMarker extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(-8, -8, 16, 16), Color(1, 1, 1, 0.9), false, 1.0)


@export var world_seed: int = 0

var layer := TileMapLayer.new()
var player := Player.new()
var inventory := Inventory.new()

var _grid := {}  # Vector2i -> T
var _marker := TargetMarker.new()


func _ready() -> void:
	if world_seed == 0:
		world_seed = randi()
	layer.tile_set = _make_tileset()
	add_child(layer)
	_generate()
	add_child(_marker)
	add_child(player)
	player.position = _find_spawn()
	player.interacted.connect(_on_player_interacted)
	var hud := Hud.new()
	add_child(hud)
	hud.setup(inventory)


func _process(_delta: float) -> void:
	var cell := target_cell()
	_marker.visible = _grid.has(cell)
	_marker.position = layer.map_to_local(cell)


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


# --- Tile queries and changes -------------------------------------------------

func world_to_cell(world_pos: Vector2) -> Vector2i:
	return layer.local_to_map(layer.to_local(world_pos))


## The cell the player is currently facing.
func target_cell() -> Vector2i:
	return world_to_cell(player.global_position) + player.facing


## Tile type at a cell. Cells outside the map count as WATER.
func get_tile(cell: Vector2i) -> int:
	return int(_grid.get(cell, T.WATER))


## Changes a tile (data and visuals) and announces it. Ignores cells outside the map.
func set_tile(cell: Vector2i, type: int) -> void:
	if not _grid.has(cell):
		return
	var old := get_tile(cell)
	_grid[cell] = type
	layer.set_cell(cell, 0, Vector2i(type, 0))
	tile_changed.emit(cell, old, type)


func is_walkable(world_pos: Vector2) -> bool:
	var t := get_tile(world_to_cell(world_pos))
	return t != T.WATER and t != T.ROCK


# --- Interaction --------------------------------------------------------------

func _on_player_interacted() -> void:
	var cell := target_cell()
	match get_tile(cell):
		T.FOREST:
			set_tile(cell, T.GRASS)
			inventory.add("wood", randi_range(2, 4))
		T.ROCK:
			set_tile(cell, T.GRASS)
			inventory.add("stone", randi_range(1, 3))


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