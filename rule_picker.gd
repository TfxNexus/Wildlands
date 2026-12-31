class_name RulePicker
extends PanelContainer
## The little window in a chest on your land: what is this chest for? (3.0, D-140) For the chest
## alone or for all of them in the room at once.

signal chosen

var _world: Node2D
var _cell := Vector2i.ZERO
var _all := false              # every chest of the room
var _buttons := {}             # kind -> Button
var _room_button := Button.new()
var _hint := CraftMenu.text(Color("cfc4e0"))


func _init(world: Node2D) -> void:
	_world = world
	visible = false
	add_theme_stylebox_override("panel", Hud.panel_style(5))


func _ready() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	add_child(box)
	box.add_child(CraftMenu.text(Color("ffe9a8"), "What do settlers put into this chest?"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 1)
	box.add_child(grid)
	for kind: Dictionary in StoreRules.kinds():
		var made := Button.new()
		made.text = kind["name"]
		made.icon = Icons.texture(kind["icon"])
		made.alignment = HORIZONTAL_ALIGNMENT_LEFT
		made.toggle_mode = true
		made.focus_mode = Control.FOCUS_NONE
		made.custom_minimum_size = Vector2(112, 18)
		made.pressed.connect(_choose.bind(kind["id"]))
		made.mouse_entered.connect(func() -> void: _hint.text = kind["how"])
		grid.add_child(made)
		_buttons[kind["id"]] = made
	_hint.custom_minimum_size = Vector2(226, 20)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	box.add_child(_hint)
	_room_button.focus_mode = Control.FOCUS_NONE
	_room_button.pressed.connect(func() -> void:
		_all = not _all
		_show())
	box.add_child(_room_button)


func open(cell: Vector2i) -> void:
	_cell = cell
	_all = false
	_show()
	visible = true
	reset_size()
	position = ((get_parent_control().size - size) / 2.0).round()


func _show() -> void:
	var together: Array = _world.settlers.zone(_cell)
	var now := StoreRules.rule(_cell)
	for id: String in _buttons:
		(_buttons[id] as Button).set_pressed_no_signal(id == now)
	_hint.text = StoreRules.kind(now)["how"]
	_room_button.visible = together.size() > 1
	var where := "in this room" if not _world.building.room(_cell).is_empty() else "beside it"
	_room_button.icon = SlotTools.picture("ticked" if _all else "box")
	_room_button.text = "Also the %d other%s %s" % [together.size() - 1, "" if together.size() == 2 else "s", where]


func _choose(id: String) -> void:
	for cell: Vector2i in _world.settlers.zone(_cell) if _all else [_cell]:
		StoreRules.set_rule(cell, id)
	visible = false
	chosen.emit()
