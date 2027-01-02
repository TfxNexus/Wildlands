class_name Minimap
extends CanvasLayer
## A map that fills in as you walk. Small view in the top right (zoomable, with waypoint
## markers and coordinates); M opens the full map (map_screen.gd).
## What has been seen lives in GameState.explored, so it is saved.

const SIZE := 192                # tiles shown by the big map
const CHUNK := 16
const RECENTRE := 32             # endless map: the picture moves in steps this big
const CELLS := SIZE * SIZE
const REVEAL_RADIUS := 13        # tiles: a bit more than half the screen height
const REVEAL_INSIDE := 5         # in a hill
const REVEAL_HIGHER := 4        # more for every level you stand higher
const RAMP := Color("d8b070")
const LAYERS: Array[String] = ["", " cave", " deeps", " core", " dungeon"]
const SMALL := 56                # size of the corner map in pixels
const SMALL_ZOOMS: Array[int] = [112, 56, 28]  # tiles it can show
const UNSEEN := Color(0.08, 0.06, 0.12, 0.85)
const MARKS := {"ruin": Color("ff70d0"), "wreck": Color("ff9040"), "cave": Color("101010"), "sinkhole": Color("101010"),
	"hollow_tree": Color("101010"), "crevasse": Color("101010"), "well": Color("101010"), "chest": Color("ffe040"), "place": Color("ff8ae0")}

signal toggled_editing(on: bool)

var full_open := false
var screen: MapScreen

var _world: Node2D
var _image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
var _texture: ImageTexture
var _small := TextureRect.new()
var _small_frame: Control
var _view := AtlasTexture.new()
var _dot := ColorRect.new()
var _sheet: Texture2D = load(Discoveries.SHEET)
var _marks := Control.new()      # waypoint markers on the corner map
var _coords := Label.new()
var _corner := Vector2i.ZERO     # the picture's pixel at the corner map's top left
var _cell := Vector2i(-999, -999)
var _level := 0
var _dirty := false
var _origin := Vector2i.ZERO     # the cell at the top left of the picture
var _pictures := {}              # chunk -> Image of its explored cells
var _versions := {}              # chunk -> how often its picture changed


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
		_recentre(player_cell())
	_texture = ImageTexture.create_from_image(_image)
	_view.atlas = _texture
	_small.texture = _view
	_small.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_small.anchor_left = 1.0
	_small.anchor_right = 1.0
	_small.offset_left = -SMALL - 6
	_small.offset_right = -6
	_small.offset_top = 6
	_small.offset_bottom = 6 + SMALL
	_small.mouse_filter = Control.MOUSE_FILTER_STOP
	_small.gui_input.connect(_on_small_input)
	_small_frame = _frame(_small)
	add_child(_small_frame)
	add_child(_small)
	_dot.size = Vector2(3, 3)
	_dot.color = Color.WHITE
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_small.add_child(_dot)
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	_small.add_child(_marks)
	_build_extras()
	screen = MapScreen.new(_world, self)
	screen.visible = false
	screen.editing.connect(func(on: bool) -> void: toggled_editing.emit(on))
	add_child(screen)
	_world.tile_changed.connect(func(cell: Vector2i, _old: int, _new: int) -> void:
		if is_explored(cell):
			_paint(cell)
			_dirty = true)
	update()


func _frame(around: Control) -> Panel:
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box("small", 0, 0))
	frame.anchor_left = around.anchor_left
	frame.anchor_right = around.anchor_right
	frame.anchor_top = around.anchor_top
	frame.anchor_bottom = around.anchor_bottom
	frame.offset_left = around.offset_left - 3
	frame.offset_right = around.offset_right + 3
	frame.offset_top = around.offset_top - 3
	frame.offset_bottom = around.offset_bottom + 3
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return frame


## The zoom buttons beside the corner map and the coordinates under it.
func _build_extras() -> void:
	var theme := Hud.make_theme()
	for i in 2:
		var button := Button.new()
		button.theme = theme
		button.text = ["+", "-"][i]
		button.tooltip_text = ["Zoom in", "Zoom out"][i]
		button.focus_mode = Control.FOCUS_NONE
		UiStyle.dress(button, "button", "button_lit", "button_down", 0, 0)
		button.anchor_left = 1.0
		button.anchor_right = 1.0
		button.offset_right = -SMALL - 10
		button.offset_left = button.offset_right - 11
		button.offset_top = 4 + i * 13
		button.offset_bottom = button.offset_top + 12
		button.pressed.connect(zoom_small.bind([1, -1][i]))
		add_child(button)
	_coords.theme = theme
	_coords.anchor_left = 1.0
	_coords.anchor_right = 1.0
	_coords.offset_left = -4
	_coords.offset_right = -4
	_coords.offset_top = 6 + SMALL + 3
	_coords.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_coords.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coords.add_theme_stylebox_override("normal", UiStyle.box("chip", 3, 0))
	add_child(_coords)


## Positive steps zoom in.
func zoom_small(step: int) -> void:
	GameSettings.minimap_zoom = clampi(GameSettings.minimap_zoom + step, 0, SMALL_ZOOMS.size() - 1)
	GameSettings.save()
	_place_small()


func _on_small_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	if click.button_index == MOUSE_BUTTON_WHEEL_UP:
		zoom_small(1)
	elif click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		zoom_small(-1)


## Cuts the part around the player out of the picture.
func _place_small() -> void:
	var shown := SMALL_ZOOMS[clampi(GameSettings.minimap_zoom, 0, SMALL_ZOOMS.size() - 1)]
	var local := _cell - _origin
	_corner = Vector2i(clampi(local.x - shown / 2, 0, SIZE - shown), clampi(local.y - shown / 2, 0, SIZE - shown))
	_view.region = Rect2(_corner, Vector2(shown, shown))
	_dot.position = (Vector2(local - _corner) * SMALL / shown).floor() - Vector2(1, 1)


## Waypoints off the corner map wait on its edge, on the side they lie.
func _draw_marks() -> void:
	var shown := _view.region.size.x
	Settlement.draw_on_map(_marks, Levels.layer(_cell), func(cell: Vector2i) -> Vector2: return Vector2(cell - _origin - _corner) * SMALL / shown, Rect2(0, 0, SMALL, SMALL))
	if GameSettings.places:
		var spots := {}
		for cell in Discoveries.shown_with(_cell):
			var spot := (Vector2(cell - _origin - _corner) + Vector2(0.5, 0.5)) * SMALL / shown
			if Rect2(5, 5, SMALL - 10, SMALL - 10).has_point(spot):
				spots[cell] = spot
		spots = Discoveries.uncrowded(spots, MapView.CROWDED)
		for cell: Vector2i in spots:
			Discoveries.draw_icon(_marks, GameState.found[cell]["type"], spots[cell])
	for boat in GameState.boats if Levels.layer(_cell) == 0 else []:
		var at := (Vector2(Boats.cell_of(boat) - _origin - _corner) + Vector2(0.5, 0.5)) * SMALL / shown
		if boat["id"] != GameState.boat and Rect2(5, 5, SMALL - 10, SMALL - 10).has_point(at):
			_marks.draw_texture_rect_region(_sheet, Rect2(at.floor() - Vector2(5, 5), Vector2(11, 11)), Discoveries.region_of("sailing boat"))
	for point: Dictionary in Waypoints.shown_with(_cell):
		var at := (Vector2(point["cell"] - _origin - _corner) + Vector2(0.5, 0.5)) * SMALL / shown
		Waypoints.draw_icon(_marks, point["icon"], point["colour"], at.clamp(Vector2(3, 3), Vector2.ONE * (SMALL - 4)))


func spawn_cell() -> Vector2i:
	return _world.world_to_cell(_world._find_spawn()) if _world.map == null else _world.map.spawn


func player_cell() -> Vector2i:
	return _world.open_air(_world.player.position)


func set_full(open: bool) -> void:
	full_open = open
	# the HUD and corner map would show through the see-through map as overlapping text
	_world.hud.visible = not open
	for child in get_children():
		if child != screen:
			child.visible = not open
	layer = 11 if open else 9  # the full map covers the HUD
	if open:
		screen.visible = true
		screen.opened()
	else:
		screen.close_editor()
		screen.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") and not _world.is_over():
		set_full(not full_open)
	elif event.is_action_pressed("map_zoom") and not _world.is_over():
		if full_open:
			screen.view.set_zoom((screen.view.zoom + 1) % MapView.ZOOMS.size())
		else:
			zoom_small(1 if GameSettings.minimap_zoom < SMALL_ZOOMS.size() - 1 else -SMALL_ZOOMS.size())
	elif full_open and event.is_action_pressed("ui_cancel"):
		set_full(false)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	update()
	_marks.queue_redraw()
	_small.visible = GameSettings.minimap and not full_open
	_small_frame.visible = _small.visible
	_coords.visible = GameSettings.coordinates and not full_open
	if _coords.visible:
		var at := Waypoints.coords(_cell, spawn_cell())
		var height: int = _world.heights.at(Levels.on(_cell, _world.level))
		_coords.text = "%d, %d%s" % [at.x, at.y, LAYERS[-Levels.layer(_cell)] if Levels.is_cave(_cell) else ", level %d" % height if height > 0 else ""]
		if _world.in_hill():
			_coords.text += ", inside"
		if GameState.diving:
			_coords.text += ", under water"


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


## Only what lies between two distances from a cell. For the endless map.
func reveal_ring(center: Vector2i, from: float, to: float) -> void:
	for y in range(-ceili(to), ceili(to) + 1):
		var wide := floori(sqrt(maxf(0.0, to * to - y * y)))
		for x in range(0, wide + 1):
			if x * x + y * y < from * from:
				continue
			for cell: Vector2i in [center + Vector2i(x, y), center + Vector2i(-x, y)]:
				if _world.map != null and not is_explored(cell):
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
	var cell := player_cell()
	if cell != _cell or _world.level != _level:
		_level = _world.level
		_cell = cell
		_reveal(cell)
		if _world.map != null and _origin != _origin_for(cell):
			_recentre(cell)
		_place_small()
	if _dirty:
		_dirty = false
		_texture.update(_image)


func _reveal(center: Vector2i) -> void:
	var reach: int = REVEAL_INSIDE if _world.in_hill() else REVEAL_RADIUS + REVEAL_HIGHER * _world.heights.at(center)
	for x in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			var cell := center + Vector2i(x, y)
			if x * x + y * y > reach * reach or (_world.map == null and not _inside(cell)) or is_explored(cell):
				continue
			if _world.map == null:
				GameState.explored[cell.y * SIZE + cell.x] = 1
			else:
				_remember(cell)
			_paint(cell)
			_dirty = true


## A tunnel below this cell changed.
func repaint(cell: Vector2i) -> void:
	if is_explored(cell):
		_paint(cell)
		_dirty = true


func _paint(cell: Vector2i) -> void:
	var color := _color_of(cell)
	var chunk := WorldMap.chunk_of(cell)
	picture(chunk).set_pixelv(cell - chunk * CHUNK, color)
	_versions[chunk] = version_of(chunk) + 1
	if _inside(cell - _origin):
		_image.set_pixelv(cell - _origin, color)


func _color_of(cell: Vector2i) -> Color:
	var shown := cell
	for level in range(1, _world.heights.at(cell) + 1):  # a tunnel shows through the hill
		if _world.inside.is_dug(Levels.on(cell, level)):
			shown = Levels.on(cell, level)
	if _world.bridges != null and _world.bridges.over(cell) != Bridges.NONE:
		shown = _world.bridges.over(cell)
	var color := Color(String(TileDefs.get_def(_world.get_tile(shown)).get("map", "000000")))
	if shown != cell:
		return color
	var regions: CaveRegions = _world.regions_of(cell)
	if regions != null and color in [Color("2c2438"), Color("5a4f6a")]:   # floor and rock of the caves
		return Color(String(regions.map_colours(cell)[0 if color == Color("2c2438") else 1]))
	var mark: String = _world.landmarks.mark_at(cell)
	if mark != "":
		return MARKS[mark]
	if _world.heights.way(cell) != Vector2i.ZERO:
		return RAMP
	return color.darkened(0.4) if _world.heights.is_cliff(cell) else color.lightened(0.13 * _world.heights.at(cell))


func _remember(cell: Vector2i) -> void:
	var chunk := WorldMap.chunk_of(cell)
	if not GameState.explored_chunks.has(chunk):
		var fresh := PackedByteArray()
		fresh.resize(CHUNK * CHUNK)
		GameState.explored_chunks[chunk] = fresh
	var at := cell - chunk * CHUNK
	GameState.explored_chunks[chunk][at.y * CHUNK + at.x] = 1


## A chunk's picture. A new one gets everything already explored there painted in.
func picture(chunk: Vector2i) -> Image:
	if not _pictures.has(chunk):
		var fresh := Image.create(CHUNK, CHUNK, false, Image.FORMAT_RGBA8)
		fresh.fill(UNSEEN)
		_pictures[chunk] = fresh
		for i in CHUNK * CHUNK:
			var cell := chunk * CHUNK + Vector2i(i % CHUNK, i / CHUNK)
			if (_world.map != null or _inside(cell)) and is_explored(cell):
				fresh.set_pixelv(cell - chunk * CHUNK, _color_of(cell))
	return _pictures[chunk]


func is_painted(chunk: Vector2i) -> bool:
	return _pictures.has(chunk)


## True if there is anything to draw for this chunk.
func has_chunk(chunk: Vector2i) -> bool:
	return GameState.explored_chunks.has(chunk) if _world.map != null else _pictures.has(chunk)


func version_of(chunk: Vector2i) -> int:
	return int(_versions.get(chunk, 0))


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
		_image.blit_rect(picture(chunk), Rect2i(0, 0, CHUNK, CHUNK), chunk * CHUNK - _origin)
	_dirty = true


func _inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < SIZE and cell.y < SIZE
