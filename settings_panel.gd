class_name SettingsPanel
extends MenuList
## The settings, used by the title screen and the pause menu: tabs, and one row per setting
## (setting_row.gd). Up and down pick a row, left and right change it, numbers can be typed.

signal closed

const SAVE_AFTER := 0.4  # seconds after the last change
const ROWS := 7          # the most on one page: every page is this tall
const ROW_HEIGHT := 19
## tab: rows of [name in GameSettings, words, choices]
const PAGES := {
	"Sound": [["master", "Everything"], ["music", "Music"], ["effects", "Effects"], ["mute_away", "Silent when away"]],
	"Screen": [["fullscreen", "Full screen"], ["vsync", "VSync"], ["max_fps", "Frame rate limit"],
		["view", "World zoom", ViewZoom.NAMES], ["interface_size", "Interface size", ViewZoom.INTERFACE_NAMES],
		["backdrop", "Behind menus", GameSettings.BACKDROPS], ["show_fps", "Show frame rate"], ["sway", "Plants sway"]],
	"Colour": [["brightness", "Brightness"], ["contrast", "Contrast"], ["saturation", "Colour strength"],
		["colour_mode", "Colourblind mode", GameSettings.COLOUR_MODES], ["colour_help", "Colourblind help"],
		["flashes", "Fewer flashes"]],
	"Play": [["aim_help", "Aim help", Aim.HELP_NAMES], ["run_toggle", "Press once to run"], ["pause_away", "Pause when away"],
		["lean", "Camera leans"], ["shake", "Screen shake"]],
	"World": [["break_walls", "Slimes break wood"], ["food_spoils", "Food goes bad"], ["raids", "Raids on your town", GameSettings.RAIDS],
		["seasons", "Four seasons"], ["events", "World events"]],
	"HUD": [["minimap", "Corner map"], ["places", "Found places on maps"], ["coordinates", "Coordinates"], ["hint", "Controls hint"],
		["vignette", "Dark screen edge"]],
}

var _page := "Sound"
var _tabs := {}               # name -> Button
var _rows: Array[SettingRow] = []
var _filler := Control.new()
var _controls := ControlsPanel.new()
var _unsaved := -1.0          # seconds until it is written; below 0: nothing to write
var _repeat := 0              # how long an arrow key is held


func _ready() -> void:
	Keybinds.apply()
	add_theme_constant_override("separation", 1)  # the list has to fit 270 pixels
	add_child(_controls, false, Node.INTERNAL_MODE_BACK)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 2)
	for named: String in PAGES:
		var tab := Button.new()
		tab.text = named
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size.x = 56
		tab.pressed.connect(show_page.bind(named))
		bar.add_child(tab)
		_tabs[named] = tab
	add_child(bar)
	add_child(_filler)
	for entry: Array in [["Keys", "controls", _controls.open], ["Reset this page", "reset", _reset_page],
			["Back", "back", func() -> void: closed.emit()]]:
		add_option(entry[0], entry[2], entry[1])
	visibility_changed.connect(func() -> void:
		save_now()
		_refresh())  # keys and the map screen change settings too
	show_page(_page)


func _exit_tree() -> void:
	save_now()


func show_page(named: String) -> void:
	_page = named
	for tab: String in _tabs:
		var on := tab == named
		UiStyle.dress(_tabs[tab], "button_down" if on else "button", "button_down" if on else "button_lit", "button_down", 4, 2)
		(_tabs[tab] as Button).add_theme_color_override("font_color", Color("ffd95c") if on else Color("cfc4e0"))
	for row in _rows:
		remove_child(row)
		row.queue_free()
	_rows.clear()
	for rule: Array in PAGES[named]:
		var row := SettingRow.new(rule)
		row.custom_minimum_size.y = ROW_HEIGHT
		row.changed.connect(_on_changed)
		add_child(row)
		_rows.append(row)
		move_child(row, _filler.get_index())
	var missing := ROWS - _rows.size()
	_filler.custom_minimum_size.y = missing * (ROW_HEIGHT + 1)
	_filler.visible = missing > 0
	if is_visible_in_tree():
		_rows[0].grab_focus()


func row_of(named: String) -> SettingRow:
	for row in _rows:
		if row.named == named:
			return row
	return null


func _on_changed(_named: String) -> void:
	ScreenFilter.apply_settings()
	_unsaved = SAVE_AFTER
	for found in get_tree().get_nodes_in_group("backdrop"):
		(found as Backdrop).refresh()


func _process(delta: float) -> void:
	if _unsaved > 0.0:
		_unsaved -= delta
		if _unsaved <= 0.0:
			save_now()


func save_now() -> void:
	if _unsaved >= 0.0:
		GameSettings.save()
	_unsaved = -1.0


func _reset_page() -> void:
	for row in _rows:
		row.put(GameSettings.SAVED[row.named][1])


func _refresh() -> void:
	for row in _rows:
		row.refresh()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not is_visible_in_tree() or _controls.is_open():
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit:
		return  # typing a number
	var way := 0
	if key.is_action("move_left") or key.physical_keycode == KEY_LEFT:
		way = -1
	elif key.is_action("move_right") or key.physical_keycode == KEY_RIGHT:
		way = 1
	var press := key.is_action("ui_accept") or key.is_action("interact")
	var row := focused as SettingRow
	if key.physical_keycode == KEY_TAB:
		if key.pressed and not key.echo:
			var names := PAGES.keys()
			show_page(names[posmod(names.find(_page) + (-1 if key.shift_pressed else 1), names.size())])
	elif way != 0:
		_repeat = _repeat + 1 if key.pressed and key.echo else 0
		if row != null and key.pressed and (not key.echo or row.is_slider()):
			# held down it goes faster
			row.step(way * (10 if key.shift_pressed else 1 + mini(_repeat / 12, 4)))
	elif press and row != null:
		if key.pressed and not key.echo and not row.is_slider():
			row.step(1, true)
	else:
		return
	get_viewport().set_input_as_handled()
