class_name Minimap
extends CanvasLayer
## A map that fills in as you walk. Small view in the top right, M shows the whole island.
## What has been seen lives in GameState.explored, so it is saved.

const SIZE := 192                # tiles shown by the big map
const CHUNK := 16
const RECENTRE := 32             # endless map: the picture moves in steps this big
const CELLS := SIZE * SIZE
const REVEAL_RADIUS := 13        # tiles: a bit more than half the screen height
const SMALL := 56                # tiles (and pixels) shown by the corner map
const UNSEEN := Color(0.08, 0.06, 0.12, 0.85)
const MARKS := {"ruin": Color("ff70d0"), "wreck": Color("ff9040"), "cave": Color("101010"), "chest": Color("ffe040")}

var full_open := false

var _world: Node2D
var _image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
var _texture: ImageTexture
var _small := TextureRect.new()
var _big := Control.new()
var _view := AtlasTexture.new()
var _dot := ColorRect.new()
var _big_dot := ColorRect.new()
var _cell := Vector2i(-999, -999)
var _dirty := false
var _big_map: TextureRect
var _origin := Vector2i.ZERO     # the cell at the top left of the picture
var _pictures := {}              # endless map: chunk -> Image of its explored cells


func _init(world: Node2D) -> void:
	_world = world
	layer = 9  # under the HUD, so the end screens cover it


func _ready() -> void:
	_image.fill(UNSEEN)
	if _world.map == null:
		_ensure_memory()
		for i in CELLS:
			if GameState.explored[i] == 1:
				_paint(Vector2i(i % SIZE, i / SIZE))
	else:
		_recentre(_world.world_to_cell(_world.player.position))
	_texture = ImageTexture.create_from_image(_image)
	_view.atlas = _texture
	_small.texture = _view
	_small.position = Vector2(-SMALL - 6, 6)
	_small.anchor_left = 1.0
	_small.anchor_right = 1.0
	_small.offset_left = -SMALL - 6
	_small.offset_right = -6
	_small.offset_top = 6
	_small.offset_bottom = 6 + SMALL
	_small.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame(_small))
	add_child(_small)
	_dot.size = Vector2(3, 3)
	_dot.color = Color.WHITE
	_small.add_child(_dot)
	_build_big()
	_world.tile_changed.connect(func(cell: Vector2i, _old: int, _new: int) -> void:
		if is_explored(cell):
			_paint(cell)
			_dirty = true)
	update()


func _frame(around: Control) -> ColorRect:
	var frame := ColorRect.new()
	frame.color = Color("7a4a26")
	frame.anchor_left = around.anchor_left
	frame.anchor_right = around.anchor_right
	frame.anchor_top = around.anchor_top
	frame.anchor_bottom = around.anchor_bottom
	frame.offset_left = around.offset_left - 2
	frame.offset_right = around.offset_right + 2
	frame.offset_top = around.offset_top - 2
	frame.offset_bottom = around.offset_bottom + 2
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return frame


func _build_big() -> void:
	_big.set_anchors_preset(Control.PRESET_FULL_RECT)
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.add_child(dim)
	var map := TextureRect.new()
	_big_map = map
	map.texture = _texture
	for side in ["anchor_left", "anchor_right", "anchor_top", "anchor_bottom"]:
		map.set(side, 0.5)
	map.offset_left = -SIZE / 2.0
	map.offset_right = SIZE / 2.0
	map.offset_top = -SIZE / 2.0
	map.offset_bottom = SIZE / 2.0
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.add_child(_frame(map))
	_big.add_child(map)
	_big_dot.size = Vector2(4, 4)
	_big_dot.color = Color("ff3040")
	map.add_child(_big_dot)
	add_child(_big)


func set_full(open: bool) -> void:
	full_open = open
	_big.visible = open
	layer = 11 if open else 9  # the island map covers the HUD


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") and not _world.is_over():
		set_full(not full_open)
	elif full_open and GameState.creative and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		var at := _big_map.get_local_mouse_position()
		if not Rect2(Vector2.ZERO, Vector2(SIZE, SIZE)).has_point(at):
			return
		set_full(false)
		_world.creative.teleport(Vector2i(at) + _origin)
	elif full_open and event.is_action_pressed("ui_cancel"):
		set_full(false)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_big_dot.visible = fmod(Time.get_ticks_msec() / 400.0, 2.0) < 1.4
	update()


## A new run (or a damaged save) leaves the memory empty: make it the right size.
## Creative mode: marks everything around a cell as seen.
func reveal_area(center: Vector2i, radius: int) -> void:
	for x in range(-radius, radius + 1):
		for y in range(-radius, radius + 1):
			var cell := center + Vector2i(x, y)
			if x * x + y * y > radius * radius or (_world.map == null and not _inside(cell)) or is_explored(cell):
				continue
			if _world.map == null:
				GameState.explored[cell.y * SIZE + cell.x] = 1
			else:
				_remember(cell)
			_paint(cell)
	_dirty = true


func _ensure_memory() -> void:
	if GameState.explored.size() != CELLS:
		GameState.explored = PackedByteArray()
		GameState.explored.resize(CELLS)


func is_explored(cell: Vector2i) -> bool:
	if _world.map != null:
		var chunk := WorldMap.chunk_of(cell)
		var at := cell - chunk * CHUNK
		return GameState.explored_chunks.has(chunk) and GameState.explored_chunks[chunk][at.y * CHUNK + at.x] == 1
	_ensure_memory()
	return _inside(cell) and GameState.explored[cell.y * SIZE + cell.x] == 1


## Reveals around the player and redraws what changed.
func update() -> void:
	var cell: Vector2i = _world.world_to_cell(_world.player.position)
	if cell != _cell:
		_cell = cell
		_reveal(cell)
		if _world.map != null and _origin != _origin_for(cell):
			_recentre(cell)
		var local := cell - _origin
		var corner := Vector2i(clampi(local.x - SMALL / 2, 0, SIZE - SMALL), clampi(local.y - SMALL / 2, 0, SIZE - SMALL))
		_view.region = Rect2(corner, Vector2(SMALL, SMALL))
		_dot.position = Vector2(local - corner) - Vector2(1, 1)
		_big_dot.position = Vector2(local) - Vector2(2, 2)
	if _dirty:
		_dirty = false
		_texture.update(_image)


func _reveal(center: Vector2i) -> void:
	for x in range(-REVEAL_RADIUS, REVEAL_RADIUS + 1):
		for y in range(-REVEAL_RADIUS, REVEAL_RADIUS + 1):
			var cell := center + Vector2i(x, y)
			if x * x + y * y > REVEAL_RADIUS * REVEAL_RADIUS or (_world.map == null and not _inside(cell)) or is_explored(cell):
				continue
			if _world.map == null:
				GameState.explored[cell.y * SIZE + cell.x] = 1
			else:
				_remember(cell)
			_paint(cell)
			_dirty = true


func _paint(cell: Vector2i) -> void:
	var color := Color(String(TileDefs.get_def(_world.get_tile(cell)).get("map", "000000")))
	var mark: String = _world.landmarks.mark_at(cell)
	if mark != "":
		color = MARKS[mark]
	if _world.map != null:
		var chunk := WorldMap.chunk_of(cell)
		_picture(chunk).set_pixelv(cell - chunk * CHUNK, color)
	if _inside(cell - _origin):
		_image.set_pixelv(cell - _origin, color)


func _remember(cell: Vector2i) -> void:
	var chunk := WorldMap.chunk_of(cell)
	if not GameState.explored_chunks.has(chunk):
		var fresh := PackedByteArray()
		fresh.resize(CHUNK * CHUNK)
		GameState.explored_chunks[chunk] = fresh
	var at := cell - chunk * CHUNK
	GameState.explored_chunks[chunk][at.y * CHUNK + at.x] = 1


func _picture(chunk: Vector2i) -> Image:
	if not _pictures.has(chunk):
		var picture := Image.create(CHUNK, CHUNK, false, Image.FORMAT_RGBA8)
		picture.fill(UNSEEN)
		_pictures[chunk] = picture
	return _pictures[chunk]


func _origin_for(cell: Vector2i) -> Vector2i:
	var step := Vector2i(floori(cell.x / float(RECENTRE)), floori(cell.y / float(RECENTRE)))
	return step * RECENTRE + Vector2i.ONE * (RECENTRE / 2 - SIZE / 2)


## Moves the picture so the player is near its middle. Explored places are kept as small
## pictures, so coming back to them does not generate the map again.
func _recentre(cell: Vector2i) -> void:
	_origin = _origin_for(cell)
	_image.fill(UNSEEN)
	var window := Rect2i(_origin, Vector2i(SIZE, SIZE))
	for chunk: Vector2i in GameState.explored_chunks:
		if not window.intersects(Rect2i(chunk * CHUNK, Vector2i(CHUNK, CHUNK))):
			continue
		if not _pictures.has(chunk):  # after loading a save: paint it from the tiles
			_picture(chunk)
			for i in CHUNK * CHUNK:
				if GameState.explored_chunks[chunk][i] == 1:
					_paint(chunk * CHUNK + Vector2i(i % CHUNK, i / CHUNK))
		_image.blit_rect(_pictures[chunk], Rect2i(0, 0, CHUNK, CHUNK), chunk * CHUNK - _origin)
	_dirty = true


func _inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < SIZE and cell.y < SIZE
