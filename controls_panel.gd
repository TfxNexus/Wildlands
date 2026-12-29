class_name ControlsPanel
extends CanvasLayer
## Key rebinding, shown over the settings menu. Click an action, then press its new key.

var _root := Control.new()
var _grid := GridContainer.new()
var _note := Label.new()
var _waiting := ""


func _ready() -> void:
	layer = 20
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Hud.make_theme()
	_root.visible = false
	add_child(_root)
	_root.add_child(Backdrop.new())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(8))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_note)
	_grid.columns = 3
	box.add_child(_grid)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	_button(row, "Reset to default", func() -> void:
		Keybinds.reset()
		_refresh(), "reset")
	_button(row, "Back", func() -> void: _root.visible = false, "back")


func open() -> void:
	_waiting = ""
	_root.visible = true
	get_viewport().gui_release_focus()
	_refresh()


func is_open() -> bool:
	return _root.visible


func _button(parent: Control, text: String, action: Callable, icon: String = "") -> void:
	var button := Button.new()
	button.text = text
	if icon != "":
		button.icon = MenuIcons.picture(icon)
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(112, 0)
	button.pressed.connect(action)
	parent.add_child(button)


func _refresh() -> void:
	_note.text = "Click an action to rebind it" if _waiting == "" else "Press a key (Esc cancels)"
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for entry: Array in Keybinds.ACTIONS:
		var action: String = entry[0]
		var key := "..." if action == _waiting else Keybinds.name_of(action)
		_button(_grid, "%s: %s" % [entry[1], key], _wait_for.bind(action))


func _wait_for(action: String) -> void:
	_waiting = action
	_refresh.call_deferred()


## Takes every key while open, so the menu underneath doesn't react.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not _root.visible or key == null:
		return
	get_viewport().set_input_as_handled()
	if not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_ESCAPE:
		if _waiting == "":
			_root.visible = false
		_waiting = ""
	elif _waiting != "":
		if Keybinds.reserved(key.physical_keycode):
			return
		Keybinds.bind(_waiting, key.physical_keycode)
		_waiting = ""
	_refresh()
