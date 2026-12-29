extends Control
## First screen: New Game / Continue / Settings / Quit, then three save slots, and for a
## new game the seed and hardcore choice.

const GAME_SCENE := "res://main.tscn"
const SEED_LIMIT := 2147483647

var _menu := MenuList.new()
var _continue: Button
var _message := Label.new()
var _settings := SettingsPanel.new()
var _how := VBoxContainer.new()
var _records := VBoxContainer.new()
var _credits := VBoxContainer.new()
var _tip := Label.new()

const TIPS := ["Hold an axe to fell trees faster.", "A campfire keeps slimes away.", "Dig out a stump and the tree stays gone.", "Sleep in a bed to skip the night.", "Cook meat and fish before eating.",
	"Build a bed to set where you wake.", "A raft carries you across water."]
var _main := VBoxContainer.new()
var _heading: Array[Label] = []  # hidden while the settings need the room
var _backdrop := Backdrop.new()
var _slots := MenuList.new()
var _setup := VBoxContainer.new()
var _setup_menu := MenuList.new()
var _setup_title := Label.new()
var _seed := LineEdit.new()
var _mode: Button
var _person := 0          # which of CharacterArt.people() you play
var _person_button: Button
var _people: Array[TextureButton] = []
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
	_backdrop.visible = false
	add_child(_backdrop)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(8))
	center.add_child(panel)
	panel.add_child(box)
	var title := _label("WILDLANDS")
	title.add_theme_font_override("font", Hud.title_font())
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("ffe9a8"))
	box.add_child(title)
	var words := _label("Gather. Build. Survive. Explore.")
	box.add_child(words)
	_build_main(box)
	box.add_child(_slots)
	_slots.visible = false
	_build_setup(box)
	box.add_child(_settings)
	_settings.visible = false
	_settings.closed.connect(_show_main)
	var version := _label("v" + String(ProjectSettings.get_setting("application/config/version", "")))
	box.add_child(version)
	_heading.assign([title, words, version])
	for page: VBoxContainer in [_how, _records, _credits]:
		page.visible = false
		page.add_theme_constant_override("separation", 4)
		box.add_child(page)
		box.move_child(page, version.get_index())
	_tip.text = "Tip: " + TIPS.pick_random()
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.add_theme_color_override("font_outline_color", Color.BLACK)
	_tip.add_theme_constant_override("outline_size", 2)
	_tip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_tip.offset_top = -13
	add_child(_tip)
	GameSettings.load_once()
	ScreenFilter.watch(get_tree().root)
	ViewZoom.watch(get_tree().root)
	ScreenFilter.apply_settings()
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
	_menu.add_option("New Game", _show_slots.bind(false), "new")
	_continue = _menu.add_option("Continue", _show_slots.bind(true), "open")
	_menu.add_option("How to Play", _show_info.bind(_how), "help")
	_menu.add_option("Records", _show_info.bind(_records), "records")
	_menu.add_option("Settings", _show_settings, "settings")
	_menu.add_option("Credits", _show_info.bind(_credits), "credits")
	_menu.add_option("Quit", func() -> void: get_tree().quit(), "quit")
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
	# one character on each side of the choices
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	_setup.add_child(row)
	for i in CharacterArt.people().size():
		_people.append(_portrait(i))
		row.add_child(_people[i])
	row.add_child(_setup_menu)
	row.move_child(_setup_menu, 1)
	_setup_menu.add_option("Start", _start)
	_person_button = _setup_menu.add_option("", func() -> void: _choose_person((_person + 1) % _people.size()))
	_mode = _setup_menu.add_option("", _toggle_hardcore)
	_creative_button = _setup_menu.add_option("", _toggle_creative)
	_setup_menu.add_option("Back", _show_slots.bind(false))
	_setup.add_child(_mode_note)
	_mode_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## A character standing there, twice their size. Click to play them.
func _portrait(person: int) -> TextureButton:
	var whole := CharacterArt.build(CharacterArt.people()[person]["look"], {})
	var button := TextureButton.new()
	button.texture_normal = ImageTexture.create_from_image(whole.get_region(Rect2i(Player.PORTRAIT)))
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.custom_minimum_size = Player.PORTRAIT.size * 2.0
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_choose_person.bind(person))
	return button


func _choose_person(person: int) -> void:
	_person = person
	_person_button.text = "Play as: %s" % CharacterArt.people()[person]["name"]
	for i in _people.size():
		_people[i].modulate = Color.WHITE if i == person else Color(0.4, 0.4, 0.48)


func _show_page(page: Control) -> void:
	for other: Control in [_main, _slots, _setup, _settings, _how, _records, _credits]:
		other.visible = other == page
	for label in _heading:
		label.visible = page != _settings
	_backdrop.visible = page == _settings
	_tip.visible = page != _how and page != _settings  # tall enough to run into the tip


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


func _info_text(page: Control) -> String:
	var k := func(action: String) -> String: return Keybinds.name_of(action)
	if page == _how:
		return "%s%s%s%s move, %s run\nLeft click or %s: swing\nRight click or %s: use\nHold right click: shield\n1-9 or wheel: hold, %s drop\n%s inventory and close, %s craft\n%s map, %s aim help, %s controls\n\nRock and ore need a pickaxe.\nBreak what you built to get it back.\nAfter a hit you are safe for a moment.\nBuild a bed to set where you wake.\nCraft a raft to cross water.\nRight click the map to mark a place." % [
			k.call("move_up"), k.call("move_left"), k.call("move_down"), k.call("move_right"), k.call("sprint"),
			k.call("attack"), k.call("interact"), k.call("drop"), k.call("inventory"), k.call("craft"), k.call("map"),
			k.call("smart_aim"), k.call("help")]
	if page == _records:
		var all := Totals.all()
		var lines := PackedStringArray()
		for row: Array in [["best_day", "Longest survival (day)"], ["trees", "Trees felled"], ["rocks", "Rocks mined"],
				["plants", "Plants picked"], ["animals", "Animals hunted"], ["crafted", "Things crafted"], ["meals", "Meals eaten"]]:
			lines.append("%s: %d" % [row[1], int(all.get(row[0], 0))])
		lines.append("Time played: %d min" % int(float(all.get("seconds", 0)) / 60.0))
		return "\n".join(lines)
	return "Wildlands by TfxNexus\n\nFont: Press Start 2P (OFL)\nArt: original, CraftPix packs and\nPixel Crawler by Anokolisa\nSound and music: original\nMade with Godot Engine"


func _show_info(page: VBoxContainer) -> void:
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	page.add_child(_label(_info_text(page)))
	var menu := MenuList.new()
	page.add_child(menu)
	menu.add_option("Back", _show_main)
	_show_page(page)
	menu.focus_first()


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
	_choose_person(_person)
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
		_mode_note.text = "Press %s in game for tools." % Keybinds.name_of("creative")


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
	GameState.setup_look = CharacterArt.people()[_person]["look"].duplicate()
	get_tree().change_scene_to_file(GAME_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if not (event.is_action_pressed("ui_cancel") or event.is_action_pressed("inventory")) or _main.visible:
		return
	get_viewport().set_input_as_handled()
	if _setup.visible:
		_show_slots(false)
	else:
		_show_main()
