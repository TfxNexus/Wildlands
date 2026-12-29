class_name PauseMenu
extends CanvasLayer
## Esc menu: Resume / Save / Settings / Quit to title. Freezes the game while open.
## UI only: the world does the saving and the scene change.

signal save_requested
signal quit_requested
signal creative_requested

## Set to false (e.g. when the player is dead) to stop the menu from opening.
var enabled := true
var is_open := false

var _root := Control.new()
var _menu := MenuList.new()
var _status := Label.new()
var _title := Label.new()
var _creative: Button
var _settings := SettingsPanel.new()


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps working while the tree is paused
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Hud.make_theme()
	_root.visible = false
	add_child(_root)
	_root.add_child(Backdrop.new())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(8))
	center.add_child(panel)
	panel.add_child(box)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_override("font", Hud.title_font())
	_title.add_theme_color_override("font_color", Color("ffe9a8"))
	box.add_child(_title)
	box.add_child(_menu)
	_menu.add_option("Resume", set_open.bind(false), "resume")
	_menu.add_option("Save", func() -> void: save_requested.emit(), "save")
	_creative = _menu.add_option("", func() -> void: creative_requested.emit(), "creative")
	_menu.add_option("Settings", _show_settings.bind(true), "settings")
	_menu.add_option("Quit to title", func() -> void: quit_requested.emit(), "quit")
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status)
	box.add_child(_settings)
	_settings.visible = false
	_settings.closed.connect(_show_settings.bind(false))


func set_open(value: bool) -> void:
	if value == is_open or (value and not enabled):
		return
	is_open = value
	_root.visible = value
	get_tree().paused = value
	_show_settings(false)
	if value:
		_status.text = "Unsaved progress is lost on quit"
		_menu.focus_first()


func _show_settings(value: bool) -> void:
	_settings.visible = value
	_title.text = "SETTINGS" if value else "PAUSED"
	_menu.visible = not value
	_status.visible = not value
	if is_open:
		(_settings if value else _menu).focus_first()


## Another window came to the front.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and GameSettings.pause_away and is_inside_tree() and not get_tree().paused:
		set_open(true)


func show_creative(on: bool, allowed: bool) -> void:
	_creative.text = "Creative: %s" % ("On" if on else "Off")
	_creative.disabled = not allowed
	_creative.focus_mode = Control.FOCUS_ALL if allowed else Control.FOCUS_NONE


func show_status(text: String) -> void:
	_status.text = text


func _unhandled_input(event: InputEvent) -> void:
	if (event.is_action_pressed("ui_cancel") and (is_open or enabled)) \
			or (event.is_action_pressed("inventory") and is_open):
		get_viewport().set_input_as_handled()
		if _settings.visible:
			_show_settings(false)
		else:
			set_open(not is_open)
