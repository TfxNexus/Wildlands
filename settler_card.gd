class_name SettlerCard
extends VBoxContainer
## What a settler has and does (3.0, D-139): how they feel, their three needs and
## one wish, what is wrong, and a button for each job. On the page of a settlement and when you talk to them. The rules are in settlers.gd.

const GOOD := Color("9fe08a")
const BAD := Color("ffb27a")
const HINT_COLOR := Color("cfc4e0")
const COLUMNS := 4

var key := Vector2i.ZERO

var _world: Node2D
var _wide := 0.0
var _needs := HBoxContainer.new()
var _says := CraftMenu.text(HINT_COLOR)
var _grid := GridContainer.new()
var _buttons := {}           # job id -> Button
var _hint := ""
var _chips := {}             # "mood", a need or "wish" -> Chip
var _pointed := ""           # the chip under the mouse


class Chip extends PanelContainer:
	var picture := TextureRect.new()
	var words: Label


func _init(world: Node2D, of: Vector2i, wide: float) -> void:
	_world = world
	key = of
	_wide = wide
	add_theme_constant_override("separation", 2)
	_needs.add_theme_constant_override("separation", 3)
	add_child(_needs)
	_chips["mood"] = _chip("mood", "Content")
	for need: String in Settlers.data()["words"]:
		_chips[need] = _chip(need, Settlers.data()["words"][need][0])
	_chips["wish"] = _chip("wish", Moods.wish(GameState.folk[of]["wish"])["icon"])
	_says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_says.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_says.custom_minimum_size = Vector2(wide, 26)   # always two lines, so nothing jumps
	_says.max_lines_visible = 2
	add_child(_says)
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 2)
	_grid.add_theme_constant_override("v_separation", 1)
	add_child(_grid)
	for job: Dictionary in Settlers.data()["jobs"]:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.icon = Icons.texture(job["icon"])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 18
		button.pressed.connect(func() -> void:
			_world.settlers.give_job(key, job["id"])
			refresh())
		button.mouse_entered.connect(_tell.bind(_about(job)))
		button.mouse_exited.connect(_tell.bind(""))
		_grid.add_child(button)
		_buttons[job["id"]] = button
	refresh()


func _about(job: Dictionary) -> String:
	var out: String = job["how"] + "."
	if Settlers.is_good_at(GameState.folk[key], job["id"]):
		out += " %s is good at it: half as fast again." % GameState.folk[key]["name"]
	return out


func _tell(words: String) -> void:
	_hint = words
	refresh()


func refresh() -> void:
	if not GameState.folk.has(key):
		return
	var one: Dictionary = GameState.folk[key]
	var short := Settlers.lacks(one)
	(_chips["mood"].picture as TextureRect).texture = Moods.picture(one)
	_chips["mood"].words.text = Moods.face(one)["name"] if one["leaves"] == 0 else "Leaves"
	_chips["mood"].words.add_theme_color_override("font_color", BAD if Moods.is_sad(one) or one["leaves"] > 0 else GOOD if Moods.is_happy(one) else HINT_COLOR)
	for need: String in Settlers.data()["words"]:
		_show_chip(need, not need in short)
	_show_chip("wish", one["liked"])
	for id: String in _buttons:
		var button: Button = _buttons[id]
		button.set_pressed_no_signal(id == one["job"])
		button.text = Settlers.job(id)["name"] + (" +" if Settlers.is_good_at(one, id) else "")
	var words := "%s." % Settlers.job(one["job"])["how"]
	var bad := true
	if one["leaves"] > 0:
		words = "Wants to leave %s%s. Help, or give a gift" % [Moods.days_left(one, _world.clock.day), "" if short.is_empty() else ": " + Moods.troubles(one)]
	elif not short.is_empty():
		words = "%s. Works slower without" % Settlers.data()["words"][short[0]][1]
	elif one.get("why", "") != "":
		words = one["why"]
	else:
		bad = false
		if not one["liked"]:
			words = _wish_words(one)
	_says.text = words
	if _pointed != "":
		_says.text = _explain(one, _pointed)
	elif _hint != "":
		_says.text = _hint
	_says.add_theme_color_override("font_color", BAD if bad and _hint == "" and _pointed == "" else HINT_COLOR)


func _wish_words(one: Dictionary) -> String:
	var want := Moods.wish(one["wish"])
	return "Would love %s near the bed: %s" % [want["name"], want["what"]]


## What a chip is about.
func _explain(one: Dictionary, chip: String) -> String:
	match chip:
		"mood": return Moods.sum_of(one)
		"wish": return "Loves %s near the bed, and has it" % Moods.wish(one["wish"])["name"] if one["liked"] else _wish_words(one)
	return Settlers.data()["words"][chip][1] if chip in Settlers.lacks(one) else {"bed": "Has a bed of their own", "food": "Ate a good meal" if one["meal"] else "Ate. A real meal would make them happier: let a cook make some", "safe": "Feels safe here"}[chip]


func _show_chip(id: String, has: bool) -> void:
	_chips[id].picture.texture = SlotTools.draw_icon(SettlementMenu.TICK if has else SettlementMenu.OPEN)
	_chips[id].picture.modulate = GOOD if has else BAD if id != "wish" else HINT_COLOR
	if _chips[id].words != null:
		_chips[id].words.add_theme_color_override("font_color", GOOD if has else BAD)


## Pointing at one tells more about it.
func _chip(id: String, text: String) -> Chip:
	var chip := Chip.new()
	chip.add_theme_stylebox_override("panel", UiStyle.box("tray", 3, 1))
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)
	chip.picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	chip.picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(chip.picture)
	if id == "wish":
		var icon := TextureRect.new()
		icon.texture = Icons.texture(text)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
	else:
		chip.words = CraftMenu.text(GOOD, text)
		row.add_child(chip.words)
	chip.mouse_entered.connect(func() -> void:
		_pointed = id
		refresh())
	chip.mouse_exited.connect(func() -> void:
		if _pointed == id:
			_pointed = ""
			refresh())
	_needs.add_child(chip)
	return chip
