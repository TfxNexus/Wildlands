class_name PortalMenu
extends CanvasLayer
## The page of a portal (3.5, D-168): its name and colour, and where you can go from here.
## Opens with a right click on it. The rules are in portals.gd.

signal toggled(open: bool)

const WIDE := 236
const ROW := Vector2(224, 24)
const SHOWN := 5             # rows before you scroll
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")

var is_open := false
var cell := Vector2i.ZERO

var _world: Node2D
var _root := Control.new()
var _name := LineEdit.new()
var _picture := AtlasTexture.new()
var _dots: Array[Button] = []
var _why := CraftMenu.text(HINT_COLOR)
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()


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
	box.custom_minimum_size.x = WIDE
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 7)
	box.add_child(top)
	var field := PanelContainer.new()
	field.add_theme_stylebox_override("panel", UiStyle.box("field", 2, 2))
	top.add_child(field)
	_picture.atlas = load("res://assets/art/portal.png")
	var shown := TextureRect.new()
	shown.texture = _picture
	shown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	field.add_child(shown)
	var beside := VBoxContainer.new()
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	beside.add_theme_constant_override("separation", 4)
	top.add_child(beside)
	var named := HBoxContainer.new()
	beside.add_child(named)
	_name.max_length = Portals.NAME_MAX
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.add_theme_color_override("font_color", TITLE_COLOR)
	_name.tooltip_text = "Click to give it another name"
	_name.text_changed.connect(func(to: String) -> void: _world.portals.rename(cell, to))
	_name.text_submitted.connect(func(_to: String) -> void: _name.release_focus())
	named.add_child(_name)
	_button(named, "X", set_open.bind(false))
	beside.add_child(CraftMenu.text(HINT_COLOR, "Name and colour of this portal"))
	var dots := HBoxContainer.new()
	dots.add_theme_constant_override("separation", 3)
	beside.add_child(dots)
	for i in Portals.COLOURS.size():
		var dot := _button(dots, "", func() -> void:
			_world.portals.paint(cell, i)
			refresh())
		dot.custom_minimum_size = Vector2(18, 16)
		dot.draw.connect(_draw_dot.bind(dot, i))
		_dots.append(dot)

	box.add_child(CraftMenu.text(TITLE_COLOR, "Where to?"))
	_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_why.custom_minimum_size.x = WIDE
	box.add_child(_why)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.add_child(_list)
	_list.add_theme_constant_override("separation", 2)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_scroll)
	var hint := CraftMenu.text(HINT_COLOR, "%s Close" % Keybinds.name_of("inventory"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)


func _button(into: Control, text: String, action: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(action)
	into.add_child(made)
	return made


func open(at: Vector2i) -> void:
	cell = at
	set_open(true)


func set_open(value: bool) -> void:
	if value == is_open:
		return
	is_open = value
	_root.visible = value
	if value:
		_name.text = GameState.portals[cell]["name"]
		_scroll.scroll_vertical = 0
		refresh()
	else:
		_name.release_focus()
	toggled.emit(value)


func refresh() -> void:
	if not is_open:
		return
	_picture.region = Rect2(Vector2(0, Portals.row(cell)) * Portals.FRAME, Portals.FRAME)
	for dot in _dots:
		dot.queue_redraw()
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	var others := Portals.others(cell)
	var why: String = _world.portals.why_not()
	if others.is_empty():
		why = "This is your only portal, so it sleeps. Build another one somewhere else, and you can go from one to the other."
	_why.text = why
	_why.visible = why != ""
	for to in others:
		var row := _button(_list, "", func() -> void:
			set_open(false)
			_world.portals.go(to))
		row.custom_minimum_size = ROW
		row.disabled = why != ""
		row.draw.connect(_draw_row.bind(row, to))
	_scroll.visible = not others.is_empty()
	_scroll.custom_minimum_size.y = mini(others.size(), SHOWN) * (ROW.y + 2) - 2


func _draw_dot(dot: Button, colour: int) -> void:
	_swirl(dot, dot.size / 2.0, colour)
	if int(GameState.portals.get(cell, {"colour": -1})["colour"]) == colour:
		dot.draw_rect(Rect2(Vector2(1, 1), dot.size - Vector2(2, 2)), TITLE_COLOR, false, 1.0)


func _draw_row(row: Button, to: Vector2i) -> void:
	if not GameState.portals.has(to):
		return
	var one: Dictionary = GameState.portals[to]
	var font := row.get_theme_font("font")
	_swirl(row, Vector2(14, 12), one["colour"])
	row.draw_string(font, Vector2(27, 10), one["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, TITLE_COLOR)
	row.draw_string(font, Vector2(27, 20), Portals.where(to, cell), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, HINT_COLOR)


## A small portal from the front: rows of whole pixels, so it stays sharp.
static func _swirl(on: CanvasItem, at: Vector2, colour: int) -> void:
	var colours: Array = Portals.COLOURS[colour]
	var corner := at.floor() - Vector2(5, 5)
	var rows := ["...###...", ".#######.", ".#######.", "#########", "#########", "#########", ".#######.", ".#######.", "...###..."]
	var light := [Vector2(4, 1), Vector2(5, 1), Vector2(6, 2), Vector2(2, 3), Vector2(2, 4), Vector2(3, 5), Vector2(4, 4), Vector2(6, 6), Vector2(5, 7), Vector2(7, 5)]
	for y in rows.size():
		var line: String = rows[y]
		var wide := line.count("#")
		on.draw_rect(Rect2(corner + Vector2(line.find("#") - 1, y - 1), Vector2(wide + 2, 3)), colours[0])
	for y in rows.size():
		var line: String = rows[y]
		on.draw_rect(Rect2(corner + Vector2(line.find("#"), y), Vector2(line.count("#"), 1)), colours[1])
	for dot: Vector2 in light:
		on.draw_rect(Rect2(corner + dot, Vector2.ONE), colours[2])


func _process(_delta: float) -> void:
	if is_open and (_world.is_over() or not GameState.portals.has(cell)):
		set_open(false)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		set_open(false)
	elif not (event.is_action_pressed("craft") or event.is_action_pressed("map")):
		return
	get_viewport().set_input_as_handled()
