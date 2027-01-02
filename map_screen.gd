class_name MapScreen
extends Control
## The full map (M): the map view, and beside it your waypoints with their editor, or all that is
## yours (holdings_page.gd).

const LAYOUT := Vector2(480, 270)  # the parts below are placed in this box, centred
const VIEW := Rect2(6, 20, 290, 244)
const SIDE := Rect2(302, 6, 172, 258)

## True while a name is being typed, so the player stands still.
signal editing(on: bool)

var view: MapView
var holdings: HoldingsPage

var _box := Control.new()
var _tabs: Array[Button] = []
var _points: Array[Control] = []   # what belongs to the waypoints
var _world: Node2D
var _map: Minimap
var _list := VBoxContainer.new()
var _actions := HBoxContainer.new()
var _coords: Button
var _places: Button
var _layer: Button
var _delete: Button
var _show: Button
var _place := Label.new()
var _editor := PanelContainer.new()
var _name := LineEdit.new()
var _icons: Array[Button] = []
var _colours: Array[Button] = []
var _selected: Variant = null  # the waypoint picked in the list
var _changing: Variant = null  # the waypoint in the editor; null = a new one
var _cell := Vector2i.ZERO     # where a new one goes
var _icon := "flag"
var _colour := 0


func _init(world: Node2D, map: Minimap) -> void:
	_world = world
	_map = map


func _ready() -> void:
	# offsets too: anchors alone would keep the size at 0 and leave the HUD showing
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Hud.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.4)  # light, so you can see where you walk
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_box.set_anchors_preset(Control.PRESET_CENTER)
	_box.offset_left = -LAYOUT.x / 2.0
	_box.offset_top = -LAYOUT.y / 2.0
	_box.offset_right = LAYOUT.x / 2.0
	_box.offset_bottom = LAYOUT.y / 2.0
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	var frame := Panel.new()  # a border only: a filled box would hide the world
	frame.add_theme_stylebox_override("panel", UiStyle.box("frame", 0, 0))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.position = VIEW.position - Vector2(3, 3)
	frame.size = VIEW.size + Vector2(6, 6)
	_box.add_child(frame)
	view = MapView.new(_map)
	view.position = VIEW.position
	view.size = VIEW.size
	view.picked.connect(_on_picked)
	view.marked.connect(func(cell: Vector2i) -> void: _edit(null, cell))
	view.zoom_asked.connect(zoom_by)
	view.place_picked.connect(open_journal)
	_box.add_child(view)
	_place.position = Vector2(4, 4)
	_place.add_theme_stylebox_override("normal", UiStyle.box("chip", 3, 0))
	_box.add_child(_place)
	_build_side()
	_build_editor()


## Call when the screen opens: centres on the player.
func opened() -> void:
	view.centre = Vector2(_map.player_cell())
	_selected = null
	close_editor()
	refresh()


func zoom_by(step: int) -> void:
	view.set_zoom(view.zoom + step)


func is_editing() -> bool:
	return _editor.visible


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var at := Waypoints.coords(view.cell_at(view.get_local_mouse_position()), _map.spawn_cell()) \
		if Rect2(Vector2.ZERO, view.size).has_point(view.get_local_mouse_position()) \
		else Waypoints.coords(_map.player_cell(), _map.spawn_cell())
	_place.text = "%s   Drag: pan   Right click: waypoint" % ("X %d, Y %d" % [at.x, at.y] if GameSettings.coordinates else "Map")


# --- The list -----------------------------------------------------------------

func _build_side() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(4))
	panel.position = SIDE.position
	panel.size = SIDE.size
	_box.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	panel.add_child(box)
	var tabs := _row(box)
	_tabs.append(_button(tabs, "Waypoints", show_yours.bind(false), "What you found and marked"))
	_tabs.append(_button(tabs, "Yours", show_yours.bind(true), "Everything you own: settlements, outposts, trade"))
	for tab in _tabs:
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var zooms := _row(box)
	_button(zooms, "-", zoom_by.bind(-1), "Zoom out")
	_button(zooms, "+", zoom_by.bind(1), "Zoom in")
	_button(zooms, "Centre", func() -> void:
		view.centre = Vector2(_map.player_cell())
		refresh(), "Back to you")
	_coords = _button(box, "", func() -> void:
		GameSettings.coordinates = not GameSettings.coordinates
		GameSettings.save()
		refresh(), "Coordinates, also in Settings")
	_places = _button(box, "", func() -> void:
		GameSettings.places = not GameSettings.places
		GameSettings.save()
		refresh(), "The icons of what you found, on both maps")
	_layer = _button(box, "", func() -> void:
		var lowest := Levels.DUNGEONS if _world.level == Levels.DUNGEONS else Levels.CORE   # their map only while you are in one
		view.centre.y += Levels.DEPTH * (1 if _layer_seen() > lowest else _layer_seen())
		refresh(), "Look at the surface, the caves, the Deeps or the Core")
	_layer.visible = _world.map != null
	var journal := _button(box, "Journal (%s)" % Keybinds.name_of("journal"), open_journal, "Everything you found")
	journal.icon = MenuIcons.picture("journal")
	journal.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var add := _button(box, "Add waypoint here", func() -> void: _edit(null, _map.player_cell()), "")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 1)
	scroll.add_child(_list)
	box.add_child(_actions)
	_actions.add_theme_constant_override("separation", 2)
	_button(_actions, "Edit", func() -> void: _edit(_selected, _selected["cell"]), "")
	_show = _button(_actions, "", func() -> void:
		_selected["hidden"] = not _selected["hidden"]
		refresh(), "Show or hide on the maps")
	_delete = _button(_actions, "", _on_delete, "")
	_points = [_places, journal, add, scroll]
	holdings = HoldingsPage.new(_world, view)
	holdings.visible = false
	box.add_child(holdings)


## Everything you own instead of the waypoints. It stays that way until you change it back.
func show_yours(on: bool, at: Variant = null) -> void:
	view.shows_yours = on
	close_editor()
	if on and at != null:
		holdings.go(at)
	refresh()


## Closes the map and opens the journal, at a place if one is given.
func open_journal(at: Vector2i = MapView.NOWHERE) -> void:
	_map.set_full(false)
	_world.journal.open_at(at)


func _layer_seen() -> int:
	return Levels.layer(Vector2i(view.centre.floor()))


func refresh() -> void:
	for i in 2:
		_tabs[i].set_pressed_no_signal((i == 1) == view.shows_yours)
	for part in _points:
		part.visible = not view.shows_yours
	holdings.visible = view.shows_yours
	if view.shows_yours:
		holdings.refresh()
	_layer.text = ["Map: Surface", "Map: Caves", "Map: Deeps", "Map: Core", "Map: Dungeon"][-_layer_seen()]
	_places.text = "Found places: %s" % ("On" if GameSettings.places else "Off")
	_coords.text = "Coordinates: %s" % ("On" if GameSettings.coordinates else "Off")
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var here := _map.player_cell()
	var points := Waypoints.here()
	points.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return Vector2(Levels.flat(a["cell"]) - Levels.flat(here)).length_squared() \
			< Vector2(Levels.flat(b["cell"]) - Levels.flat(here)).length_squared())
	for point: Dictionary in points:
		_add_entry(point, here)
	if points.is_empty():
		var none := Label.new()
		none.text = "No waypoints yet"
		_list.add_child(none)
	_actions.visible = _selected != null and not view.shows_yours
	if _selected != null:
		_show.text = "Show" if _selected["hidden"] else "Hide"
		_delete.text = "Delete"


## Two lines: the name, then distance, direction and notes.
func _add_entry(point: Dictionary, here: Vector2i) -> void:
	var note := Waypoints.bearing(here, point["cell"])
	if Levels.layer(point["cell"]) != Levels.layer(here):
		note += ", below" if Levels.layer(point["cell"]) < Levels.layer(here) else ", above"
	if point["hidden"]:
		note += ", hidden"
	var entry := _button(_list, "%s\n%s" % [point["name"], note], _select.bind(point), "")
	entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
	entry.clip_text = true
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := UiStyle.box("button_lit" if is_same(point, _selected) else "button", 16, 1)
	entry.add_theme_stylebox_override("normal", style)
	entry.add_theme_stylebox_override("hover", style)
	entry.draw.connect(func() -> void:
		Waypoints.draw_icon(entry, point["icon"], point["colour"], Vector2(8, entry.size.y / 2.0)))


## Picking an entry also moves the view to it, on whichever layer it is.
func _select(point: Dictionary) -> void:
	_selected = point
	view.centre = Vector2(point["cell"])
	refresh.call_deferred()  # not while the pressed button is still busy


func _on_delete() -> void:
	if _delete.text == "Delete":
		_delete.text = "Sure?"
		return
	Waypoints.remove(_selected)
	_selected = null
	refresh.call_deferred()


func _on_picked(cell: Vector2i) -> void:
	if GameState.creative:
		_map.set_full(false)
		_world.creative.teleport(cell)


# --- The editor ---------------------------------------------------------------

func _build_editor() -> void:
	_editor.add_theme_stylebox_override("panel", Hud.panel_style(8))
	_editor.position = Vector2(75, 70)
	_editor.visible = false
	_box.add_child(_editor)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_editor.add_child(box)
	_name.max_length = Waypoints.NAME_MAX
	_name.placeholder_text = "Name"
	_name.custom_minimum_size = Vector2(140, 0)
	_name.text_submitted.connect(func(_text: String) -> void: _save())
	box.add_child(_name)
	var grid := GridContainer.new()
	grid.columns = 6
	box.add_child(grid)
	for icon in Waypoints.ICONS:
		var button := _button(grid, "", _pick_icon.bind(icon), icon.capitalize())
		button.custom_minimum_size = Vector2(22, 16)
		button.draw.connect(func() -> void:
			Waypoints.draw_icon(button, icon, _colour, button.size / 2.0)
			if icon == _icon:
				button.draw_rect(Rect2(Vector2.ZERO, button.size), Color.WHITE, false, 1.0))
		_icons.append(button)
	var colours := _row(box)
	for i in Waypoints.COLOURS.size():
		var button := _button(colours, "", _pick_colour.bind(i), "")
		button.custom_minimum_size = Vector2(22, 12)
		button.draw.connect(func() -> void:
			button.draw_rect(Rect2(Vector2(4, 3), button.size - Vector2(8, 6)), Waypoints.COLOURS[i])
			if i == _colour:
				button.draw_rect(Rect2(Vector2.ZERO, button.size), Color.WHITE, false, 1.0))
		_colours.append(button)
	var end := _row(box)
	_button(end, "Save", _save, "")
	_button(end, "Cancel", close_editor, "")


func _edit(point: Variant, cell: Vector2i) -> void:
	_changing = point
	_cell = cell
	_name.text = point["name"] if point != null else ""
	_icon = point["icon"] if point != null else "flag"
	_colour = point["colour"] if point != null else 0
	_editor.visible = true
	_name.grab_focus()
	_redraw_choices()
	editing.emit(true)


func close_editor() -> void:
	if not _editor.visible:
		return
	_editor.visible = false
	_name.release_focus()
	editing.emit(false)


func _pick_icon(icon: String) -> void:
	_icon = icon
	_redraw_choices()


func _pick_colour(colour: int) -> void:
	_colour = colour
	_redraw_choices()


func _redraw_choices() -> void:
	for button in _icons + _colours:
		button.queue_redraw()


func _save() -> void:
	if _changing == null:
		_selected = Waypoints.add(_cell, _name.text, _icon, _colour)
	else:
		_changing["name"] = Waypoints.clean(_name.text)
		_changing["icon"] = _icon
		_changing["colour"] = _colour
	close_editor()
	refresh.call_deferred()


## Esc leaves the editor, not the map. (Before the name box can swallow it.)
func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and _editor.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_editor()


func _row(into: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	into.add_child(row)
	return row


## Buttons never take focus, so Space and Enter keep their game meaning.
func _button(into: Control, text: String, action: Callable, tip: String) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	into.add_child(button)
	return button
