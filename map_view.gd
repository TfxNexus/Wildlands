class_name MapView
extends Control
## The big picture on the map screen: explored chunks, waypoints and you. Drag to pan,
## wheel to zoom. It draws from the minimap's chunk pictures, so it has no edge.

signal picked(cell: Vector2i)    # left click without dragging
signal marked(cell: Vector2i)    # right click
signal zoom_asked(step: int)
signal place_picked(cell: Vector2i)   # the icon of a found place

const ZOOMS: Array[float] = [0.5, 1.0, 2.0, 4.0]  # screen pixels per tile
const CHUNK := 16
const PAINT_PER_FRAME := 6  # chunks painted from a loaded save each frame
const DRAG_SLACK := 3.0
const CROWDED := 9.0      # px: at the smaller zooms, icons closer than this to another wait for you to zoom in
const NOWHERE := Vector2i.MAX
const SEE_THROUGH := 0.55  # how solid unexplored ground is; explored ground is solid

var zoom := 1
var centre := Vector2.ZERO  # the tile in the middle of the view
var yours: Array[Holdings.Place] = []   # what you own; found places and waypoints step back for it
var shows_yours := false

var _map: Minimap
var _raiders: Texture2D       # held here, see discoveries.gd
var _shown := {}     # cells of found places that have an icon now -> where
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
	Settlement.draw_on_map(self, Levels.layer(seen), func(cell: Vector2i) -> Vector2: return (Vector2(cell) - centre) * step + size / 2.0, Rect2(Vector2.ZERO, size))
	Trade.draw_on_map(self, Levels.layer(seen), point_of, Rect2(Vector2.ZERO, size))
	if shows_yours:
		_shown.clear()
		_draw_yours(Levels.layer(seen))
	else:
		_draw_places(seen)
	if _raiders == null:
		_raiders = load(Discoveries.SHEET)
	var raid := Raids.mark()
	if raid != Settlement.NONE and Levels.layer(seen) == 0 and fmod(Time.get_ticks_msec() / 500.0, 2.0) < 1.5:
		draw_texture_rect_region(_raiders, Rect2(point_of(raid).floor() - Vector2(5, 5), Vector2(11, 11)), Discoveries.region_of("raiders"))
	for point: Dictionary in (Waypoints.shown_with(seen) if not shows_yours else []):
		Waypoints.draw_icon(self, point["icon"], point["colour"], point_of(point["cell"]))
	if Levels.layer(here) == Levels.layer(seen) and fmod(Time.get_ticks_msec() / 400.0, 2.0) < 1.4:
		var at := point_of(here).floor()
		draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), Color.BLACK)
		draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), Color("ff3040"))


## The icons of what you found, and the name of the one under the mouse.
func _draw_places(seen: Vector2i) -> void:
	_shown.clear()
	if not GameSettings.places:
		return
	for cell in Discoveries.shown_with(seen):
		var at := point_of(cell)
		if Rect2(Vector2.ZERO, size).grow(6).has_point(at):
			_shown[cell] = at
	if zoom < 2:
		_shown = Discoveries.uncrowded(_shown, CROWDED)
	for cell: Vector2i in _shown:
		Discoveries.draw_icon(self, GameState.found[cell]["type"], _shown[cell])
	var over := place_at(get_local_mouse_position())
	if over != NOWHERE:
		_draw_tip(Discoveries.title(GameState.found[over]), _shown[over])


## An icon for all that is yours, and how many it stands for.
func _draw_yours(layer: int) -> void:
	if _raiders == null:
		_raiders = load(Discoveries.SHEET)
	var font := get_theme_default_font()
	var over := []
	for mark: Array in Holdings.marks(yours, layer, scale_now()):
		var at: Vector2 = ((mark[2] + Vector2(0.5, 0.5) - centre) * scale_now() + size / 2.0).floor()
		if not Rect2(Vector2.ZERO, size).grow(6).has_point(at):
			continue
		draw_texture_rect_region(_raiders, Rect2(at - Vector2(5, 5), Vector2(11, 11)), Discoveries.region_of(mark[1]))
		if mark[3] > 1 and zoom >= 2:
			for shade: Array in [[Vector2(1, 1), Color("1d1626")], [Vector2.ZERO, Color.WHITE]]:
				draw_string(font, at + Vector2(5, 9) + shade[0], str(mark[3]), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, shade[1])
		if Rect2(at - Vector2(6, 6), Vector2(12, 12)).has_point(get_local_mouse_position()):
			over = [Holdings.words_of(mark), at]
	if not over.is_empty():
		_draw_tip(over[0], over[1])


func _draw_tip(words: String, at: Vector2) -> void:
	var font := get_theme_default_font()
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var spot: Vector2 = (at + Vector2(-wide / 2.0, -10)).round().clamp(Vector2(4, 12), size - Vector2(wide + 4, 4))
	draw_style_box(UiStyle.box("tip", 0, 0), Rect2(spot + Vector2(-4, -9), Vector2(wide + 8, 13)))
	draw_string(font, spot, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("ffe9a8"))


## The found place whose icon is at a point of the view, or NOWHERE.
func place_at(point: Vector2) -> Vector2i:
	for cell: Vector2i in _shown:
		if Rect2(_shown[cell] - Vector2(6, 6), Vector2(12, 12)).has_point(point):
			return cell
	return NOWHERE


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
					var place := place_at(click.position)
					if place != NOWHERE and not GameState.creative:
						place_picked.emit(place)
					else:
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
