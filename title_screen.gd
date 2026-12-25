extends Control
## First screen: New Game / Continue / Settings / Quit, then three save slots, and for a
## new game the seed and hardcore choice.

const GAME_SCENE := "res://main.tscn"
const SEED_LIMIT := 2147483647

var _menu := MenuList.new()
var _continue: Button
var _message := Label.new()
var _settings := SettingsPanel.new()
var _main := VBoxContainer.new()
var _slots := MenuList.new()
var _setup := VBoxContainer.new()
var _setup_menu := MenuList.new()
var _setup_title := Label.new()
var _seed := LineEdit.new()
var _mode: Button
var _mode_note := Label.new()
var _loading := false     # the slot list is for Continue rather than New Game
var _replace := 0         # slot waiting for a second press before it is overwritten
var _slot := 1
var _hardcore := false
var _creative := false
var _creative_button: Button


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
	var title := _label("WILDLANDS")
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("ffe9a8"))
	box.add_child(title)
	_build_main(box)
	box.add_child(_slots)
	_slots.visible = false
	_build_setup(box)
	box.add_child(_settings)
	_settings.visible = false
	_settings.closed.connect(_show_main)
	var version := _label("v" + String(ProjectSettings.get_setting("application/config/version", "")))
	box.add_child(version)
	GameSettings.load_once()
	GameSettings.apply_display()
	_show_main()
	var audio := GameAudio.new()
	add_child(audio)
	audio.play_music("day")


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _build_main(box: VBoxContainer) -> void:
	_main.add_theme_constant_override("separation", 6)
	box.add_child(_main)
	_main.add_child(_menu)
	_menu.add_option("New Game", _show_slots.bind(false))
	_continue = _menu.add_option("Continue", _show_slots.bind(true))
	_menu.add_option("Settings", _show_settings)
	_menu.add_option("Quit", func() -> void: get_tree().quit())
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_main.add_child(_message)


func _build_setup(box: VBoxContainer) -> void:
	_setup.add_theme_constant_override("separation", 6)
	_setup.visible = false
	box.add_child(_setup)
	_setup_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_setup.add_child(_setup_title)
	_seed.placeholder_text = "Seed: random"
	_seed.max_length = 20
	_seed.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seed.custom_minimum_size = Vector2(176, 0)
	_seed.text_submitted.connect(func(_text: String) -> void: _setup_menu.focus_first())
	_setup.add_child(_seed)
	_setup.add_child(_setup_menu)
	_setup_menu.add_option("Start", _start)
	_mode = _setup_menu.add_option("", _toggle_hardcore)
	_creative_button = _setup_menu.add_option("", _toggle_creative)
	_setup_menu.add_option("Back", _show_slots.bind(false))
	_setup.add_child(_mode_note)
	_mode_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _show_page(page: Control) -> void:
	for other: Control in [_main, _slots, _setup, _settings]:
		other.visible = other == page


func _show_main() -> void:
	_show_page(_main)
	var any := false
	var problem := ""
	for slot in range(1, SaveSystem.SLOTS + 1):
		var info := SaveSystem.describe(slot)
		if info["used"] and info["error"] == "":
			any = true
		elif info["used"]:
			problem = info["error"]
	_continue.disabled = not any
	_continue.focus_mode = Control.FOCUS_ALL if any else Control.FOCUS_NONE
	_message.text = problem if not any else ""
	_menu.focus_first()


func _show_settings() -> void:
	_show_page(_settings)
	_settings.focus_first()


## One line per slot. `loading`: only slots with a readable save can be chosen.
func _show_slots(loading: bool) -> void:
	_loading = loading
	_replace = 0
	_show_page(_slots)
	for child in _slots.get_children():
		_slots.remove_child(child)
		child.queue_free()
	for slot in range(1, SaveSystem.SLOTS + 1):
		var info := SaveSystem.describe(slot)
		var button := _slots.add_option("%d: %s" % [slot, slot_text(info)], _choose_slot.bind(slot))
		if loading and (not info["used"] or info["error"] != ""):
			button.disabled = true
			button.focus_mode = Control.FOCUS_NONE
	_slots.add_option("Back", _show_main)
	_slots.focus_first()


static func slot_text(info: Dictionary) -> String:
	if not info["used"]:
		return "Empty"
	if info["error"] != "":
		return "Damaged"
	var tag := " HC" if info["hardcore"] else (" CR" if info.get("creative", false) else "")
	return "Isle %d Day %d%s" % [info["island"], info["day"], tag]


func _choose_slot(slot: int) -> void:
	if _loading:
		SaveSystem.use_slot(slot)
		var error := GameState.load_game()
		if error != "":
			_show_main()
			_message.text = error
			return
		get_tree().change_scene_to_file(GAME_SCENE)
		return
	if SaveSystem.describe(slot)["used"] and _replace != slot:
		_replace = slot
		(_slots.get_child(slot - 1) as Button).text = "Replace %d? Again" % slot
		return
	_slot = slot
	_hardcore = false
	_creative = false
	_seed.text = ""
	_setup_title.text = "New game, slot %d" % slot
	_refresh_mode()
	_show_page(_setup)
	_setup_menu.focus_first()


func _toggle_hardcore() -> void:
	_hardcore = not _hardcore
	_creative = false
	_refresh_mode()


func _toggle_creative() -> void:
	_creative = not _creative
	_hardcore = false
	_refresh_mode()


func _refresh_mode() -> void:
	_mode.text = "Hardcore: %s" % ("On" if _hardcore else "Off")
	_creative_button.text = "Creative: %s" % ("On" if _creative else "Off")
	_mode_note.text = "One life. Saves itself." if _hardcore else "Save from the Esc menu."
	if _creative:
		_mode_note.text = "Press B in game for tools."


## "" is 0 (random). Numbers are used as they are; words are turned into a number.
static func parse_seed(text: String) -> int:
	var typed := text.strip_edges()
	if typed == "":
		return 0
	if typed.length() <= 11 and typed.is_valid_int() and absi(typed.to_int()) <= SEED_LIMIT and typed.to_int() != 0:
		return typed.to_int()
	return maxi(1, typed.hash())


func _start() -> void:
	SaveSystem.use_slot(_slot)
	GameState.new_run()
	GameState.setup_seed = parse_seed(_seed.text)
	GameState.setup_hardcore = _hardcore
	GameState.setup_creative = _creative
	get_tree().change_scene_to_file(GAME_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or _main.visible:
		return
	get_viewport().set_input_as_handled()
	if _setup.visible:
		_show_slots(false)
	else:
		_show_main()
