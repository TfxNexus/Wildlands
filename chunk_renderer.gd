class_name ChunkRenderer
extends RefCounted
## Draws only the chunks near the player. The map data stays complete in world.gd;
## this creates and frees the tiles and sprites as you move.

const CHUNK := 16          # tiles per side
const TILE := 16
const DECOR_PERCENT := 14
const CORNER_OFFSET := Vector2(-8, -8)  # the half-tile shift of the rounded ground grid
# the four cells that meet at a corner-grid cell, in mask bit order
const QUAD: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]
const FADE_ALPHA := 0.45   # a tree in front of the player turns see-through
const FRAME_SECONDS := 0.16  # campfire flicker
const BUILT_SHEETS: Array[String] = ["walls", "build", "cave", "cave_rock", "deep_rock", "core_rock", "dungeon_rock", "dungeon_things", "deeps", "deep_things", "core_things", "fallen_star", "cave_places", "prison", "carts", "lift", "signpost", "orchard", "keeping", "kitchen", "field_things", "power_big", "power_small", "machines", "electric_sprinkler", "settlement", "guard_tower", "defence", "calling_stone", "portal", "signals", "electric_door", "trade", "works", "chasm", "bridges", "cave_stairs", "camp", "stations", "torch", "climbs", "climbs_tall",
	"windows", "fences", "halfwalls", "gates", "pillars", "low_walls", "steps", "joinery"]  # sit exactly on the grid
const RAILS := 6         # "cover" of the rails, which only join each other (carts.gd)
const CLIMB_FOOT := 8     # px of a ladder that stand below its tile
const STEPS_BACK := 14    # px from the foot of a staircase to its far end
const LOW_DOOR := 4       # column of low_walls.png
const FLOOR_REPEAT := 4   # tiles: the planks in floor.png go on over 4 x 4 tiles
# the tiles around a rock, in the bit order of cave_rock.png: N, E, S, W, NE, SE, SW, NW
const ROCK_AROUND: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),
	Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]
const GLOW_TILES := 2       # tiles each way that an ore lights the rock around it
const GLOW_SIZE := 80
const PORTAL_GLOW := 74.0
const GLOW_ENERGY := 1.0   # of plants that shine
const MAGMA_GLOW := 104.0   # px
const MAGMA_LIT := 6        # tiles between its lights: 16 is all that a patch of ground can show
const ROCK_BESIDE: Array[int] = [3, 6, 12, 9]  # the two sides next to each corner, as bits

var objects := {}  # Vector2i -> Sprite2D (trees, rocks, bushes) in drawn chunks

var _world: Node2D  # world.gd: tile data, and the parent of the sprites for y-sorting
var _loaded := {}   # chunk Vector2i -> true
var _center := Vector2i(-9999, -9999)
var _radius := Vector2i.ZERO  # chunks each way, from the size of the view
var _sheets := {}    # sheet name -> {"texture", "cell"}
var _lit := {}       # Vector2i -> {ore cell: ore number}, the rock an ore lights
var _foot: Texture2D = load("res://assets/art/rock_foot.png")
var _glow: Texture2D = load("res://assets/art/pack/ore_glow.png")
var _animated := {}  # Vector2i -> [first column, frame count]
var _time := 0.0
var _open: Sheets                     # the ground under the open sky and in the caves
var blend := GroundBlend.new()   # softens the lines between biomes
var cliffs: Cliffs                    # null in a world without hills
var _faded: Array[Sprite2D] = []
var _low := {}                        # walls between you and the room you are in: drawn knee high
var _low_for := []                    # where you stood when that was worked out
static var _magma := _make_magma()
static var _wind := _make_wind()  # shared by every plant that looks the same all year
static var _tree := _make_wind("season_plant(COLOR.rgb, own, int(UV.x * 4.0) == 1, true)")   # column 1 is the one with needles
static var _bush := _make_wind("season_plant(COLOR.rgb, own, false, false)")
static var _tufts := _make_wind("season_ground(COLOR.rgb, world)", false)


## The layers that the ground is drawn on: these here, and another set for the inside of a hill.
class Sheets:
	var water: TileMapLayer
	var shore: TileMapLayer
	var deep: TileMapLayer               # rounded patches of deeper water
	var terrain: Array[TileMapLayer] = []  # one layer per land terrain, in TileArt.ORDER
	var decor := TileMapLayer.new()

	## The layers go into `holder` from the bottom up, except the last three.
	func _init(holder: Node2D, water_: TileMapLayer, shore_: TileMapLayer) -> void:
		water = water_
		shore = shore_
		deep = ChunkRenderer._corner_layer(holder, water.tile_set)
		var ground_set := TileArt.ground_tileset()
		for i in TileArt.TERRAINS:
			terrain.append(ChunkRenderer._corner_layer(holder, ground_set))
		decor.tile_set = TileArt.decor_tileset()

	func erase(cell: Vector2i) -> void:
		water.erase_cell(cell)
		decor.erase_cell(cell)

	func erase_corner(at: Vector2i) -> void:
		shore.erase_cell(at)
		deep.erase_cell(at)
		for layer in terrain:
			layer.erase_cell(at)


## `colour`: what the season makes of it (season.gdshaderinc).
static func _make_wind(colour: String = "", moves: bool = true) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
""" + ('#include "res://season.gdshaderinc"\n' if colour != "" else "") + """uniform float sway = 1.0;
varying flat float own;
varying vec2 world;
void vertex() {
	own = fract(sin(dot(floor(MODEL_MATRIX[3].xy), vec2(12.9898, 78.233))) * 43758.5453);
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	// only the upper vertices move, in whole pixels; position gives each plant its own phase
	float top = step(VERTEX.y, -16.0);
	float phase = MODEL_MATRIX[3].x * 0.05 + MODEL_MATRIX[3].y * 0.03;
	// a steady breeze plus a slower gust
	VERTEX.x += sway * top * round(sin(TIME * 1.4 + phase) + 0.6 * sin(TIME * 0.45 + phase * 0.3));
}
""" + ("void fragment() {\n	COLOR.rgb = %s;\n}\n" % colour if colour != "" else "")
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("sway", 1.0 if moves else 0.0)
	return material


static func set_sway(on: bool) -> void:
	for paint: ShaderMaterial in [_wind, _tree, _bush]:
		paint.set_shader_parameter("sway", 1.0 if on else 0.0)


func _init(world: Node2D) -> void:
	_world = world
	var holder := Node2D.new()  # keeps these layers in this order despite y-sorting
	holder.z_index = -2
	_world.add_child(holder)
	_open = Sheets.new(holder, _world.ground, _world.shore)
	for i in TileArt.TERRAINS:
		_open.terrain[i].material = blend.material_for(TileArt.ORDER[i])
	if _world.regions != null:
		_open.terrain[TileArt.ORDER.find(TileArt.CAVE)].material = _world.regions.floor_paint
		_open.terrain[TileArt.ORDER.find(TileArt.DEEP)].material = _world.deep_regions.floor_paint
		_open.terrain[TileArt.ORDER.find(TileArt.CORE)].material = _world.core_regions.floor_paint
		_open.terrain[TileArt.ORDER.find(TileArt.DUNGEON)].material = _world.dungeon_regions.floor_paint
	if _world.heights.hilly:
		cliffs = Cliffs.new(_world)
		holder.add_child(cliffs)
	if _world.seabed != null:
		holder.add_child(_world.seabed)   # in the water, under all land
		holder.move_child(_world.seabed, _open.deep.get_index() + 1)
	holder.add_child(_world.shore)   # over the ground, under everything that lies on it, such as a low bridge
	_open.decor.z_index = -1
	_open.decor.material = _tufts
	_world.add_child(_open.decor)


static func _corner_layer(holder: Node2D, tiles: TileSet) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.tile_set = tiles
	layer.position = CORNER_OFFSET
	holder.add_child(layer)
	return layer


static func chunk_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(cell.x / float(CHUNK)), floori(cell.y / float(CHUNK)))


func drawn() -> Array:
	return _loaded.keys()


func is_drawn(cell: Vector2i) -> bool:
	return _loaded.has(chunk_of(cell))


func loaded_count() -> int:
	return _loaded.size()


## Loads and frees chunks for a viewer standing on this cell. Cheap if nothing changed.
func update_around(cell: Vector2i) -> void:
	var center := chunk_of(cell)
	var radius := ViewZoom.load_radius()
	if center == _center and radius == _radius:
		return
	_center = center
	_radius = radius
	var keep := radius + Vector2i.ONE  # the gap stops flicker at borders
	for chunk: Vector2i in _loaded.keys():
		if absi(chunk.x - center.x) > keep.x or absi(chunk.y - center.y) > keep.y:
			_unload(chunk)
	for x in range(center.x - radius.x, center.x + radius.x + 1):
		for y in range(center.y - radius.y, center.y + radius.y + 1):
			if not _loaded.has(Vector2i(x, y)):
				_load(Vector2i(x, y))


## Redraws one cell after it changed. Cells in unloaded chunks are drawn when they load.
func refresh(cell: Vector2i) -> void:
	if is_drawn(cell):
		_render_cell(cell)
	# four corner-grid cells touch this cell
	for offset in QUAD:
		if is_drawn(cell - offset):
			_render_corner(cell - offset)
	# walls, doors and paths join up with their neighbours
	for step: Vector2i in _world.DIRS4:
		var next := cell + step
		if is_drawn(next) and _world.cover_at(next) != WorldData.NOTHING:
			_draw_cover(next)
		var def := TileDefs.get_def(_world.get_tile(next))
		if TileDefs.joins_up(def) and is_drawn(next):
			_set_object(next, def)
	for step in ROCK_AROUND:
		var near := TileDefs.get_def(_world.get_tile(cell + step))
		if (near.get("rock", false) or near.has("chasm") or near.has("span") or near.has("deadly")) and is_drawn(cell + step):
			_set_object(cell + step, near)
	var below := TileDefs.get_def(_world.get_tile(cell + Vector2i.DOWN * 2))   # a chasm is darker further down
	if below.has("chasm") and is_drawn(cell + Vector2i.DOWN * 2):
		_set_object(cell + Vector2i.DOWN * 2, below)


## Redraws many cells at once, each corner and neighbour only once. `coast` holds the cells
## that turned from water into land or back.
func refresh_many(cells: Dictionary, coast: Dictionary) -> void:
	var corners := {}
	var near := {}
	for cell: Vector2i in cells:
		if is_drawn(cell):
			_render_cell(cell)
		for offset in QUAD:
			corners[cell - offset] = true
		for step in ROCK_AROUND:
			if not cells.has(cell + step):
				near[cell + step] = true
	for cell: Vector2i in coast:
		for x in range(-3, 5):
			for y in range(-3, 5):
				corners[cell + Vector2i(x, y)] = true
	for cell: Vector2i in near:
		if not is_drawn(cell):
			continue
		if _world.cover_at(cell) != WorldData.NOTHING:
			_draw_cover(cell)
		var def := TileDefs.get_def(_world.get_tile(cell))
		if TileDefs.joins_up(def) or def.get("rock", false):
			_set_object(cell, def)
	for at: Vector2i in corners:
		if is_drawn(at):
			_render_corner(at)


## Redraws the ground around a cell: the colour of water depends on how far the land is.
func refresh_corners(cell: Vector2i, reach: int) -> void:
	for x in range(-reach, reach + 2):
		for y in range(-reach, reach + 2):
			if is_drawn(cell + Vector2i(x, y)):
				_render_corner(cell + Vector2i(x, y))


## Which tiles around a cell are cave rock, in ROCK_AROUND order. A corner only counts
## when both tiles beside it are rock too: otherwise it can't be seen.
func rock_mask(cell: Vector2i) -> int:
	var mask := 0
	for i in 8:
		if i >= 4 and mask & ROCK_BESIDE[i - 4] != ROCK_BESIDE[i - 4]:
			continue
		if TileDefs.get_def(_world.get_tile(cell + ROCK_AROUND[i])).get("rock", false):
			mask |= 1 << i
	return mask


## The same for a chasm, with the bridges over it.
func _chasm_mask(cell: Vector2i) -> int:
	var mask := 0
	for i in 8:
		if (i < 4 or mask & ROCK_BESIDE[i - 4] == ROCK_BESIDE[i - 4]) and _is_chasm(cell + ROCK_AROUND[i]):
			mask |= 1 << i
	return mask


func _is_chasm(cell: Vector2i) -> bool:
	return TileDefs.get_def(_world.get_tile(cell)).has("chasm")


## Where the picture of a chasm is in chasm.png (tools/draw_chasms.py).
func _chasm_region(cell: Vector2i) -> Rect2:
	var mask := _chasm_mask(cell)
	var depth := 0 if not mask & 1 else 1 if not _is_chasm(cell + Vector2i.UP * 2) else 2
	return Rect2(Vector2(mask % 16 + 16 * posmod(cell.x, 4), mask / 16 + 16 * posmod(cell.y, 2) + 32 * depth) * TILE, Vector2(TILE, TILE))


## Which of its neighbours are magma too, the corners in the other direction (tools/draw_core.py).
func _magma_region(cell: Vector2i) -> Rect2:
	var mask := 0
	for i in ROCK_AROUND.size():
		mask |= int(TileDefs.get_def(_world.get_tile(cell + ROCK_AROUND[i])).has("deadly")) << i
	return Rect2(Vector2(mask % 16, mask / 16) * TILE, Vector2(TILE, TILE))


static func _make_magma() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://magma.gdshader")
	return paint


## Its walls have the colour of the rock around.
func _chasm_colour(cell: Vector2i) -> Color:
	var regions: CaveRegions = _world.regions_of(cell)
	return Color(String(regions.map_colours(cell)[1])).lerp(Color.WHITE, 0.45) if regions != null else Color.WHITE


## A bridge that lies low, over a chasm or water of the caves. The sprite of the cell is the rope
## in front, which hides the legs of whoever walks there; the planks are flat on the ground.
func _dress_span(s: Sprite2D, cell: Vector2i, def: Dictionary) -> void:
	var middle: Vector2 = _world.cell_to_world(cell) - s.position
	var across: bool = def["span"] == "east"
	var column: int = _world.bridges.column_of(cell)
	if def.has("chasm"):
		_flat(s, load("res://assets/art/chasm.png"), _chasm_region(cell), middle).self_modulate = _chasm_colour(cell)
	else:
		_flat(s, load("res://assets/art/bridges.png"), Rect2(48 * (0 if across else 1), 144, 48, 48), middle + Vector2(3, 6))
	_flat(s, load("res://assets/art/bridges.png"), Rect2(48 * column, 0 if across else 96, 48, 48), middle)
	s.region_rect = Rect2(48 * column, 48, 48, 48)
	s.offset = middle
	if not across:
		s.self_modulate.a = 0.0   # its ropes are at the sides


func _flat(onto: Sprite2D, texture: Texture2D, region: Rect2, at: Vector2) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = texture
	part.region_enabled = true
	part.region_rect = region
	part.z_index = -1
	part.position = at
	onto.add_child(part)
	return part


## Which sides of a cell have a wall, window or door: 1 north, 2 east, 4 south, 8 west.
## A fence or gate also joins other fences. `also`: cells where more of `type` is about to go.
func wall_mask(cell: Vector2i, type: int = -1, also: Dictionary = {}) -> int:
	var mask := 0
	var fence: bool = TileDefs.get_def(_world.get_tile(cell) if type < 0 else type).get("fence", false)
	for i in 4:
		if _world.storeys.is_gap(cell + _world.DIRS4[i]) and not also.has(cell + _world.DIRS4[i]):
			continue
		var next := TileDefs.get_def(_world.get_tile(cell + _world.DIRS4[i]))
		if next.get("connects", false) or (fence and next.get("fence", false)) or also.has(cell + _world.DIRS4[i]):
			mask |= 1 << i
	return mask


## Which sides of a table, counter or bench have another one, of any wood. `also` as in wall_mask().
func join_mask(cell: Vector2i, type: int, also: Dictionary = {}) -> int:
	var mask := 0
	var mine: String = TileDefs.get_def(type)["joins"]
	for i in 4:
		var next: Vector2i = cell + _world.DIRS4[i]
		if also.has(next) or (not _world.storeys.is_gap(next) and TileDefs.get_def(_world.get_tile(next)).get("joins", "") == mine):
			mask |= 1 << i
	return mask


## Doors stand open while someone is in the doorway.
func open_doors(walker: Vector2, others: Array = []) -> void:
	for cell: Vector2i in objects:
		if not TileDefs.is_door(_world.get_tile(cell)):
			continue
		var s: Sprite2D = objects[cell]
		var middle: Vector2 = _world.cell_to_world(cell)
		var near: bool = walker.distance_to(middle) < TILE * 0.9 or others.any(func(one: Node2D) -> bool: return one.position.distance_to(middle) < TILE * 0.9)
		s.region_rect.position.x = ((LOW_DOOR if _low.has(cell) else _door_column(cell)) + (1 if near else 0)) * s.region_rect.size.x


## Inside a house the walls in front of you drop, so that you see the whole room (D-105).
## `built` counts the changes to the map.
func lower_walls(here: Vector2i, built: int) -> void:
	if _low_for == [here, built]:
		return
	_low_for = [here, built]
	var low := {}
	if _world.building.is_wall(here):   # in the doorway it stays as it was
		low = _low.duplicate()
	else:
		for cell: Vector2i in _world.building.room(here):
			var wall := cell + Vector2i.DOWN
			var def := TileDefs.get_def(_world.get_tile(wall))
			if def.get("connects", false) and (not def.has("door") or _door_column(wall) == 0):
				low[wall] = true
	var changed := {}
	for wall: Vector2i in low.merged(_low):
		if low.has(wall) != _low.has(wall):
			changed[wall] = true
			for step: Vector2i in _world.DIRS4:
				changed[wall + step] = true
	_low = low
	for cell: Vector2i in changed:
		var def := TileDefs.get_def(_world.get_tile(cell))
		if objects.has(cell) and def.get("connects", false):
			_set_object(cell, def)


## Columns 0 and 1: a door in a wall running east-west; 2 and 3: north-south.
func _door_column(cell: Vector2i, type: int = -1) -> int:
	var mask := wall_mask(cell, type)
	return 2 if mask & 5 != 0 and mask & 10 == 0 else 0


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
			if x == 0 and y == 0 and not TileDefs.is_walkable(_world.get_tile(here)):
				continue  # a campfire doesn't hide itself
			var s: Sprite2D = objects.get(_world.heights.real(here + Vector2i(x, y)))
			if s == null or not s.visible or s.z_index < 0 or s.region_rect.size.y <= TILE or s.position.y <= pos.y:
				continue
			if _world.controls != null and _world.controls.aim.hides(s, pos):
				s.modulate.a = FADE_ALPHA
				_faded.append(s)


## Steps the frames of animated objects (campfires).
func animate(delta: float) -> void:
	blend.update()
	if _world.regions != null:
		_world.regions.update()
		_world.deep_regions.update()
		_world.core_regions.update()
		_world.dungeon_regions.update()
	_time += delta
	for cell: Vector2i in _animated:
		var s: Sprite2D = objects[cell]
		var info: Array = _animated[cell]
		var frame := int(_time / FRAME_SECONDS) % int(info[1])
		s.region_rect.position.x = (int(info[0]) + frame) * s.region_rect.size.x


## Draws the ground where four cells meet. Higher terrains are painted over lower ones.
func _render_corner(at: Vector2i, onto: Sheets = _open) -> void:
	onto.erase_corner(Levels.flat(at))
	var levels: Array[int] = []
	var land := 0
	var deep := 0
	var under_rock := false   # no foam up on the cliff
	for i in 4:
		var cell := at + QUAD[i]
		var level := TileArt.ORDER.find(_terrain(cell)) + 1  # 0 is water
		if level > 0 and onto == _open and _world.inside.runs_in(cell):
			level = 0   # a river that goes on into the hill keeps its banks
			under_rock = true
		levels.append(level)
		if level > 0:
			land |= 1 << i
		elif _world.water_depth(cell) > 2 and not _world.seabed.is_bank(cell):
			deep |= 1 << i
	if land != 15 and deep > 0:
		onto.deep.set_cell(Levels.flat(at), 0, Vector2i(0, 1 + deep))
	if land == 0:
		return
	if land != 15 and not (under_rock and _world.heights.is_face(at)):
		onto.shore.set_cell(Levels.flat(at), 0, Vector2i(land, 0))
	for level in range(1, TileArt.TERRAINS + 1):
		# the lowest land always reaches the water, so coasts keep a sandy rim
		if not (levels.has(level) or (level == 1 and land != 15)):
			continue
		var mask := 0
		for i in 4:
			if levels[i] >= level:
				mask |= 1 << i
		var edges := _rand(at, 11) % TileArt.EDGE_SETS
		var terrain := TileArt.ORDER[level - 1]
		var column := mask + (8 + 16 * edges if edges > 0 else 0) if mask != 15 else 16 + _variant(at, terrain)
		onto.terrain[level - 1].set_cell(Levels.flat(at), 0, Vector2i(column, terrain - 1))


## The kind of ground on a cell. The Deeps and the Core have a floor of their own.
func _terrain(cell: Vector2i) -> int:
	var terrain := int(TileDefs.get_def(_world.ground_type(cell))["terrain"])
	if terrain != TileArt.CAVE or not Levels.is_deep(cell):
		return terrain
	return TileArt.DUNGEON if Levels.is_dungeon(cell) else TileArt.CORE if Levels.is_core(cell) else TileArt.DEEP


## Which plain picture to use: grass (terrain 5) sometimes has flowers, in columns 5-7.
func _variant(at: Vector2i, terrain: int) -> int:
	var r := _rand(at, 2)
	if terrain != 5:
		return r % 4
	return 5 + (r >> 8) % 3 if r % 100 < 10 else (r >> 8) % 5


func _load(chunk: Vector2i) -> void:
	_loaded[chunk] = true
	if cliffs != null:
		cliffs.draw_chunk(chunk)
	for cell in _cells(chunk):
		_render_cell(cell)
		_render_corner(cell)
	_world.inside.draw_chunk(chunk)
	_world.seabed.draw_chunk(chunk)


func _unload(chunk: Vector2i) -> void:
	_loaded.erase(chunk)
	_world.inside.erase_chunk(chunk)
	_world.seabed.erase_chunk(chunk)
	if cliffs != null:
		cliffs.erase_chunk(chunk)
	for cell in _cells(chunk):
		_open.erase(Levels.flat(cell))
		_open.erase_corner(Levels.flat(cell))
		_remove_object(cell)
	for ore: Vector2i in _cells(chunk):
		if TileDefs.get_def(_world.get_tile(ore)).has("vein"):
			_end_light(ore)


## The cells of a chunk that are inside the map.
func _cells(chunk: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in range(chunk.x * CHUNK, (chunk.x + 1) * CHUNK):
		for y in range(chunk.y * CHUNK, (chunk.y + 1) * CHUNK):
			if _world.map != null or (x >= 0 and y >= 0 and x < _world.MAP_W and y < _world.MAP_H):
				cells.append(Vector2i(x, y))
	return cells


func _render_cell(cell: Vector2i) -> void:
	var def := TileDefs.get_def(_world.get_tile(cell))
	if _lit.get(cell, {}).get(cell, -1) != int(def.get("vein", -1)):
		_end_light(cell)   # just mined, or another ore now
	blend.note(Levels.flat(cell), _terrain(cell))
	var regions: CaveRegions = _world.regions_of(cell)
	if regions != null:
		regions.note(cell)
	_set_object(cell, def)
	_lay_ground(cell, def, _open)


## Draws what stands on a cell of an upper floor (storeys.gd).
func draw_upstairs(cell: Vector2i, def: Dictionary) -> void:
	_set_object(cell, def)


## Draws a cell inside a hill, on layers of its own.
func draw_inside(cell: Vector2i, onto: Sheets) -> void:
	var def := TileDefs.get_def(_world.get_tile(cell))
	if _lit.get(cell, {}).get(cell, -1) != int(def.get("vein", -1)):
		_end_light(cell)
	_set_object(cell, def)
	_lay_ground(cell, def, onto)
	for offset in QUAD:
		_render_corner(cell - offset, onto)


func erase_inside(cell: Vector2i, onto: Sheets) -> void:
	_remove_object(cell)
	if _lit.get(cell, {}).has(cell):
		_end_light(cell)
	onto.erase(Levels.flat(cell))
	for offset in QUAD:
		onto.erase_corner(Levels.flat(cell - offset))


## The water under a cell, and what lies flat on its ground.
func _lay_ground(cell: Vector2i, def: Dictionary, onto: Sheets) -> void:
	var decor := onto.decor
	onto.water.set_cell(Levels.flat(cell), 0, Vector2i.ZERO)
	decor.erase_cell(Levels.flat(cell))
	if _world.cover_at(cell) != WorldData.NOTHING and not def.has("well"):   # that one is a hole in the floor
		_draw_cover(cell, onto)
	elif def.get("built", false) or _world.landmarks.under_picture.has(cell) \
			or _world.heights.is_edge(cell):
		pass  # no grass tufts poking through furniture, ruins or cliffs
	elif def.has("dig"):
		var soil := int(TileDefs.get_def(_world.ground_type(cell))["terrain"])
		decor.set_cell(Levels.flat(cell), 3, Vector2i(int(def["dig"]), clampi(soil, 1, TileArt.DUG_SOILS) - 1))
	elif def.has("overlay"):
		decor.set_cell(Levels.flat(cell), 1, TileArt.hazard_picture(int(def["overlay"]), _rand(cell, 7)))
	elif def.has("decor") and _rand(cell, 4) % 100 < int(def.get("decor_percent", DECOR_PERCENT)):
		var regions: CaveRegions = _world.regions_of(cell)
		var lying := regions.decor_row(cell) if regions != null and int(def["terrain"]) == TileArt.CAVE else -1
		if lying >= 0:
			decor.set_cell(Levels.flat(cell), 5, Vector2i(_rand(cell, 5) % 8, lying))
			return
		decor.set_cell(Levels.flat(cell), 0, Vector2i(_rand(cell, 5) % 8, int(def["decor"])))


## A floor or path. Paths have an edge on the sides where nothing is laid.
func _draw_cover(cell: Vector2i, onto: Sheets = _open) -> void:
	if TileDefs.get_def(_world.cover_at(cell)).has("dock"):
		onto.decor.set_cell(Levels.flat(cell), 6, _world.dock_picture(cell))
		return
	onto.decor.set_cell(Levels.flat(cell), 4 if TileDefs.get_def(_world.cover_at(cell)).has("cover") else 2, _cover_at(cell))


## Where the picture of a floor or path is on its sheet.
func _cover_at(cell: Vector2i) -> Vector2i:
	var def := TileDefs.get_def(_world.cover_at(cell))
	if not def.has("cover"):
		return Vector2i(posmod(cell.x, FLOOR_REPEAT), posmod(cell.y, FLOOR_REPEAT) + int(def.get("floor", 0)) * FLOOR_REPEAT)
	var mask := 0
	if def["cover"] == RAILS:
		return Vector2i(_world.carts.mask(cell) if _world.carts != null else 0, RAILS * 4 + (_world.carts.electric(cell) if def.has("power") and _world.carts != null else 0))
	var field := def.has("field")   # fields join fields, paths join paths and floors
	for i in 4:
		var next: int = _world.cover_at(cell + _world.DIRS4[i])
		if not _world.storeys.is_gap(cell + _world.DIRS4[i]) and next != WorldData.NOTHING and TileDefs.get_def(next).has("field") == field:
			mask |= 1 << i
	var kind := int(def["cover"])
	if field:   # a dry and a wet picture for each soil
		kind += 2 * _world.farm.SOILS.find(_world.farm.soil_at(cell)) + int(_world.farm.is_wet(cell))
	return Vector2i(mask, kind * 4 + posmod(cell.x, 2) + 2 * posmod(cell.y, 2))


## A field got wet or dry, or its crop or tree grew.
func refresh_field(cell: Vector2i) -> void:
	if is_drawn(cell) and TileDefs.get_def(_world.get_tile(cell)).has("orchard"):
		_set_object(cell, TileDefs.get_def(_world.get_tile(cell)))
	elif is_drawn(cell) and TileDefs.get_def(_world.cover_at(cell)).has("field"):
		_draw_cover(cell)
		_set_object(cell, TileDefs.get_def(_world.get_tile(cell)))


## What grows on a field, and what was dug in. Seeds lie flat, plants stand and sway.
func _set_crop(cell: Vector2i) -> void:
	var s: Sprite2D = _world.farm.picture(cell)
	if s == null:
		return
	s.position = _world.cell_to_world(cell) + Vector2(0, 6)
	if _world.farm.crop_at(cell) == "" or (_world.farm.stage(cell) == 0 and not _world.farm.is_tree(cell)):
		s.z_index = -1
	elif _world.farm.stage(cell) > 1:
		s.material = _wind
	_world.add_child(s)
	objects[cell] = s
	if _world.inside.hides(cell) or _world.storeys.hides(cell):
		s.hide()
	if cliffs != null:
		cliffs.tint(cell, s)


## The same as a picture of its own: {"texture", "region"}.
func cover_picture(cell: Vector2i) -> Dictionary:
	var path: bool = TileDefs.get_def(_world.cover_at(cell)).has("cover")
	return {"texture": load("res://assets/art/paths.png" if path else TileArt.FLOOR_PATH), "region": Rect2(_cover_at(cell) * TILE, Vector2(TILE, TILE))}


## Rubble has the colour of the rock it fell from: a row for each kind of cave, then those of the levels below.
func rubble_row(cell: Vector2i) -> int:
	var regions: CaveRegions = _world.regions_of(cell)
	return CaveRegions.first_row(Levels.of(cell)) + regions.at(cell) if regions != null else 0


## A number that picks the picture of a tree or rock. Its wood goes by it too.
func look_of(cell: Vector2i) -> int:
	return _rand(cell, 3)


func _set_object(cell: Vector2i, def: Dictionary) -> void:
	_remove_object(cell)
	if def.has("field") or def.has("orchard"):
		_set_crop(cell)
	if not def.has("object") or def.has("orchard") or def.has("work"):   # works.gd draws its own
		return
	var art: Dictionary = def["object"]
	var col := int(art["col"]) + look_of(cell) % int(art["variants"])
	var row := int(art["row"])
	var sheet_name: String = art.get("sheet", "")
	var rock := 0
	var paint: Material = null
	var look := ""  # another picture with the same layout
	var arms := 0   # low walls that begin at this high one: 1 east, 2 west
	if _low.has(cell) and def.get("connects", false):
		var mask := wall_mask(cell)
		col = LOW_DOOR if def.has("door") else (mask >> 1 & 1) | (mask >> 2 & 2)
		sheet_name = "low_walls"
	elif sheet_name in ["walls", "windows", "fences", "halfwalls"]:  # a picture for every way to join up
		col = wall_mask(cell)
		if not def.get("fence", false):
			for i in 4:
				if _low.has(cell + _world.DIRS4[i]):
					col &= ~(1 << i)
					arms |= [0, 1, 0, 2][i]
	elif sheet_name == "rubble":
		row = rubble_row(cell)
	elif _world.seasons.in_snow and _world.seasons.turns_white(_world.get_tile(cell)):
		row = _world.seasons.TREE_ROW
	elif sheet_name == "stones":  # a row for each stone
		row += Materials.ROCKS.find(Materials.stone_at(_world, cell))
	elif sheet_name == "cave_rock":
		rock = rock_mask(cell)
		col = rock % 16 + 16 * posmod(cell.x, 4)  # the pattern repeats every four tiles, two down
		row = rock / 16 + 16 * posmod(cell.y, 2)
		if Levels.is_deep(cell):
			look = "dungeon_rock" if Levels.is_dungeon(cell) else "core_rock" if Levels.is_core(cell) else "deep_rock"
		if _world.regions_of(cell) != null:
			paint = _world.regions_of(cell).rock_paint
	elif sheet_name == "climbs":  # a picture for each side of a hill
		col = 1 + Heights.SIDES.find(_world.heights.edge_way(cell))
		if col == 0 and _world.heights.face == 2:
			col = 4  # over both rows of the rock
		elif _world.heights.slope_on(cell + _world.heights.edge_way(cell)) != null:
			col -= 1  # down the whole height of a tall cliff
			sheet_name = "climbs_tall"
	elif def.has("door"):
		col = _door_column(cell)
	elif sheet_name == "electric_door":
		row = 0
		col = _door_column(cell) + int(def["walkable"])
	elif def.has("joins"):
		col += join_mask(cell, _world.get_tile(cell))
	elif def.has("turns"):
		col += _world.furniture.way_of(cell)
	elif def.has("cart") and _world.carts != null:
		col = _world.carts.resting(cell)[0]
	elif def.has("keep"):
		col = _world.keeping.column(cell)
	elif def.has("rack"):
		col = _world.kitchen.column(cell)
	elif def.has("sprinkler") and _world.field_things != null:
		col = _world.field_things.column(cell)
	elif def.has("machine") and _world.machines != null:
		col = _world.machines.column(cell)
	elif def.has("power") and _world.power != null:
		col = _world.power.column(cell)
	elif def.has("tower") or def.has("trap"):
		col += _world.defence.column(cell)
	elif def.has("claim") and _world.settlement != null:
		row = _world.settlement.row(cell)
	elif def.has("portal") and _world.portals != null:
		row = _world.portals.row(cell)
	var size: int = _sheet(sheet_name)["cell"]
	var high: int = _sheets[sheet_name].get("high", size)
	var s := Sprite2D.new()
	s.texture = _sheet(look if look != "" else sheet_name)["texture"]
	s.material = paint
	s.region_enabled = true
	s.region_rect = Rect2(col * size, row * high, size, high)
	s.position = foot_of(cell, sheet_name)  # y-sort point near the base
	s.offset = Vector2(0, 2 - high / 2.0)  # the bottom of the art sits at the bottom of the cell
	if def.has("span"):
		_dress_span(s, cell, def)
	elif sheet_name == "chasm":
		s.region_rect = _chasm_region(cell)
		s.self_modulate = _chasm_colour(cell)
	elif sheet_name == "magma":
		s.region_rect = _magma_region(cell)
		s.material = _magma
		if posmod(cell.x, MAGMA_LIT) == 0 and posmod(cell.y, MAGMA_LIT) == 0 and _world.lights != null:
			s.add_child(_world.lights.make_light(MAGMA_GLOW, GLOW_ENERGY * 0.55, Color("ff7a34")))
	if def.has("cart") and _world.carts != null:   # in a bend
		s.position += _world.carts.resting(cell)[1]
	if sheet_name == "climbs":
		s.offset.y += CLIMB_FOOT
	elif sheet_name == "climbs_tall":
		s.offset = Vector2(16 if col == 0 else -16, 10)  # its tile is not in the middle
	if def.get("steps", false):   # you walk up in front of it
		s.position.y -= STEPS_BACK
		s.offset.y += STEPS_BACK
	if _is_nudged(sheet_name):
		s.flip_h = _rand(cell, 8) % 2 == 0
	if art.get("sway", false):
		var land: String = def.get("biome", "")
		s.material = _wind if row == _world.seasons.TREE_ROW or not land in ["forest", "grassland", "swamp"] else _tree if sheet_name == "trees" else _bush
	if art.has("frames") and (not def.has("power") or _world.power.is_moving(cell)):
		_animated[cell] = [col, int(art["frames"])]
	if art.get("flat", false):
		s.z_index = -1  # low enough to step over: always under your feet
	if art.has("shadow"):
		s.add_child(ContactShadow.new(int(art["shadow"]), 0.0))
	if def.has("glow") and _world.lights != null:   # px, colour and how strong
		var glow: PointLight2D = _world.lights.make_light(float(def["glow"][0]), GLOW_ENERGY * (float(def["glow"][2]) if def["glow"].size() > 2 else 1.0), Color(String(def["glow"][1])))
		glow.position = Vector2(0, -12)
		s.add_child(glow)
	if def.has("portal") and _world.portals != null and _world.portals.is_lit(cell) and _world.lights != null:
		var shine: PointLight2D = _world.lights.make_light(PORTAL_GLOW, GLOW_ENERGY * 0.55, _world.portals.light(cell))
		shine.position = Vector2(0, -20)
		s.add_child(shine)
	if sheet_name == "cave_rock" and not rock & 4:   # a wall throws a shadow on the floor below it
		var foot := Sprite2D.new()
		foot.texture = _foot
		foot.z_index = -1
		foot.position = Vector2(1, 2 + _foot.get_height() / 2.0)
		s.add_child(foot)
	if sheet_name == "cave_rock" and rock & 4:  # not on the face of a wall
		for ore: Vector2i in _lit.get(cell, {}):
			_light_rock(s, cell, ore, _lit[cell][ore])
	if def.has("vein"):  # ore: in the face towards you, or in the solid rock
		var vein := Sprite2D.new()
		vein.texture = _sheet("veins")["texture"]
		vein.region_enabled = true
		vein.region_rect = Rect2((2 + _rand(cell, 11) % 4 if rock & 4 else _rand(cell, 11) % 2) * size, int(def["vein"]) * size, size, size)
		vein.offset = s.offset
		s.add_child(vein)
	if def.get("cracked", false):
		var crack := Sprite2D.new()
		crack.texture = _sheet("cracks")["texture"]
		crack.region_enabled = true
		crack.region_rect = Rect2(posmod(cell.x, 4) * size, (posmod(cell.y, 2) + (0 if rock & 4 else 2)) * size, size, size)
		crack.offset = s.offset
		s.add_child(crack)
	if def.get("connects", false) or def.get("half", false):
		_floor_edges(s, cell)
	if arms > 0:
		var stub := Sprite2D.new()
		stub.texture = _sheet("low_walls")["texture"]
		stub.region_enabled = true
		stub.region_rect = Rect2(arms * size, row * size, size, size)
		stub.offset = Vector2(0, 2 - size / 2.0)
		stub.show_behind_parent = true
		s.add_child(stub)
	if art.get("sheet", "") in ["walls", "windows"]:
		_meet_fences(s, cell)
	if not _low.has(cell) and _world.hangings.at(cell) != "":
		s.add_child(_world.hangings.picture(cell))
	if _world.siege.worn.has(cell):
		s.add_child(_world.siege.picture(cell, s))
	_world.add_child(s)
	objects[cell] = s
	if def.get("well", false) and not _world.storeys.has(cell):
		_world.storeys.open(cell, s)
	if _world.storeys.has(cell):
		_world.storeys.dress(cell, s)
	elif Levels.is_inside(cell):
		_world.inside.dress(cell, s)
	elif _world.inside.hides(cell) or _world.storeys.hides(cell):
		s.hide()
	if cliffs != null:
		cliffs.tint(cell, s)
	if def.has("vein"):
		_spread_light(cell, int(def["vein"]))


## How a piece would look on a cell: {"texture", "region", "area" in the world}, or {} for a ladder.
func preview(cell: Vector2i, type: int, also: Dictionary = {}) -> Dictionary:
	var def := TileDefs.get_def(type)
	if not def.has("object"):
		var at := Vector2i(0, int(def.get("cover", 0)) * 4 + int(def.has("power")))
		if not def.has("cover"):
			at = Vector2i(posmod(cell.x, FLOOR_REPEAT), posmod(cell.y, FLOOR_REPEAT) + int(def.get("floor", 0)) * FLOOR_REPEAT)
		return {"texture": load("res://assets/art/paths.png" if def.has("cover") else TileArt.FLOOR_PATH),
			"region": Rect2(at * TILE, Vector2(TILE, TILE)), "area": Rect2(_world.cell_to_world(cell) - Vector2(TILE, TILE) / 2.0, Vector2(TILE, TILE))}
	var art: Dictionary = def["object"]
	var sheet_name: String = art.get("sheet", "")
	if def.has("climb"):
		return {}
	var col := int(art["col"])
	if sheet_name in ["walls", "windows", "fences", "halfwalls"]:
		col = wall_mask(cell, type, also)
	elif def.has("door") or sheet_name == "electric_door":
		col = _door_column(cell, type)
	elif def.has("joins"):
		col += join_mask(cell, type, also)
	elif def.has("turns"):
		col += _world.furniture.way_for(cell, type)
	var size := Vector2(_sheet(sheet_name)["cell"], _sheets[sheet_name].get("high", _sheets[sheet_name]["cell"]))
	return {"texture": _sheets[sheet_name]["texture"], "region": Rect2(Vector2(col, 0 if sheet_name == "electric_door" else int(art["row"])) * size, size),
		"area": Rect2(foot_of(cell, sheet_name) + Vector2(-size.x / 2.0, 2.0 - size.y), size)}


## A wall ends in a post that is thinner than its tile. A fence or half wall beside it goes on to that post.
func _meet_fences(s: Sprite2D, cell: Vector2i) -> void:
	for i: int in [1, 3]:   # east and west
		var next: Vector2i = cell + _world.DIRS4[i]
		var def := TileDefs.get_def(_world.get_tile(next))
		if not def.get("fence", false) or def.has("door") or _world.storeys.is_gap(next):
			continue
		var sheet := _sheet(def["object"]["sheet"])
		var size := Vector2(sheet["cell"], sheet.get("high", sheet["cell"]))
		var end := Sprite2D.new()
		end.texture = sheet["texture"]
		end.region_enabled = true
		end.region_rect = Rect2(Vector2(1 << i, int(def["object"]["row"])) * size, size)
		end.offset = Vector2(0, 2 - size.y / 2.0)
		end.show_behind_parent = true
		s.add_child(end)


## A floor goes on to the wall beside it: walls that run up the screen are thinner than their tile.
func _floor_edges(s: Sprite2D, cell: Vector2i) -> void:
	if _world.cover_at(cell) != WorldData.NOTHING and not _world.storeys.has(cell):
		return
	if TileDefs.is_door(_world.get_tile(cell)):   # you see the floor through a doorway
		var under := TileDefs.get_def(_world.cover_at(cell + Vector2i.UP))
		if under.get("slot", "") == "cover" and not under.has("cover") and _door_column(cell) == 0:
			var whole := Sprite2D.new()
			whole.texture = load(TileArt.FLOOR_PATH)
			whole.region_enabled = true
			whole.region_rect = Rect2(posmod(cell.x, FLOOR_REPEAT) * TILE, (posmod(cell.y, FLOOR_REPEAT) + int(under.get("floor", 0)) * FLOOR_REPEAT) * TILE, TILE, TILE)
			whole.position = _world.cell_to_world(cell) - s.position
			whole.z_index = -1
			s.add_child(whole)
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
		if _world.storeys.is_gap(cell + side):
			continue
		var def := TileDefs.get_def(_world.cover_at(cell + side))
		if def.get("slot", "") != "cover" or def.has("cover"):   # nothing, or a path
			continue
		var half := Sprite2D.new()
		half.texture = load(TileArt.FLOOR_PATH)
		half.region_enabled = true
		half.region_rect = Rect2(posmod(cell.x, FLOOR_REPEAT) * TILE + (TILE / 2.0 if side.x > 0 else 0.0),
			(posmod(cell.y, FLOOR_REPEAT) + int(def.get("floor", 0)) * FLOOR_REPEAT) * TILE, TILE / 2.0, TILE)
		half.position = _world.cell_to_world(cell) + Vector2(side.x * TILE / 4.0, 0) - s.position
		half.z_index = -1   # under your feet
		s.add_child(half)


## An ore faintly lights the solid rock around it, less and less until it is dark.
func _spread_light(ore: Vector2i, kind: int) -> void:
	for x in range(-GLOW_TILES, GLOW_TILES + 1):
		for y in range(-GLOW_TILES, GLOW_TILES + 1):
			var cell := ore + Vector2i(x, y)
			if not _lit.has(cell):
				_lit[cell] = {}
			if _lit[cell].has(ore):
				continue
			_lit[cell][ore] = kind
			var s: Sprite2D = objects.get(cell)
			if s != null and s.texture in [_sheet("cave_rock")["texture"], _sheet("deep_rock")["texture"], _sheet("core_rock")["texture"], _sheet("dungeon_rock")["texture"]] and int(s.region_rect.position.x / s.region_rect.size.x) & 4:  # its mask
				_light_rock(s, cell, ore, kind)


func _light_rock(s: Sprite2D, cell: Vector2i, ore: Vector2i, kind: int) -> void:
	var glow := Sprite2D.new()
	glow.texture = _glow
	glow.region_enabled = true
	if Levels.is_inside(cell):
		_world.inside.dress_ore(glow)
	var part := (cell - ore + Vector2i(GLOW_TILES, GLOW_TILES)) * TILE
	glow.region_rect = Rect2(kind * GLOW_SIZE + part.x, part.y, TILE, TILE)
	glow.position = Vector2(0, s.offset.y + s.region_rect.size.y / 2.0 - 8.0)   # the middle of the tile
	s.add_child(glow)
	s.move_child(glow, 0)            # under the ore itself


## The ore is gone: the rock it lit goes dark again.
func _end_light(ore: Vector2i) -> void:
	for x in range(-GLOW_TILES, GLOW_TILES + 1):
		for y in range(-GLOW_TILES, GLOW_TILES + 1):
			var cell := ore + Vector2i(x, y)
			if not _lit.has(cell) or not _lit[cell].erase(ore):
				continue
			if _lit[cell].is_empty():
				_lit.erase(cell)
			if cell != ore and objects.has(cell):
				var def := TileDefs.get_def(_world.get_tile(cell))
				if def.get("rock", false):
					_set_object(cell, def)


## Natural things are nudged and mirrored so nothing looks like a grid.
func _is_nudged(sheet_name: String) -> bool:
	return int(_sheet(sheet_name)["cell"]) > TILE and not BUILT_SHEETS.has(sheet_name)


## Where the picture on a cell stands, nudge included. bodies.gd uses it too, so what
## stops you is always where the picture is.
func foot_of(cell: Vector2i, sheet_name: String) -> Vector2:
	var foot: Vector2 = _world.cell_to_world(cell) + Vector2(0, 6)
	if _is_nudged(sheet_name):
		var reach := 2 if sheet_name == "rocks" or sheet_name == "stones" else 4
		foot += Vector2(_rand(cell, 6) % (reach * 2 + 1) - reach, _rand(cell, 9) % 5 - 2)
	return foot


func _sheet(sheet_name: String) -> Dictionary:
	if not _sheets.has(sheet_name):
		_sheets[sheet_name] = TileArt.object_sheet(sheet_name)
	return _sheets[sheet_name]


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
