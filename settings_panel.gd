class_name SettingsPanel
extends MenuList
## Volume, fullscreen and screen shake options, used by the title screen and the pause menu.
## Enter/E/click steps a value up (wrapping round); A/D or left/right adjust it.

signal closed

var _music: Button
var _effects: Button
var _fullscreen: Button
var _coordinates: Button
var _view: Button
var _interface: Button
var _lean: Button
var _aim: Button
var _shake_label := Label.new()
var _shake := HSlider.new()
var _controls := ControlsPanel.new()


func _ready() -> void:
	Keybinds.apply()
	add_theme_constant_override("separation", 2)  # the list has to fit 270 pixels
	add_child(_controls, false, Node.INTERNAL_MODE_BACK)
	_music = add_option("", func() -> void: _set_volume("music", (GameSettings.music + 1) % (GameSettings.STEPS + 1)))
	_effects = add_option("", func() -> void: _set_volume("effects", (GameSettings.effects + 1) % (GameSettings.STEPS + 1)))
	_fullscreen = add_option("", _toggle_fullscreen)
	_view = add_option("", func() -> void:
		GameSettings.view = (GameSettings.view + 1) % ViewZoom.NAMES.size()
		_view_changed())
	_interface = add_option("", func() -> void:
		GameSettings.interface_size = (GameSettings.interface_size + 1) % ViewZoom.INTERFACE_NAMES.size()
		_view_changed())
	_lean = add_option("", func() -> void:
		GameSettings.lean = not GameSettings.lean
		_view_changed())
	_aim = add_option("", func() -> void:
		GameSettings.aim_help = (GameSettings.aim_help + 1) % Aim.HELP_NAMES.size()
		GameSettings.save()
		_refresh())
	_coordinates = add_option("", func() -> void:
		GameSettings.coordinates = not GameSettings.coordinates
		GameSettings.save()
		_refresh())
	_add_shake_slider()
	add_option("Controls", _controls.open)
	visibility_changed.connect(_refresh)  # the map screen changes a setting too
	add_option("Back", func() -> void: closed.emit())
	_refresh()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or not is_visible_in_tree():
		return
	var step := 0
	if key.is_action("move_left") or key.physical_keycode == KEY_LEFT:
		step = -1
	elif key.is_action("move_right") or key.physical_keycode == KEY_RIGHT:
		step = 1
	if step == 0:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused == _music:
		_set_volume("music", GameSettings.music + step)
	elif focused == _effects:
		_set_volume("effects", GameSettings.effects + step)
	elif focused == _shake:
		_shake.value += step
	get_viewport().set_input_as_handled()


func _add_shake_slider() -> void:
	_shake_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_shake_label)
	_shake.max_value = GameSettings.STEPS
	_shake.step = 1
	_shake.custom_minimum_size = Vector2(110, 12)
	_shake.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_shake.value_changed.connect(func(value: float) -> void:
		GameSettings.shake = int(value)
		GameSettings.save()
		_refresh())
	# the label lights up so keyboard players can see the slider is selected
	_shake.focus_entered.connect(func() -> void: _shake_label.modulate = Color("ffd23c"))
	_shake.focus_exited.connect(func() -> void: _shake_label.modulate = Color.WHITE)
	add_child(_shake)


func _set_volume(which: String, value: int) -> void:
	value = clampi(value, 0, GameSettings.STEPS)
	if which == "music":
		GameSettings.music = value
	else:
		GameSettings.effects = value
	GameSettings.apply_audio()
	GameSettings.save()
	_refresh()


func _toggle_fullscreen() -> void:
	GameSettings.fullscreen = not GameSettings.fullscreen
	GameSettings.apply_display()
	GameSettings.save()
	_refresh()


func _view_changed() -> void:
	ViewZoom.apply()
	GameSettings.save()
	_refresh()


func _refresh() -> void:
	_view.text = "View %s" % ViewZoom.NAMES[GameSettings.view]
	_interface.text = "Interface %s" % ViewZoom.INTERFACE_NAMES[GameSettings.interface_size]
	_aim.text = "Aim help %s" % Aim.HELP_NAMES[GameSettings.aim_help]
	_lean.text = "Camera lean %s" % ("On" if GameSettings.lean else "Off")
	_music.text = "Music %d%%" % (GameSettings.music * 10)
	_effects.text = "Effects %d%%" % (GameSettings.effects * 10)
	_fullscreen.text = "Fullscreen %s" % ("On" if GameSettings.fullscreen else "Off")
	_shake.set_value_no_signal(GameSettings.shake)
	_shake_label.text = "Screen shake %s" % ("Off" if GameSettings.shake == 0 else "%d%%" % (GameSettings.shake * 10))
	_coordinates.text = "Coordinates %s" % ("On" if GameSettings.coordinates else "Off")
