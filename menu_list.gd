class_name MenuList
extends VBoxContainer
## A column of buttons (and sliders) for menus. Mouse, arrows + Enter (built in), or W/S + E.


func add_option(text: String, action: Callable, icon: String = "") -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(126, 0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.text = text
	if icon != "":
		button.icon = MenuIcons.picture(icon)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(action)
	add_child(button)
	return button


func focus_first() -> void:
	for child: Node in get_children():
		if _can_focus(child):
			(child as Control).grab_focus()
			return


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not is_visible_in_tree() or not key.pressed or key.echo:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if key.is_action("move_up"):
		get_viewport().set_input_as_handled()
		_step(focused, -1)
	elif key.is_action("move_down"):
		get_viewport().set_input_as_handled()
		_step(focused, 1)
	elif key.is_action("interact") and focused is Button and focused.get_parent() == self:
		get_viewport().set_input_as_handled()  # first: the action may change scene
		(focused as Button).pressed.emit()


func _step(from: Control, direction: int) -> void:
	if from == null or from.get_parent() != self:
		focus_first()
		return
	var i := from.get_index()
	for n in get_child_count():
		i = posmod(i + direction, get_child_count())
		if _can_focus(get_child(i)):
			(get_child(i) as Control).grab_focus()
			return


## Labels and disabled buttons are skipped.
func _can_focus(node: Node) -> bool:
	var control := node as Control
	return control != null and control.focus_mode != Control.FOCUS_NONE \
		and not (control is Button and (control as Button).disabled)
