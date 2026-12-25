class_name BagMenu
extends CanvasLayer
## The inventory screen (I). Click a stack then a slot to move it, right click to split,
## shift click to jump between the hotbar and the bag. UI only.

signal toggled(open: bool)

var is_open := false

var _world: Node2D
var _root := Control.new()
var _buttons: Array[Button] = []
var _from := -1
var _amount := 0
var _info := Label.new()


func _init(world: Node2D) -> void:
	_world = world


func _ready() -> void:
	layer = 11
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Hud.make_theme()
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	center.add_child(box)
	var title := Label.new()
	title.text = "INVENTORY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_buttons.resize(Inventory.SIZE)
	box.add_child(_grid(Inventory.HOTBAR, Inventory.SIZE))  # the bag above
	box.add_child(_grid(0, Inventory.HOTBAR))               # the hotbar below
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_info)
	_world.inventory.changed.connect(refresh)


func _grid(from: int, to: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = Inventory.HOTBAR
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	for i in range(from, to):
		var button := Hud.make_slot()
		button.gui_input.connect(_on_slot_input.bind(i))
		grid.add_child(button)
		_buttons[i] = button
	return grid


func set_open(value: bool) -> void:
	if value == is_open or (value and (_world.is_over() or _world.player.locked)):
		return
	is_open = value
	_root.visible = value
	_from = -1
	refresh()
	toggled.emit(value)


func refresh() -> void:
	if not is_open:
		return
	for i in Inventory.SIZE:
		Hud.fill_slot(_buttons[i], _world.inventory.slots[i])
		_buttons[i].modulate = Color(1.3, 1.25, 0.7) if i == _from else Color.WHITE
	_info.text = "Click to move. Right click splits. I closes"
	if _from >= 0 and _world.inventory.slots[_from] != null:
		_info.text = "Moving %d %s" % [_amount, ItemDefs.display_name(_world.inventory.slots[_from][0])]


## One click on a slot: pick a stack up, or put it down.
func click(index: int, right: bool = false, shift: bool = false) -> void:
	var inventory: Inventory = _world.inventory
	if shift:
		_from = -1
		inventory.quick_move(index)
	elif _from < 0:
		if inventory.slots[index] != null:
			_from = index
			_amount = ceili(inventory.slots[index][1] / 2.0) if right else int(inventory.slots[index][1])
	else:
		var from := _from
		if right and index != from:  # put down one at a time
			inventory.move(from, index, 1)
			_amount -= 1
			if _amount <= 0 or inventory.slots[from] == null:
				_from = -1
		else:
			_from = -1
			inventory.move(from, index, _amount)
	refresh()


func _on_slot_input(event: InputEvent, index: int) -> void:
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		click(index, mouse.button_index == MOUSE_BUTTON_RIGHT, mouse.shift_pressed)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_I:
		set_open(not is_open)
	elif is_open and event.is_action_pressed("ui_cancel"):
		set_open(false)
	else:
		return
	get_viewport().set_input_as_handled()
