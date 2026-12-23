class_name TileArt
extends RefCounted
## Builds TileSets/textures from the PNGs in res://assets/art/ (made by tools/generate_art.py).
##
## terrain.png (16px cells, 8 columns x 8 rows):
##   (0,0) shallow water, 4 animation frames across columns 0-3
##   (0,1) deep water,    4 animation frames across columns 0-3
##   row 2: sand x4   row 3: grass x5 + flower grass x3   row 4: forest floor x4   row 5: stone floor x4   row 6: snow x4   row 7: desert x4
## shore.png: 16x16 grid = 256 foam overlays, indexed by an 8-bit neighbour mask (see world.gd).
## objects.png: only row 3 (campfire) is drawn now; trees, rocks and plants come from assets/art/pack/.

const TILE := 16
const EDGE_KINDS := 5
const WATER_FRAMES := 4
const WATER_FRAME_SECONDS := 0.45
const TERRAIN_PATH := "res://assets/art/terrain.png"
const SHORE_PATH := "res://assets/art/shore.png"
const OBJECTS_PATH := "res://assets/art/objects.png"


static func terrain_tileset() -> TileSet:
	var atlas := TileSetAtlasSource.new()
	atlas.texture = load(TERRAIN_PATH)
	atlas.texture_region_size = Vector2i(TILE, TILE)
	for row in 2:  # animated water
		var c := Vector2i(0, row)
		atlas.create_tile(c)
		atlas.set_tile_animation_frames_count(c, WATER_FRAMES)
		for f in WATER_FRAMES:
			atlas.set_tile_animation_frame_duration(c, f, WATER_FRAME_SECONDS)
	for row in TileDefs.ground_rows():
		for x in 4:
			atlas.create_tile(Vector2i(x, row))
	for x in 8:  # grass and flowers
		atlas.create_tile(Vector2i(x, 3))
	return _wrap(atlas)


static func shore_tileset() -> TileSet:
	var atlas := TileSetAtlasSource.new()
	atlas.texture = load(SHORE_PATH)
	atlas.texture_region_size = Vector2i(TILE, TILE)
	for i in 256:
		atlas.create_tile(Vector2i(i & 15, i >> 4))
	return _wrap(atlas)


static func objects_texture() -> Texture2D:
	return load(OBJECTS_PATH)


## Sprite sheets named by "object.sheet" in tiles.json: texture and cell size.
static func object_sheet(sheet: String) -> Dictionary:
	match sheet:
		"trees": return {"texture": load("res://assets/art/pack/trees.png"), "cell": 64}
		"rocks": return {"texture": load("res://assets/art/pack/rocks.png"), "cell": 32}
		"plants": return {"texture": load("res://assets/art/pack/plants.png"), "cell": 48}
	return {"texture": objects_texture(), "cell": TILE}


## Ground transitions: EDGE_KINDS blocks of 16x16 neighbour-mask tiles, stacked downwards.
static func edge_tileset() -> TileSet:
	return _grid_tileset("res://assets/art/edges.png", 16, 16 * EDGE_KINDS)


static func decor_tileset() -> TileSet:
	return _grid_tileset("res://assets/art/pack/decor.png", 8, 6)


static func _grid_tileset(path: String, columns: int, rows: int) -> TileSet:
	var atlas := TileSetAtlasSource.new()
	atlas.texture = load(path)
	atlas.texture_region_size = Vector2i(TILE, TILE)
	for x in columns:
		for y in rows:
			atlas.create_tile(Vector2i(x, y))
	return _wrap(atlas)


static func _wrap(atlas: TileSetAtlasSource) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_source(atlas)
	return ts
