extends Control
## First screen: New Game / Continue / Settings / Quit.

const GAME_SCENE := "res://main.tscn"

var _menu := MenuList.new()
var _continue: Button
var _message := Label.new()
var _settings := SettingsPanel.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Hud.make_theme()
	var background := TextureRect.new()
	background.texture = load("res://assets/art/pack/title_bg.png")
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var panel := PanelContainer.new()
	var style := StyleBoxTexture.new()
	style.texture = load("res://assets/art/ui_panel.png")
	style.set_texture_margin_all(6)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	panel.add_child(box)
	var title := Label.new()
	title.text = "WILDLANDS"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("ffe9a8"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(_menu)
	_menu.add_option("New Game", _on_new_game)
	_continue = _menu.add_option("Continue", _on_continue)
	_menu.add_option("Settings", _show_settings.bind(true))
	_menu.add_option("Quit", func() -> void: get_tree().quit())
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_message)
	box.add_child(_settings)
	_settings.visible = false
	_settings.closed.connect(_show_settings.bind(false))
	var version := Label.new()
	version.text = "v" + String(ProjectSettings.get_setting("application/config/version", ""))
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(version)
	GameSettings.load_once()
	GameSettings.apply_display()
	var error: String = SaveSystem.read()["error"]
	if error != "":
		_continue.disabled = true
		_continue.focus_mode = Control.FOCUS_NONE
		if SaveSystem.has_save():
			_message.text = error
	_menu.focus_first()
	var audio := GameAudio.new()
	add_child(audio)
	audio.play_music("day")


func _show_settings(value: bool) -> void:
	_settings.visible = value
	_menu.visible = not value
	_message.visible = not value
	(_settings if value else _menu).focus_first()


func _unhandled_input(event: InputEvent) -> void:
	if _settings.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_show_settings(false)


func _on_new_game() -> void:
	GameState.new_run()
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_continue() -> void:
	var error := GameState.load_game()
	if error != "":
		_message.text = error
		return
	get_tree().change_scene_to_file(GAME_SCENE)
