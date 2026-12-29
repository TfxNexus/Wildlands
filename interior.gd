class_name Interior
extends RefCounted
## The insides of hills (2.5, D-097). Under every higher top lies solid rock on the level of
## the ground beside it (levels.gd). Dig into a side with a pickaxe and you have a tunnel that
## you simply walk into. While you are in it, the hill opens up: the tunnel and one tile of
## rock around it are drawn over the ground on top, with an outline, and the rest of the hill
## stays. From outside you see the mouth.
## Only what you dug is remembered, like any other changed tile.

const OPEN_SECONDS := 0.22   # for the hill to open or close
const MOST := 4000           # cells of a tunnel that open at once
const DARK_AFTER := 7.0      # steps from daylight to full darkness
const DIM_SPEED := 0.9       # how fast your eyes follow, per second
const DRAWN_A_FRAME := 60    # cells of a tunnel; more would make the game stutter
const VEIL_ROOM := 9         # tiles around the opening until the land is as dim as it gets
const DAYLIGHT := 5.0        # tiles that the open ground before a mouth stays bright
const MOUTH_SIZE := 32       # px, a cell of mouths.png
const WAYS: Array[Vector2i] = [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]
const FIRST_COLUMN: Array[int] = [0, 4, 5, 6]   # in mouths.png; a southern mouth can be wide

## What hangs over a hillside cave: columns of hanging.png.
const HANGING := {"grassland": 0, "forest": 0, "swamp": 0, "snow": 1}

var _world: Node2D
var _open := {}       # cells of the tunnel you are in -> steps to daylight
var _cover := {}      # cells of the surface that are taken away -> the cell inside that shows
var _dug := {}        # chunk of the surface -> {cell inside: true}
var _drawn := {}      # chunks of the surface that are on screen
var _thin := {}       # trees beside the opened part, see-through for now
var _mouths := {}     # cell inside -> [Sprite2D]
var _redo := {}       # cells that changed since the tunnel was last drawn
var _ends := {}       # cells of the tunnel -> true if they lie next to daylight
var _todo: Array[Vector2i] = []  # cells of the surface still to be opened, nearest last
var _stale := false
var _shown := 0.0     # 1 when the hill is open
var _dim := 0.0
var _told := false
var _holder := Node2D.new()
var _mouth_holder := Node2D.new()
var _sheets: ChunkRenderer.Sheets
var _ground_look := ShaderMaterial.new()
var _rock_look := ShaderMaterial.new()
var _ore_look := ShaderMaterial.new()
var _veil := Polygon2D.new()  # the land outside sinks back into the dark while you are inside
var _looks: Array[ShaderMaterial] = [_ground_look, _rock_look, _ore_look]


func _init(world: Node2D) -> void:
	_world = world
	for cell: Vector2i in GameState.places:
		if Levels.is_inside(cell):
			_note(cell)
	note_hollow()


## Call once the layers of the surface are there: these go over them.
func start() -> void:
	_mouth_holder.z_index = -1
	_world.add_child(_mouth_holder)
	_holder.z_index = -1
	_world.add_child(_holder)
	var water := TileMapLayer.new()
	water.tile_set = _world.ground.tile_set
	_holder.add_child(water)
	var shore := TileMapLayer.new()
	shore.tile_set = _world.shore.tile_set
	shore.position = ChunkRenderer.CORNER_OFFSET
	_sheets = ChunkRenderer.Sheets.new(_holder, water, shore)
	_holder.add_child(shore)
	_holder.add_child(_sheets.decor)
	_veil.z_index = 7       # over trees and birds, under markers
	_veil.visible = false
	_veil.polygon = PackedVector2Array([Vector2(-2048, -2048), Vector2(2048, -2048), Vector2(2048, 2048), Vector2(-2048, 2048)])
	_veil.material = ShaderMaterial.new()
	(_veil.material as ShaderMaterial).shader = load("res://veil.gdshader")
	_world.add_child(_veil)
	for look in _looks:
		look.shader = load("res://opened.gdshader")
	_ground_look.set_shader_parameter("clipped", true)
	_rock_look.set_shader_parameter("stone", true)
	_rock_look.set_shader_parameter("colours", load("res://assets/art/cliff_colours.png"))
	for layer: CanvasItem in _holder.get_children():
		layer.material = _ground_look


# --- Asking ---------------------------------------------------------------------------

## Is this a cell inside a hill without rock in it?
func is_dug(cell: Vector2i) -> bool:
	if not Levels.is_inside(cell) or _world.heights.decks.has(cell):
		return false
	if not GameState.places.has(cell):
		return _world.landmarks.hollow.has(cell)
	return not TileDefs.get_def(WorldData.top(GameState.places[cell])).get("rock", false)


## The sides on which a cell inside a hill lies next to open ground of its own height.
func daylight(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var heights: Heights = _world.heights
	for way in WAYS:
		var near := heights.real(cell + way)
		if Levels.of(near) == 0 and heights.at(near) == Levels.of(cell) - 1 and not heights.is_face(near) and heights.slope_on(near) == null:
			out.append(way)
	return out


## Can you get at this rock? You dig in from open ground or go on from a tunnel.
func is_open_beside(cell: Vector2i) -> bool:
	return WAYS.any(func(way: Vector2i) -> bool: return is_dug(_world.heights.real(cell + way))) or not daylight(cell).is_empty()


## "" if this rock can be dug away, otherwise why not.
func why_not(cell: Vector2i) -> String:
	var top := Levels.flat(cell)
	var ground := Levels.of(cell) - 1
	var slope: Slope = _world.heights.slope_on(top)
	if (slope != null and slope.level == ground) or (_world.heights.climbs.has(_world.heights.foot(top)) and _world.heights.at(top) == ground + 1):
		return "It carries the way up"
	if _world.landmarks.blocks(top):
		return "Something heavy stands on top"
	if _world.get_tile(top) == _world.T.DUG_HOLE:
		return "A hole comes down here"
	return ""


## Is this cell of the surface taken away, because you are in the hill below it?
func hides(cell: Vector2i) -> bool:
	return _world.in_hill() and _cover.has(cell)


## Can you see what is on this cell in a hill?
func shows(cell: Vector2i) -> bool:
	return (_world.in_hill() and _open.has(cell)) or _mouths.has(cell) or _world.heights.decks.has(cell)


# --- Changes ---------------------------------------------------------------------------

static func _chunk_of(cell: Vector2i) -> Vector2i:
	return ChunkRenderer.chunk_of(Levels.flat(cell))


func _note(cell: Vector2i) -> void:
	var chunk := _chunk_of(cell)
	if is_dug(cell):
		if not _dug.has(chunk):
			_dug[chunk] = {}
		_dug[chunk][cell] = true
	elif _dug.has(chunk):
		_dug[chunk].erase(cell)


## The caves that were always there.
func note_hollow() -> void:
	for cell: Vector2i in _world.landmarks.hollow:
		_note(cell)


## A tile inside a hill is different now.
func changed(cell: Vector2i) -> void:
	_note(cell)
	_stale = true
	_redo[cell] = true
	for x in range(-1, 2):
		for y in range(-1, 2):
			_draw_mouth(cell + Vector2i(x, y))
	if _world.minimap != null:
		_world.minimap.repaint(Levels.flat(cell))


## Call every frame.
func update(delta: float) -> void:
	var dark := 0.0
	var in_hill: bool = _world.in_hill()
	if in_hill:
		var here: Vector2i = _world.heights.real(_world.world_to_cell(_world.player.position))
		if _stale or not _open.has(here):
			_rebuild(here)
		for i in mini(DRAWN_A_FRAME, _todo.size()):
			_draw(_todo.pop_back())
		dark = clampf((_open.get(here, 1) - 1) / DARK_AFTER, 0.0, 1.0)
		if not _told:
			_told = true
			_world.hud.toast("Inside the hill. It gets dark further in: bring a torch", 3.0)
	elif not _cover.is_empty() and _shown <= 0.0:
		_close()
	_shown = move_toward(_shown, 1.0 if in_hill else 0.0, delta / OPEN_SECONDS)
	for look in _looks:
		look.set_shader_parameter("shown", _shown)
	_veil.visible = _shown > 0.0
	if _veil.visible:
		(_veil.material as ShaderMaterial).set_shader_parameter("shown", _shown)
		_veil.position = _world.player.position.floor()
	_dim = move_toward(_dim, dark, delta * DIM_SPEED)
	_world.clock.set_deep(_dim)
	for one: Creature in _world.creatures():
		one.visible = _world.sees(_world.cell_of(one))


# --- The opened hill -------------------------------------------------------------------

## The whole tunnel around a cell, everything without rock in it.
func _tunnel(from: Vector2i) -> Array[Vector2i]:
	var found: Array[Vector2i] = [from]
	var seen := {from: true}
	var next := 0
	while next < found.size() and found.size() < MOST:
		for way in WAYS:
			var cell: Vector2i = _world.heights.real(found[next] + way)
			if not seen.has(cell) and is_dug(cell):
				seen[cell] = true
				found.append(cell)
		next += 1
	return found


func _rebuild(here: Vector2i) -> void:
	_stale = false
	var cells := _tunnel(here)
	if _cover.is_empty():
		_ends = {}   # a slope may have come or gone
	_open = _steps(cells)
	var cover := {}
	for cell in cells:
		if _cover.has(Levels.flat(cell)) and not _is_near_change(cell):  # all around it is as it was
			for x in range(-1, 2):
				for y in range(-1, 2):
					var top := Levels.flat(cell) + Vector2i(x, y)
					if _cover.has(top):
						cover[top] = _cover[top]
			continue
		for x in range(-1, 2):
			for y in range(-1, 2):
				var near: Vector2i = _world.heights.real(cell + Vector2i(x, y))
				if Levels.is_inside(near):
					cover[Levels.flat(near)] = near
	for top: Vector2i in _cover:
		if cover.get(top) != _cover[top]:
			_uncover(top)
	var before := _cover
	_cover = cover
	_thin_out()
	_todo = _todo.filter(func(top: Vector2i) -> bool: return cover.has(top))
	var waiting := {}
	for top in _todo:
		waiting[top] = true
	var fresh: Array[Vector2i] = []
	for top: Vector2i in cover:
		if before.has(top) and _is_near_change(cover[top]):
			_draw(top)
		elif not before.has(top) and not waiting.has(top):
			fresh.append(top)
	fresh.reverse()
	_todo = _todo + fresh   # the last ones are next
	_redo.clear()
	if before.is_empty():   # one kind of rock, as long as you stay in
		_rock_look.set_shader_parameter("row", _world._chunks.cliffs.rock_of(Levels.flat(here)))
	_cut_out()
	_world.show_things()


func _draw(top: Vector2i) -> void:
	_world._chunks.draw_inside(_cover[top], _sheets)
	if _world._chunks.objects.has(top):
		_world._chunks.objects[top].hide()


## Trees on the hill whose crowns hang over the opened part turn see-through.
func _thin_out() -> void:
	for cell: Vector2i in _thin:
		if _world._chunks.objects.has(cell):
			_world._chunks.objects[cell].self_modulate.a = 1.0
	_thin.clear()
	for top: Vector2i in _cover:
		for step in Heights.CROWN:
			var cell := top - step
			if _thin.has(cell) or _cover.has(cell) or not _world._chunks.objects.has(cell):
				continue
			if TileDefs.get_def(_world.get_tile(cell)).get("object", {}).get("sheet", "") == "trees":
				_thin[cell] = true
				_world._chunks.objects[cell].self_modulate.a = ChunkRenderer.FADE_ALPHA


func _is_near_change(cell: Vector2i) -> bool:
	for x in range(-1, 2):
		for y in range(-1, 2):
			if _redo.has(cell + Vector2i(x, y)):
				return true
	return false


## How many steps it is from each of these cells to daylight.
func _steps(cells: Array[Vector2i]) -> Dictionary:
	var out := {}
	var queue: Array[Vector2i] = []
	for cell in cells:
		out[cell] = MOST
		if not _ends.has(cell):
			_ends[cell] = not daylight(cell).is_empty()
		if _ends[cell]:
			out[cell] = 1
			queue.append(cell)
	var next := 0
	while next < queue.size():
		for way in WAYS:
			var cell := queue[next] + way
			if out.get(cell, 0) > out[queue[next]] + 1:
				out[cell] = out[queue[next]] + 1
				queue.append(cell)
		next += 1
	return out


## The ground on top comes back on this cell.
func _uncover(top: Vector2i) -> void:
	var cell: Vector2i = _cover[top]
	_world._chunks.erase_inside(cell, _sheets)
	if _world._chunks.objects.has(top):
		_world._chunks.objects[top].show()
	if _mouths.has(cell):
		_draw_mouth(cell)


func _close() -> void:
	_open = {}
	for top: Vector2i in _cover:
		_uncover(top)
	_cover = {}
	_thin_out()
	_todo.clear()


## The shape of the opening for opened.gdshader, one texel per tile. Red: the opening, and the
## open ground beside it, so no outline is drawn across the mouth. Green: the opening alone.
func _cut_out() -> void:
	var area := Rect2i(_cover.keys()[0], Vector2i.ONE)
	for top: Vector2i in _cover:
		area = area.expand(top).expand(top + Vector2i.ONE)
	area = area.grow(2)
	var shape := Image.create_empty(area.size.x, area.size.y, false, Image.FORMAT_RGB8)
	for x in area.size.x:
		for y in area.size.y:
			var top := area.position + Vector2i(x, y)
			if _cover.has(top):
				shape.set_pixel(x, y, Color(1, 1, 1 if _open.has(_cover[top]) else 0))
			elif _world.heights.at(top) < _world.level and _is_doorstep(top):
				shape.set_pixel(x, y, Color(1, 0, 0))
	var picture := ImageTexture.create_from_image(shape)
	for look in _looks:
		look.set_shader_parameter("shape", picture)
		look.set_shader_parameter("corner", Vector2(area.position * TileArt.TILE))
	_draw_veil(area.grow(VEIL_ROOM - 2))


## One texel per tile for veil.gdshader: nothing over the tunnel and its rock, a little on the
## open ground before a mouth, more the further away from it.
func _draw_veil(area: Rect2i) -> void:
	var steps_of := {}
	var queue: Array[Vector2i] = []
	for top: Vector2i in _cover:
		for way in WAYS:
			var near := top + way
			if not _cover.has(near) and not steps_of.has(near) and _world.heights.at(near) < _world.level and _is_doorstep(near):
				steps_of[near] = 0.0
				queue.append(near)
	var next := 0
	while next < queue.size():
		var here := queue[next]
		next += 1
		for x in range(-1, 2):
			for y in range(-1, 2):
				var near := here + Vector2i(x, y)
				var far: float = steps_of[here] + (1.0 if x == 0 or y == 0 else 1.4)
				if far < DAYLIGHT and not _cover.has(near) and far < steps_of.get(near, INF) and _world.heights.at(near) < _world.level:
					steps_of[near] = far
					queue.append(near)
	var picture := Image.create_empty(area.size.x, area.size.y, false, Image.FORMAT_R8)
	picture.fill(Color.WHITE)
	for top: Vector2i in steps_of:
		if area.has_point(top):
			picture.set_pixelv(top - area.position, Color(0.15 + 0.4 * steps_of[top] / DAYLIGHT, 0, 0))
	for top: Vector2i in _cover:
		picture.set_pixelv(top - area.position, Color.BLACK)
	var look := _veil.material as ShaderMaterial
	look.set_shader_parameter("dim", ImageTexture.create_from_image(picture))
	look.set_shader_parameter("corner", Vector2(area.position * TileArt.TILE))
	look.set_shader_parameter("tiles", Vector2(area.size))


## Open ground right in front of a mouth.
func _is_doorstep(top: Vector2i) -> bool:
	return WAYS.any(func(way: Vector2i) -> bool: return _open.has(Levels.on(top + way, _world.level)))


## Called for every picture that is put on a cell inside a hill.
func dress(cell: Vector2i, picture: Sprite2D) -> void:
	var type: int = _world.get_tile(cell)
	if TileDefs.get_def(type).get("rock", false) or type == _world.T.CAVE_STAIRS:   # cut from the same rock
		picture.material = _rock_look
		for part: Node in picture.get_children():
			dress_ore(part)


## Ore keeps its own colours.
func dress_ore(part: CanvasItem) -> void:
	part.material = _ore_look


# --- Mouths ----------------------------------------------------------------------------

func draw_chunk(chunk: Vector2i) -> void:
	_drawn[chunk] = true
	for cell: Vector2i in _dug.get(chunk, {}):
		_draw_mouth(cell)
	for top: Vector2i in _cover:   # back on screen
		if _world.level > 0 and ChunkRenderer.chunk_of(top) == chunk and _world._chunks.objects.has(top):
			_world._chunks.objects[top].hide()


func erase_chunk(chunk: Vector2i) -> void:
	_drawn.erase(chunk)
	for cell: Vector2i in _dug.get(chunk, {}):
		_erase_mouth(cell)


func _erase_mouth(cell: Vector2i) -> void:
	for part: Sprite2D in _mouths.get(cell, []):
		part.queue_free()
	if _mouths.erase(cell) and not _open.has(cell):
		_world._chunks._remove_object(cell)


## What you see of a tunnel from outside: a dark opening on each side where it meets open
## ground, and what stands in it, such as a door.
func _draw_mouth(cell: Vector2i) -> void:
	_erase_mouth(cell)
	cell = _world.heights.real(cell)
	if not Levels.is_inside(cell) or not _drawn.has(_chunk_of(cell)) or not is_dug(cell):
		return
	var parts: Array[Sprite2D] = []
	var ways := daylight(cell)
	for way in ways:
		if way.x != 0 and ways.has(Vector2i.DOWN):
			continue  # on a corner the front is enough
		var column := FIRST_COLUMN[WAYS.find(way)]
		if way == Vector2i.DOWN:
			column = [0, 3, 1, 2][int(_opens_south(cell + Vector2i.LEFT)) + 2 * int(_opens_south(cell + Vector2i.RIGHT))]
		var part := Sprite2D.new()
		part.texture = load("res://assets/art/mouths.png")
		part.region_enabled = true
		part.region_rect = Rect2(column * MOUTH_SIZE, _world._chunks.cliffs.rock_of(Levels.flat(cell)) * MOUTH_SIZE, MOUTH_SIZE, MOUTH_SIZE)
		part.position = _world.cell_to_world(cell) + Vector2(0, 8 - MOUTH_SIZE / 2)
		_mouth_holder.add_child(part)
		parts.append(part)
		var hangs: int = HANGING.get(_world.biome_at(Levels.flat(cell)), -1)
		if way == Vector2i.DOWN and hangs >= 0 and _world.landmarks.hollow.has(cell) and not _by_river(cell):
			_hang(part, hangs)
		if way == Vector2i.DOWN and _world.get_tile(cell) == _world.T.WATER:
			part.add_child(_river_in(cell))
	if parts.is_empty():
		return
	_mouths[cell] = parts
	if not _open.has(cell):
		_world._chunks._set_object(cell, TileDefs.get_def(_world.get_tile(cell)))


## The river in its mouth: the same water as outside, that gets lost in the dark.
func _river_in(cell: Vector2i) -> Sprite2D:
	var water := Sprite2D.new()
	water.texture = load("res://assets/art/river_in.png")
	water.region_enabled = true
	var banks := int(_world.get_tile(cell + Vector2i.LEFT) != _world.T.WATER) + 2 * int(_world.get_tile(cell + Vector2i.RIGHT) != _world.T.WATER)
	water.region_rect = Rect2(0, banks * 40, MOUTH_SIZE, 40)   # a little longer: over the grass at the foot
	water.position.y = 4
	water.material = Rivers.still
	return water


## Is this the foot of a cliff that a river runs into?
func runs_in(cell: Vector2i) -> bool:
	if Levels.of(cell) != 0 or not _world.heights.is_face(cell) or _world.heights.is_face(cell + Vector2i.DOWN):
		return false
	var within := Levels.on(cell, _world.heights.at(cell))
	return is_dug(within) and _world.get_tile(within) == _world.T.WATER


## Beside water that runs in, in the same mouth?
func _by_river(cell: Vector2i) -> bool:
	return range(-2, 3).any(func(x: int) -> bool: return _world.get_tile(cell + Vector2i(x, 0)) == _world.T.WATER)


func _hang(mouth: Sprite2D, column: int) -> void:
	var over := Sprite2D.new()
	over.texture = load("res://assets/art/hanging.png")
	over.region_enabled = true
	over.region_rect = Rect2(column * MOUTH_SIZE, 0, MOUTH_SIZE, MOUTH_SIZE)
	mouth.add_child(over)


func _opens_south(cell: Vector2i) -> bool:
	cell = _world.heights.real(cell)
	return is_dug(cell) and daylight(cell).has(Vector2i.DOWN)
