class_name TileArt
extends RefCounted
## Builds TileSets/textures from the PNGs in res://assets/art/ (made by tools/generate_art.py).
##
## Ground is drawn on a grid shifted by half a tile: each picture covers the meeting point of
## four cells, and its bits say which of them it fills (1 NW, 2 NE, 4 SW, 8 SE). That is what
## makes the coasts and borders round.
##   water.png: 4 animation frames x 17 rows: shallow water, then deep water for masks 0-15
##   ground.png: one row per terrain (sand, stone, desert, forest, grass, snow, swamp, mountain,
##               cave floor (added by tools/import_pixel_crawler.py), then dirt, clay, mud,
##               gravel, ice, white and blue clay (tools/draw_soils.py), and the floor of the Deeps
##               (tools/draw_deeps.py), black sand (tools/draw_isles.py) and
##               the floor of the Core (tools/draw_core.py)):
##               columns 0-15 = masks, columns 16-23 = plain variants
##               columns 24-39 and 40-55 = the masks again with other ragged edges
##   foam.png: 16 masks of the coast's foam and shallows, 4 rows of animation
## objects.png is no longer drawn; what stands on the ground comes from assets/art/pack/.

const TILE := 16
const TERRAINS := 20  # land terrains; "terrain" in tiles.json is 0 for water, 1-16 and 18 for these
const CAVE := 9
const DEEP := 17      # the cave floor of level -2 (chunk_renderer.gd)
const CORE := 19      # and that of level -3
const DUNGEON := 20   # and that of level -4
const BLACK := 18     # the black sand of the fire isles: edges like those of sand
## The terrains from the lowest to the highest: where two meet, the higher one lies over the
## lower. The ones you dig up (10 dirt, 11 clay, 12 mud, 13 gravel, 14 ice, 15 and 16
## white and blue clay) fit in between.
const ORDER: Array[int] = [1, 18, 2, 3, 13, 11, 15, 16, 12, 10, 4, 5, 6, 7, 8, 14, 9, 17, 19, 20]
const DUG_SOILS := 9  # rows of digging.png: only natural ground has soil of its own
const PATHS := 15       # kinds in paths.png ("cover" in tiles.json)
const FLOOR_PATH := "res://assets/art/pack/floor.png"
const FLOORS := 16     # woods, stones and the last four sets in floor.png, 4 rows each ("floor" in tiles.json)
const WATER_FRAMES := 4
const WATER_FRAME_SECONDS := 0.45
const TORCH_PATH := "res://assets/art/pack/torch.png"   # placed and in the hand
const FOAM_FRAME_SECONDS := 0.4
const EDGE_SETS := 3   # ragged borders in ground.png
const HAZARD_VARIANTS := 3
const VENT_COLUMN := 4  # the one hazard that moves: 4 frames across in rows of its own
const VENT_FRAME_SECONDS := 0.22
const OBJECTS_PATH := "res://assets/art/objects.png"


## Also for sheets that are laid out the same, such as the pale sand of shoal.png (seabed.gd).
static func water_tileset(sheet: String = "res://assets/art/water.png") -> TileSet:
	var atlas := TileSetAtlasSource.new()
	atlas.texture = load(sheet)
	atlas.texture_region_size = Vector2i(TILE, TILE)
	for row in 17:
		var c := Vector2i(0, row)
		atlas.create_tile(c)
		atlas.set_tile_animation_frames_count(c, WATER_FRAMES)
		atlas.set_tile_animation_mode(c, TileSetAtlasSource.TILE_ANIMATION_MODE_RANDOM_START_TIMES)  # no grid of sparkles
		for f in WATER_FRAMES:
			atlas.set_tile_animation_frame_duration(c, f, WATER_FRAME_SECONDS)
	return _wrap(atlas)


static func ground_tileset() -> TileSet:
	return _grid_tileset("res://assets/art/ground.png", 8 + 16 * EDGE_SETS, TERRAINS)


static func foam_tileset() -> TileSet:
	var atlas := TileSetAtlasSource.new()
	atlas.texture = load("res://assets/art/foam.png")
	atlas.texture_region_size = Vector2i(TILE, TILE)
	for mask in 16:
		var c := Vector2i(mask, 0)
		atlas.create_tile(c)
		atlas.set_tile_animation_columns(c, 1)   # its steps are below each other
		atlas.set_tile_animation_frames_count(c, WATER_FRAMES)
		for f in WATER_FRAMES:
			atlas.set_tile_animation_frame_duration(c, f, FOAM_FRAME_SECONDS)
	return _wrap(atlas)


static func objects_texture() -> Texture2D:
	return load(OBJECTS_PATH)


## Sprite sheets named by "object.sheet" in tiles.json: texture and cell size. Cells are square
## unless there is a "high".
static func object_sheet(sheet: String) -> Dictionary:
	match sheet:
		"cave": return {"texture": load("res://assets/art/pack/cave.png"), "cell": 24}
		"cave_rock": return {"texture": load("res://assets/art/pack/cave_rock.png"), "cell": 24}
		"deep_rock": return {"texture": load("res://assets/art/pack/deep_rock.png"), "cell": 24}
		"core_rock": return {"texture": load("res://assets/art/pack/core_rock.png"), "cell": 24}
		"dungeon_rock": return {"texture": load("res://assets/art/pack/dungeon_rock.png"), "cell": 24}
		"dungeon_things": return {"texture": load("res://assets/art/dungeon_things.png"), "cell": 48, "high": 64}
		"deeps", "glowcaps": return {"texture": load("res://assets/art/deeps.png"), "cell": 48}
		"carts": return {"texture": load("res://assets/art/carts.png"), "cell": 32}
		"lift": return {"texture": load("res://assets/art/lift.png"), "cell": 48, "high": 72}
		"orchard": return {"texture": load("res://assets/art/orchard.png"), "cell": 64}
		"keeping": return {"texture": load("res://assets/art/keeping.png"), "cell": 32}
		"kitchen": return {"texture": load("res://assets/art/kitchen.png"), "cell": 32}
		"field_things": return {"texture": load("res://assets/art/field_things.png"), "cell": 48}
		"power_big": return {"texture": load("res://assets/art/power_big.png"), "cell": 64, "high": 96}
		"machines": return {"texture": load("res://assets/art/machines.png"), "cell": 48, "high": 64}
		"electric_sprinkler": return {"texture": load("res://assets/art/electric_sprinkler.png"), "cell": 48}
		"power_small": return {"texture": load("res://assets/art/power_small.png"), "cell": 32, "high": 48}
		"settlement": return {"texture": load("res://assets/art/settlement.png"), "cell": 48, "high": 72}
		"guard_tower": return {"texture": load("res://assets/art/guard_tower.png"), "cell": 48, "high": 96}
		"isle_things": return {"texture": load("res://assets/art/isle_things.png"), "cell": 32}
		"trade": return {"texture": load("res://assets/art/trade.png"), "cell": 48, "high": 64}
		"portal": return {"texture": load("res://assets/art/portal.png"), "cell": 48, "high": 64}
		"calling_stone": return {"texture": load("res://assets/art/calling_stone.png"), "cell": 48, "high": 64}
		"defence": return {"texture": load("res://assets/art/defence.png"), "cell": 24}
		"signals": return {"texture": load("res://assets/art/signals.png"), "cell": 24}
		"electric_door": return {"texture": load("res://assets/art/electric_door.png"), "cell": 24, "high": 34}
		"signpost": return {"texture": load("res://assets/art/signpost.png"), "cell": 32, "high": 40}
		"rubble": return {"texture": load("res://assets/art/rubble.png"), "cell": 32}
		"cracks": return {"texture": load("res://assets/art/cracks.png"), "cell": 24}
		"chasm": return {"texture": load("res://assets/art/chasm.png"), "cell": TILE}
		"bridges": return {"texture": load("res://assets/art/bridges.png"), "cell": 48}
		"fallen_star": return {"texture": load("res://assets/art/fallen_star.png"), "cell": 48, "high": 64}
		"season_finds": return {"texture": load("res://assets/art/season_finds.png"), "cell": 32}
		"cave_plants": return {"texture": load("res://assets/art/cave_plants.png"), "cell": 32}
		"deep_things": return {"texture": load("res://assets/art/deep_things.png"), "cell": 48, "high": 64}
		"core_things": return {"texture": load("res://assets/art/core_things.png"), "cell": 48, "high": 64}
		"magma": return {"texture": load("res://assets/art/magma.png"), "cell": TILE}
		"prison": return {"texture": load("res://assets/art/prison.png"), "cell": 16, "high": 32}
		"cave_places": return {"texture": load("res://assets/art/cave_places.png"), "cell": 96}
		"veins": return {"texture": load("res://assets/art/pack/veins.png"), "cell": 24}
		"cave_stairs": return {"texture": load("res://assets/art/cave_stairs.png"), "cell": 32}
		"camp": return {"texture": load("res://assets/art/camp.png"), "cell": 48}
		"climbs": return {"texture": load("res://assets/art/climbs.png"), "cell": 48}
		"climbs_tall": return {"texture": load("res://assets/art/climbs_tall.png"), "cell": 80}
		"torch": return {"texture": load(TORCH_PATH), "cell": 24}
		"stations": return {"texture": load("res://assets/art/pack/stations.png"), "cell": 48}
		"walls": return {"texture": load("res://assets/art/pack/walls.png"), "cell": 24, "high": 34}
		"build": return {"texture": load("res://assets/art/doors.png"), "cell": 24, "high": 34}
		"windows": return {"texture": load("res://assets/art/windows.png"), "cell": 24, "high": 34}
		"low_walls": return {"texture": load("res://assets/art/low_walls.png"), "cell": 24}
		"fences": return {"texture": load("res://assets/art/fences.png"), "cell": 24}
		"halfwalls": return {"texture": load("res://assets/art/halfwalls.png"), "cell": 24, "high": 34}
		"gates": return {"texture": load("res://assets/art/gates.png"), "cell": 24}
		"pillars": return {"texture": load("res://assets/art/pillars.png"), "cell": 24, "high": 34}
		"steps": return {"texture": load("res://assets/art/steps.png"), "cell": 24, "high": 34}
		"joinery": return {"texture": load("res://assets/art/joinery.png"), "cell": 24, "high": 34}
		"props": return {"texture": load("res://assets/art/pack/props.png"), "cell": TILE}
		"trees": return {"texture": load("res://assets/art/pack/trees.png"), "cell": 64}
		"stumps": return {"texture": load("res://assets/art/stumps.png"), "cell": 32}
		"rocks": return {"texture": load("res://assets/art/pack/rocks.png"), "cell": 32}
		"stones": return {"texture": load("res://assets/art/pack/stones.png"), "cell": 32}
		"plants": return {"texture": load("res://assets/art/pack/plants.png"), "cell": 48}
	return {"texture": objects_texture(), "cell": TILE}


static func decor_tileset() -> TileSet:
	var tiles := _grid_tileset("res://assets/art/pack/decor.png", 8, 9)
	var hazards := TileSetAtlasSource.new()  # source 1: dangerous ground
	hazards.texture = load("res://assets/art/hazards.png")
	hazards.texture_region_size = Vector2i(TILE, TILE)
	for x in 6:
		for y in HAZARD_VARIANTS:
			if x != VENT_COLUMN:
				hazards.create_tile(Vector2i(x, y))
	for y in HAZARD_VARIANTS:  # vents steam
		var at := hazard_picture(VENT_COLUMN, y)
		hazards.create_tile(at)
		hazards.set_tile_animation_frames_count(at, 4)
		for f in 4:
			hazards.set_tile_animation_frame_duration(at, f, VENT_FRAME_SECONDS)
	tiles.add_source(hazards, 1)
	var floors := TileSetAtlasSource.new()  # source 2: laid floor
	floors.texture = load(FLOOR_PATH)
	floors.texture_region_size = Vector2i(TILE, TILE)
	for x in 4:
		for y in 4 * FLOORS:
			floors.create_tile(Vector2i(x, y))
	tiles.add_source(floors, 2)
	var dug := TileSetAtlasSource.new()  # source 3: digging
	dug.texture = load("res://assets/art/digging.png")
	dug.texture_region_size = Vector2i(TILE, TILE)
	for x in 4:
		for y in DUG_SOILS:  # soil of its own for every kind of ground
			dug.create_tile(Vector2i(x, y))
	tiles.add_source(dug, 3)
	var paths := TileSetAtlasSource.new()  # source 4: paths, see tools/draw_paths.py
	paths.texture = load("res://assets/art/paths.png")
	paths.texture_region_size = Vector2i(TILE, TILE)
	for x in 16:
		for y in PATHS * 4:
			paths.create_tile(Vector2i(x, y))
	tiles.add_source(paths, 4)
	var lying := TileSetAtlasSource.new()  # source 5: what lies in the caves (cave_regions.gd)
	lying.texture = load("res://assets/art/region_decor.png")
	lying.texture_region_size = Vector2i(TILE, TILE)
	for x in 8:
		for y in CaveRegions.first_row(Levels.LOWEST - 1) - 1:
			lying.create_tile(Vector2i(x, y))
	tiles.add_source(lying, 5)
	var docks := TileSetAtlasSource.new()  # source 6: docks, with their posts below the tile (docks.gd)
	docks.texture = load("res://assets/art/docks.png")
	docks.texture_region_size = Vector2i(16, 40)
	for x in 16:
		for y in 4:
			docks.create_tile(Vector2i(x, y))
			docks.get_tile_data(Vector2i(x, y), 0).texture_origin = Vector2i(0, -4)
	tiles.add_source(docks, 6)   # the numbers stand here: docks.gd loads too late for some scripts
	return tiles


## Where a hazard ("overlay" in tiles.json) is in hazards.png. `roll` picks one of its looks.
static func hazard_picture(overlay: int, roll: int) -> Vector2i:
	var variant := roll % HAZARD_VARIANTS
	return Vector2i(0, HAZARD_VARIANTS + variant) if overlay == VENT_COLUMN else Vector2i(overlay, variant)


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
