extends Control
## First screen: New Game / Continue / Quit.

const GAME_SCENE := "res://main.tscn"
const BACKGROUND := Color("215590")

var _menu := MenuList.new()
var _continue: Button
var _message := Label.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Hud.make_theme()
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)
	var title := Label.new()
	title.text = "WILDLANDS"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("ffe9a8"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(_menu)
	_menu.add_option("New Game", _on_new_game)
	_continue = _menu.add_option("Continue", _on_continue)
	_menu.add_option("Quit", func() -> void: get_tree().quit())
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_message)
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


func _on_new_game() -> void:
	GameState.new_run()
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_continue() -> void:
	var error := GameState.load_game()
	if error != "":
		_message.text = error
		return
	get_tree().change_scene_to_file(GAME_SCENE)
