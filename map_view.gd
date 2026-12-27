class_name MapView
extends Control
## The big picture on the map screen: explored chunks, waypoints and you. Drag to pan,
## wheel to zoom. It draws from the minimap's chunk pictures, so it has no edge.

signal picked(cell: Vector2i)    # left click without dragging
signal marked(cell: Vector2i)    # right click
signal zoom_asked(step: int)

const ZOOMS: Array[float] = [0.5, 1.0, 2.0, 4.0]  # screen pixels per tile
const CHUNK := 16
const PAINT_PER_FRAME := 6  # chunks painted from a loaded save each frame
const DRAG_SLACK := 3.0
const SEE_THROUGH := 0.55  # how solid unexplored ground is; explored ground is solid

var zoom := 1
var centre := Vector2.ZERO  # the tile in the middle of the view

var _map: Minimap
var _textures := {}  # chunk -> [ImageTexture, version]
var _pressed := false
var _dragged := 0.0


func _init(map: Minimap) -> void:
	_map = map
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func scale_now() -> float:
	return ZOOMS[zoom]


func set_zoom(value: int) -> void:
	zoom = clampi(value, 0, ZOOMS.size() - 1)
	queue_redraw()


func cell_at(point: Vector2) -> Vector2i:
	return Vector2i(((point - size / 2.0) / scale_now() + centre).floor())


func point_of(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5) - centre) * scale_now() + size / 2.0


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Minimap.UNSEEN, SEE_THROUGH))
	var step := scale_now()
	var first := WorldMap.chunk_of(cell_at(Vector2.ZERO))
	var last := WorldMap.chunk_of(cell_at(size))
	var budget := PAINT_PER_FRAME
	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			var chunk := Vector2i(x, y)
			if not _map.has_chunk(chunk):
				continue
			if not _map.is_painted(chunk):
				if budget <= 0:
					continue
				budget -= 1
			var corner := (Vector2(chunk * CHUNK) - centre) * step + size / 2.0
			draw_texture_rect(_texture(chunk), Rect2(corner.floor(), Vector2.ONE * CHUNK * step), false)
	var here := _map.player_cell()
	var seen := Vector2i(centre.floor())  # the layer being looked at
	for point: Dictionary in Waypoints.shown_with(seen):
		Waypoints.draw_icon(self, point["icon"], point["colour"], point_of(point["cell"]))
	if CaveGenerator.is_under(here) == CaveGenerator.is_under(seen) and fmod(Time.get_ticks_msec() / 400.0, 2.0) < 1.4:
		var at := point_of(here).floor()
		draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), Color.BLACK)
		draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), Color("ff3040"))


func _texture(chunk: Vector2i) -> ImageTexture:
	var version := _map.version_of(chunk)
	if not _textures.has(chunk):
		_textures[chunk] = [ImageTexture.create_from_image(_explored_only(chunk)), version]
	elif _textures[chunk][1] != version:
		(_textures[chunk][0] as ImageTexture).update(_explored_only(chunk))
		_textures[chunk][1] = version
	return _textures[chunk][0]


## The chunk's picture with unexplored pixels clear, so they are not darkened twice.
func _explored_only(chunk: Vector2i) -> Image:
	var picture: Image = _map.picture(chunk).duplicate()
	for x in CHUNK:
		for y in CHUNK:
			if picture.get_pixel(x, y).a < 1.0:
				picture.set_pixel(x, y, Color.TRANSPARENT)
	return picture


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if click != null:
		if click.button_index == MOUSE_BUTTON_LEFT:
			if click.pressed:
				_pressed = true
				_dragged = 0.0
			else:
				if _pressed and _dragged <= DRAG_SLACK:
					picked.emit(cell_at(click.position))
				_pressed = false
		elif click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
			marked.emit(cell_at(click.position))
		elif click.pressed and click.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_asked.emit(1)
		elif click.pressed and click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_asked.emit(-1)
		accept_event()
	elif motion != null and _pressed:
		_dragged += motion.relative.length()
		if _dragged > DRAG_SLACK:
			centre -= motion.relative / scale_now()
			queue_redraw()
