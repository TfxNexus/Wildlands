class_name CompanionMenu
extends CanvasLayer
## The page of an animal that comes along (3.4, D-163): its name, what it does, its gear, and
## whether it follows you. Opens with a right click on it. The rules are in companions.gd.

signal toggled(open: bool)

const FRAME := Vector2(84, 78)
const SIDE := 156
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")

var is_open := false
var one := {}

var _world: Node2D
var _root := Control.new()
var _name := LineEdit.new()
var _frame := Control.new()
var _does := CraftMenu.text()
var _main: Button
var _bags: Button
var _stay: Button
var _free: Button
var _why := CraftMenu.text(HINT_COLOR)
var _sure := false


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
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)

	var top := HBoxContainer.new()
	box.add_child(top)
	_name.max_length = 14
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.add_theme_color_override("font_color", TITLE_COLOR)
	_name.tooltip_text = "Click to give it another name"
	_name.text_changed.connect(func(to: String) -> void: _world.companions.rename(one, to))
	_name.text_submitted.connect(func(_to: String) -> void: _name.release_focus())
	top.add_child(_name)
	_button(top, "X", set_open.bind(false))
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 7)
	box.add_child(middle)
	var field := PanelContainer.new()
	field.add_theme_stylebox_override("panel", UiStyle.box("field", 2, 2))
	field.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	middle.add_child(field)
	_frame.custom_minimum_size = FRAME
	_frame.clip_contents = true
	_frame.draw.connect(_draw_it)
	field.add_child(_frame)
	var beside := VBoxContainer.new()
	beside.custom_minimum_size.x = SIDE
	beside.add_theme_constant_override("separation", 3)
	middle.add_child(beside)
	for words: Label in [_does, _why]:
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size.x = SIDE
	beside.add_child(_does)
	_main = _button(beside, "", _do_main)
	_bags = _button(beside, "", func() -> void:
		var of := one
		set_open(false)
		_world.storage_menu.open_hold(of))
	_stay = _button(beside, "", func() -> void:
		_world.companions.set_stays(one, not one["stays"])
		refresh())
	_free = _button(beside, "", _let_go)
	for button: Button in [_main, _bags, _stay, _free]:
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	beside.add_child(_why)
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


func open(of: Dictionary) -> void:
	one = of
	_sure = false
	set_open(true)


func set_open(value: bool) -> void:
	if value == is_open:
		return
	is_open = value
	_root.visible = value
	if value:
		_name.text = one["name"]
		refresh()
	else:
		_name.release_focus()
	toggled.emit(value)


func refresh() -> void:
	if not is_open:
		return
	var kind := Companions.kind(one)
	var gear: Array = kind.get("gear", [])
	_does.text = Companions.does(one)
	_main.visible = not gear.is_empty() and (not one["ready"] or Companions.can_ride(one))
	_why.text = ""
	if _main.visible and not one["ready"]:
		var names := " and ".join(gear.map(func(id: String) -> String: return ItemDefs.display_name(id).to_lower()))
		_main.text = "Put on %s" % names
		_main.icon = Icons.texture(gear[0])
		_main.disabled = not _world.companions.has_gear(one)
		_why.text = "Make it first: crafting, Tools" if _main.disabled else ""
	elif _main.visible:
		_main.text = "Ride (%s)" % Keybinds.name_of("dive")
		_main.icon = Icons.texture("saddle")
		_main.disabled = false
	_bags.visible = Companions.can_load(one)
	if _bags.visible:
		_bags.text = "Open its bags  %d/%d" % [Companions.full_slots(one), one["hold"].size()]
		_bags.icon = Icons.texture("pack_bags")
	_stay.text = "Come along" if one["stays"] else "Wait here"
	_stay.icon = SlotTools.picture("take_all" if one["stays"] else "deposit")
	_free.text = "Sure? Click again" if _sure else "Let it go"
	_free.icon = SlotTools.picture("sort")
	_frame.queue_redraw()


func _do_main() -> void:
	if not one["ready"]:
		_world.companions.equip(one)
		refresh()
		return
	set_open(false)
	_world.companions.get_on(one)


func _let_go() -> void:
	var why: String = _world.companions.why_keep(one)
	if why != "":
		_why.text = why
	elif not _sure:
		_sure = true
		refresh()
	else:
		set_open(false)
		_world.companions.let_go(one)


func _draw_it() -> void:
	_frame.draw_rect(Rect2(Vector2.ZERO, _frame.size), Color("5c8a3c"))
	for i in 18:
		_frame.draw_rect(Rect2(Vector2((i * 37) % 80, (i * 23) % 74), Vector2(2, 1)), Color("78a84c"))
	var sheet: Texture2D = load(Creature.SHEETS % Companions.sheet_of(one))
	var cell := sheet.get_height() / 3
	var at := Vector2((FRAME.x - cell) / 2.0, 64.0 - cell * 0.75).round()
	_frame.draw_rect(Rect2(FRAME.x / 2.0 - 15, 62, 30, 4), Color(0, 0, 0, 0.18))
	_frame.draw_texture_rect_region(sheet, Rect2(at, Vector2(cell, cell)), Rect2(0, cell, cell, cell))


func _process(_delta: float) -> void:
	if is_open and (_world.is_over() or Companions.number_of(one) < 0):
		set_open(false)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		set_open(false)
	elif not (event.is_action_pressed("craft") or event.is_action_pressed("map")):
		return
	get_viewport().set_input_as_handled()
