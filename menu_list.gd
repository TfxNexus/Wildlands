class_name MenuList
extends VBoxContainer
## A column of buttons for menus. Mouse, arrows + Enter (built in), or W/S + E.


func add_option(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(110, 0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.text = text
	button.pressed.connect(action)
	add_child(button)
	return button


func focus_first() -> void:
	for button: Button in get_children():
		if not button.disabled:
			button.grab_focus()
			return


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not is_visible_in_tree() or not key.pressed or key.echo:
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	if key.is_action("move_up"):
		get_viewport().set_input_as_handled()
		_step(focused, -1)
	elif key.is_action("move_down"):
		get_viewport().set_input_as_handled()
		_step(focused, 1)
	elif key.is_action("interact") and focused != null and focused.get_parent() == self:
		get_viewport().set_input_as_handled()  # first: the action may change scene
		focused.pressed.emit()


func _step(from: Button, direction: int) -> void:
	if from == null or from.get_parent() != self:
		focus_first()
		return
	var i := from.get_index()
	for n in get_child_count():
		i = posmod(i + direction, get_child_count())
		var button := get_child(i) as Button
		if not button.disabled:
			button.grab_focus()
			return
