class_name SettingRow
extends PanelContainer
## One line in the settings: picture, name, and a slider with a number you can type in, a switch,
## or a choice with arrows. Left and right change it, whatever it is.

signal changed(named: String)

const LABEL_WIDTH := 118
const SLIDER_WIDTH := 104
const VALUE_WIDTH := 42

var named: String
var _choices: Array = []     # words to pick from; empty for a slider or a switch
var _is_switch := false
var _name := Label.new()
var _slider: HSlider
var _number: LineEdit
var _value: Button           # the word of a choice, or On and Off
var _empty := StyleBoxEmpty.new()


## `rule` is [name in GameSettings, words on the line, choices].
func _init(rule: Array) -> void:
	named = rule[0]
	_choices = rule[2] if rule.size() > 2 else []
	_is_switch = _choices.is_empty() and GameSettings.SAVED[named].size() == 2
	focus_mode = Control.FOCUS_ALL
	for side in ["left", "right"]:
		_empty.set("content_margin_" + side, 3.0)
	for side in ["top", "bottom"]:
		_empty.set("content_margin_" + side, 1.0)
	add_theme_stylebox_override("panel", _empty)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	line.custom_minimum_size.y = 14
	add_child(line)
	var picture := TextureRect.new()
	picture.texture = MenuIcons.picture(named)
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	line.add_child(picture)
	_name.text = rule[1]
	_name.custom_minimum_size.x = LABEL_WIDTH
	line.add_child(_name)
	if _is_switch or not _choices.is_empty():
		_build_choice(line)
	else:
		_build_slider(line)
	focus_entered.connect(_light.bind(true))
	focus_exited.connect(_light.bind(false))
	mouse_entered.connect(func() -> void:
		if not _typing():
			grab_focus())
	refresh()


func _light(on: bool) -> void:
	add_theme_stylebox_override("panel", UiStyle.box("row", 3, 1) if on else _empty)
	_name.modulate = Color("ffd95c") if on else Color.WHITE


func _build_slider(line: HBoxContainer) -> void:
	var rule: Array = GameSettings.SAVED[named]
	_slider = HSlider.new()
	_slider.min_value = rule[2]
	_slider.max_value = rule[3]
	_slider.step = 1
	_slider.custom_minimum_size = Vector2(SLIDER_WIDTH, 12)
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.focus_mode = Control.FOCUS_NONE
	_slider.scrollable = false
	_slider.value_changed.connect(func(value: float) -> void: put(int(value)))
	line.add_child(_slider)
	_number = LineEdit.new()
	_number.custom_minimum_size.x = VALUE_WIDTH
	_number.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_number.focus_mode = Control.FOCUS_CLICK
	_number.max_length = 4
	_number.context_menu_enabled = false
	_number.tooltip_text = "Click to type a number"
	for state in ["normal", "focus"]:
		_number.add_theme_stylebox_override(state, UiStyle.box("field" if state == "normal" else "focus", 2, 1))
	_number.focus_entered.connect(func() -> void:
		_number.text = str(GameSettings.read(named))
		_number.select_all.call_deferred())
	_number.text_submitted.connect(func(_text: String) -> void: grab_focus())
	_number.focus_exited.connect(_typed)
	_number.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):  # Esc leaves the number as it was
			_number.accept_event()
			_number.text = ""
			grab_focus())
	line.add_child(_number)


func _build_choice(line: HBoxContainer) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(box)
	if not _is_switch:
		box.add_child(_arrow("<", -1))
	_value = Button.new()
	_value.focus_mode = Control.FOCUS_NONE
	_value.custom_minimum_size.x = SLIDER_WIDTH + VALUE_WIDTH + 4 - (0 if _is_switch else 32)
	_value.pressed.connect(step.bind(1, true))
	box.add_child(_value)
	if not _is_switch:
		box.add_child(_arrow(">", 1))


func _arrow(text: String, way: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.x = 15
	button.pressed.connect(step.bind(way, true))
	return button


func _typing() -> bool:
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return focused is LineEdit


func _typed() -> void:
	var text := _number.text.replace("%", "").strip_edges()
	if text.is_valid_float():
		put(roundi(text.to_float()))
	refresh()


func is_slider() -> bool:
	return _slider != null


## One further. `round_again`: after the last comes the first.
func step(way: int, round_again: bool = false) -> void:
	if _slider != null:
		put(int(GameSettings.read(named)) + way)
	elif _is_switch:
		put(not GameSettings.read(named))
	else:
		var to: int = GameSettings.read(named) + way
		put(posmod(to, _choices.size()) if round_again else clampi(to, 0, _choices.size() - 1))


func put(value: Variant) -> void:
	var before: Variant = GameSettings.read(named)
	GameSettings.change(named, value)
	refresh()
	if GameSettings.read(named) != before:
		changed.emit(named)


func refresh() -> void:
	var value: Variant = GameSettings.read(named)
	if _slider != null:
		_slider.set_value_no_signal(value)
		if not _number.has_focus():
			_number.text = shown()
	elif _value != null:
		_value.text = shown()
		_value.add_theme_color_override("font_color", Color("9af07a") if _is_switch and value else Color("cfc4e0") if _is_switch else Color("fff2b0"))


func shown() -> String:
	var value: Variant = GameSettings.read(named)
	if _is_switch:
		return "On" if value else "Off"
	if not _choices.is_empty():
		return _choices[value]
	if named == "max_fps":
		return "None" if value >= GameSettings.NO_LIMIT else str(value)
	return "%d%%" % value
