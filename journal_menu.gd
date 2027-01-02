class_name JournalMenu
extends CanvasLayer
## The journal (2.8, D-132): everything you found, with a picture, what it is good for, and whether
## there is something to get again. On the left the list, on the right the place you picked.
## What is in it is kept by discoveries.gd; this only shows it.

signal toggled(open: bool)

const NOWHERE := Vector2i.MAX
const SHOWN := 5              # people of a village by name; the others when you point there
const LIST := Vector2(206, 170)
const PAPER := Vector2(214, 66)      # the picture of a place
const LONGEST := 150                 # rows shown at once; the search finds the rest
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const GOOD := Color("9fe08a")
const WAIT := Color("f0b070")

var is_open := false
var picked := NOWHERE

var _world: Node2D
var _root := Control.new()
var _group := 0
var _nearest := false
var _query := ""
var _tabs: Array[Button] = []
var _search := LineEdit.new()
var _order: Button
var _count := CraftMenu.text(HINT_COLOR)
var _list := VBoxContainer.new()
var _rows := {}                      # cell -> Button
var _page := VBoxContainer.new()


func _init(world: Node2D) -> void:
	_world = world
	layer = 11


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Hud.make_theme()
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(7))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	panel.add_child(box)

	var top := _row(box)
	for i in Discoveries.GROUPS.size():
		var tab := _button(top, "", show_group.bind(i))
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs.append(tab)
	_button(top, "X", set_open.bind(false))

	var tools := _row(box)
	_search.placeholder_text = "Search"
	_search.clear_button_enabled = true
	_search.custom_minimum_size.x = 120
	_search.text_changed.connect(func(text: String) -> void:
		_query = text
		_fill())
	_search.text_submitted.connect(func(_text: String) -> void: _search.release_focus())
	tools.add_child(_search)
	_order = _button(tools, "", func() -> void:
		_nearest = not _nearest
		_fill())
	_order.custom_minimum_size.x = 82
	_button(tools, "Collection", func() -> void:
		set_open(false)
		_world.collection_menu.set_open(true)).tooltip_text = "Fish, plants, creatures and more that you found (%s)" % Keybinds.name_of("collection")
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tools.add_child(_count)

	var both := _row(box)
	both.add_theme_constant_override("separation", 5)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = LIST
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	both.add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 1)
	scroll.add_child(_list)
	_page.custom_minimum_size = Vector2(PAPER.x, LIST.y)
	_page.add_theme_constant_override("separation", 2)
	both.add_child(_page)
	var hint := CraftMenu.text(HINT_COLOR, "1-5 Page   %s / %s Close" % [Keybinds.name_of("journal"), Keybinds.name_of("inventory")])
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)


func _row(into: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	into.add_child(row)
	return row


## Buttons never take focus, so Space and Enter keep their game meaning.
func _button(into: Control, text: String, action: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(action)
	into.add_child(made)
	return made


func set_open(value: bool) -> void:
	if value == is_open:
		return
	is_open = value
	_root.visible = value
	if value:
		_world.discoveries.look_around()
		refresh()
	else:
		_search.release_focus()
	toggled.emit(value)


## Opens at a place, or where it was if none is given.
func open_at(cell: Vector2i = NOWHERE) -> void:
	if GameState.found.has(cell):
		picked = cell
		_group = 0
		_search.text = ""
		_query = ""
	set_open(true)
	if _rows.has(cell):
		await get_tree().process_frame   # until the list has its height
		if is_open and _rows.has(cell):
			(_list.get_parent() as ScrollContainer).ensure_control_visible(_rows[cell])


func show_group(group: int) -> void:
	_group = group
	refresh()


func refresh() -> void:
	var many := {}
	for one: Dictionary in GameState.found.values():
		var group: String = Discoveries.info(one["type"])["group"]
		many[group] = int(many.get(group, 0)) + 1
	for i in _tabs.size():
		var named := Discoveries.GROUPS[i]
		_tabs[i].text = "%s %d" % [named, GameState.found.size() if i == 0 else int(many.get(named, 0))]
		_tabs[i].set_pressed_no_signal(i == _group)
	_fill()


# --- The list ------------------------------------------------------------------------------------

## The cells of what is found, on this page and with the words you search for.
func listed() -> Array[Vector2i]:
	var words := _query.to_lower().strip_edges().split(" ", false)
	var fits: Array[Vector2i] = []
	for cell: Vector2i in GameState.found:
		var one: Dictionary = GameState.found[cell]
		var about := Discoveries.info(one["type"])
		if _group > 0 and about["group"] != Discoveries.GROUPS[_group]:
			continue
		var text := " ".join([Discoveries.title(one), about["name"], about["good"], one["land"], one["type"]]).to_lower()
		if Array(words).all(func(word: String) -> bool: return text.contains(word)):
			fits.append(cell)
	if _nearest:
		var here := Vector2(Levels.flat(_here()))
		fits.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return here.distance_squared_to(Levels.flat(a)) < here.distance_squared_to(Levels.flat(b)))
	else:
		fits.reverse()   # the newest is the last one found
	return fits


func _here() -> Vector2i:
	return _world.minimap.player_cell()


func _fill() -> void:
	_order.text = "Nearest first" if _nearest else "Newest first"
	_order.tooltip_text = "Click to change the order"
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	_rows.clear()
	var cells := listed()
	for cell in cells.slice(0, LONGEST):
		_add_row(cell)
	if cells.is_empty():
		_note(_list, "Nothing here yet. Places you come\nacross go in here by themselves." if _query == "" else "Nothing called that", HINT_COLOR)
	elif cells.size() > LONGEST:
		_note(_list, "and %d more: search for them" % (cells.size() - LONGEST), HINT_COLOR)
	var group := Discoveries.GROUPS[_group]
	var kinds := Discoveries.kinds().filter(func(type: String) -> bool: return _group == 0 or Discoveries.info(type)["group"] == group)
	var known := {}
	for one: Dictionary in GameState.found.values():
		if one["type"] in kinds:
			known[one["type"]] = true
	_count.text = "%d of %d kinds found" % [known.size(), kinds.size()]
	if not cells.has(picked):
		picked = cells[0] if not cells.is_empty() else NOWHERE
	_mark_rows()
	_show_place()


func _note(into: Control, text: String, color: Color) -> Label:
	var label := CraftMenu.text(color, text)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	into.add_child(label)
	return label


func _add_row(cell: Vector2i) -> void:
	var one: Dictionary = GameState.found[cell]
	var row := _button(_list, "%s\n%s" % [Discoveries.title(one), _where(cell)], pick.bind(cell))
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.clip_text = true
	row.draw.connect(func() -> void: Discoveries.draw_icon(row, one["type"], Vector2(11, row.size.y / 2.0)))
	_rows[cell] = row


## How far it is, and what stands out about it.
func _where(cell: Vector2i) -> String:
	var note := Waypoints.bearing(_here(), cell)
	if Levels.layer(cell) != Levels.layer(_here()):
		note += ["", ", in the caves", ", in the Deeps", ", in the Core", ", in a dungeon"][-Levels.layer(cell)] if Levels.layer(cell) < 0 else ", above"
	if not GameState.found[cell]["been"]:
		note += ", not visited"
	elif _world.discoveries.days_left(cell) == 0:
		note += ", something to get"
	return note


func _mark_rows() -> void:
	for cell: Vector2i in _rows:
		var style := UiStyle.box("button_lit" if cell == picked else "button", 22, 1)
		_rows[cell].add_theme_stylebox_override("normal", style)
		_rows[cell].add_theme_stylebox_override("hover", style)


func pick(cell: Vector2i) -> void:
	picked = cell
	_mark_rows()
	_show_place()


# --- The place you picked ----------------------------------------------------------------------

func _show_place() -> void:
	for old in _page.get_children():
		_page.remove_child(old)
		old.queue_free()
	if picked == NOWHERE:
		return
	var one: Dictionary = GameState.found[picked]
	var about := Discoveries.info(one["type"])
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box("field", 2, 2))
	frame.custom_minimum_size = PAPER
	_page.add_child(frame)
	var middle := CenterContainer.new()
	frame.add_child(middle)
	var image := TextureRect.new()
	image.texture = CreativePictures.site(one["type"])
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var size := image.texture.get_size()
	var room := PAPER - Vector2(8, 6)
	var times := minf(room.x / size.x, room.y / size.y)
	image.custom_minimum_size = size * (minf(floorf(times), 3.0) if times >= 1.0 else times)
	middle.add_child(image)

	var head := _row(_page)
	head.add_theme_constant_override("separation", 6)
	head.add_child(CraftMenu.text(TITLE_COLOR, Discoveries.title(one)))
	if Discoveries.title(one) != about["name"]:
		head.add_child(CraftMenu.text(HINT_COLOR, about["name"]))
	_line("%s on day %d, %s" % ["In the %s, found" % one["land"] if one["land"] != "" else "Found", one["day"], _where(picked).get_slice(",", 0)], HINT_COLOR)
	_line(about["about"])
	_line(about["good"], GOOD)
	_now(one)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(gap)
	var end := _row(_page)
	_button(end, "Show on map", _show_on_map).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mark := _button(end, "Set waypoint" if _own_mark() == null else "Remove waypoint", _flip_mark)
	mark.tooltip_text = "A waypoint shows the way on the corner map"
	mark.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if GameState.creative:
		_button(end, "Go", _go).tooltip_text = "Creative: be there"


func _line(text: String, color: Color = CraftMenu.TEXT_COLOR) -> void:
	_note(_page, text, color).custom_minimum_size.x = PAPER.x


## Whether there is something for you now, or who lives there.
func _now(one: Dictionary) -> void:
	if not one["been"]:
		_line("You have only seen it from afar.", WAIT)
		return
	var type: String = one["type"]
	if type == "village":
		var living := PackedStringArray()
		for made: Dictionary in _world.discoveries.homes_of(one["name"]):
			living.append("%s (%s)" % [made["name"], made["person"]])
		if not living.is_empty():
			var text := "Here live " + ", ".join(living.slice(0, SHOWN)) + (" and %d more." % (living.size() - SHOWN) if living.size() > SHOWN else ".")
			var line := _note(_page, text, CraftMenu.TEXT_COLOR)
			line.custom_minimum_size.x = PAPER.x
			line.mouse_filter = Control.MOUSE_FILTER_STOP
			line.tooltip_text = "\n".join(living)
	elif type.ends_with(Discoveries.HOME):
		var area := Vector2i((Vector2(picked) / Villages.SIZE).floor())
		if not GameState.people.has(area):
			_line("You haven't talked to them yet.", WAIT)
			return
		var row := _row(_page)
		row.add_child(CraftMenu.text(CraftMenu.TEXT_COLOR, "Likes you"))
		var hearts := TalkMenu.Hearts.new()
		hearts.full = mini(int(GameState.people[area]["points"]) / Favors.HEART, Favors.HEARTS)
		row.add_child(hearts)
	else:
		var left: Variant = _world.discoveries.days_left(picked)
		if left == null:
			return
		if left == 0:
			_line("There is something to get here now.", GOOD)
		elif left < 0:
			_line("You have solved it.", WAIT)
		else:
			_line("Again in %d %s." % [left, "day" if left == 1 else "days"], WAIT)


func _show_on_map() -> void:
	set_open(false)
	_world.minimap.set_full(true)
	_world.minimap.screen.view.centre = Vector2(picked)
	_world.minimap.screen.refresh()


## Your own waypoint at the place, or null.
func _own_mark() -> Variant:
	for point: Dictionary in Waypoints.here():
		if point["cell"] == picked and not point["death"]:
			return point
	return null


func _flip_mark() -> void:
	var mark: Variant = _own_mark()
	if mark != null:
		Waypoints.remove(mark)
	else:
		var one: Dictionary = GameState.found[picked]
		var group: String = Discoveries.info(one["type"])["group"]
		var icon: String = {"People": "village", "Places": "star", "Ways down": "cave", "Caves": "chest"}[group]
		Waypoints.add(picked, Discoveries.title(one), icon, 1)
	_show_place.call_deferred()


func _go() -> void:
	set_open(false)
	_world.creative.teleport(picked + Vector2i.DOWN)


# --- Keys ----------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if event.is_action_pressed("journal"):
		if not is_open and (_world.player.locked or _world.is_over() or _world.minimap.screen.is_editing()):
			return
		if _world.minimap.full_open:
			_world.minimap.set_full(false)
		set_open(not is_open)
	elif not is_open:
		return
	elif event.is_action_pressed("ui_cancel"):
		set_open(false)
	elif key != null and key.pressed and not key.echo and key.physical_keycode >= KEY_1 and key.physical_keycode < KEY_1 + _tabs.size():
		show_group(key.physical_keycode - KEY_1)
	elif event.is_action_pressed("map"):
		set_open(false)
		_world.minimap.set_full(true)
	elif not event.is_action_pressed("craft"):
		return
	get_viewport().set_input_as_handled()
