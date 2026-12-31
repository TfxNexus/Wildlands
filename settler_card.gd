class_name SettlerCard
extends VBoxContainer
## What a settler has and does (3.0, D-139): their three needs, what is wrong, and a button for
## each job. On the page of a settlement and when you talk to them. The rules are in settlers.gd.

const GOOD := Color("9fe08a")
const BAD := Color("ffb27a")
const HINT_COLOR := Color("cfc4e0")
const COLUMNS := 3

var key := Vector2i.ZERO

var _world: Node2D
var _wide := 0.0
var _needs := HBoxContainer.new()
var _says := CraftMenu.text(HINT_COLOR)
var _grid := GridContainer.new()
var _buttons := {}           # job id -> Button
var _hint := ""


func _init(world: Node2D, of: Vector2i, wide: float) -> void:
	_world = world
	key = of
	_wide = wide
	add_theme_constant_override("separation", 3)
	_needs.add_theme_constant_override("separation", 3)
	add_child(_needs)
	_says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_says.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_says.custom_minimum_size = Vector2(wide, 22)
	_says.clip_text = true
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
	for old in _needs.get_children():
		_needs.remove_child(old)
		old.queue_free()
	var short := Settlers.lacks(one)
	for need: String in Settlers.data()["words"]:
		_needs.add_child(_chip(need, not need in short))
	for id: String in _buttons:
		var button: Button = _buttons[id]
		button.set_pressed_no_signal(id == one["job"])
		button.text = Settlers.job(id)["name"] + (" +" if Settlers.is_good_at(one, id) else "")
	var words: String = one.get("why", "") if one.get("why", "") != "" else "%s." % Settlers.job(one["job"])["how"]
	if not short.is_empty():
		words = "%s. Works slower without" % Settlers.data()["words"][short[0]][1]
	_says.text = _hint if _hint != "" else words
	_says.add_theme_color_override("font_color", HINT_COLOR if _hint != "" or (short.is_empty() and one.get("why", "") == "") else BAD)


func _chip(need: String, has: bool) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiStyle.box("tray", 4, 2))
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 3)
	chip.add_child(row)
	row.add_child(SettlementMenu.mark(has))
	row.add_child(CraftMenu.text(GOOD if has else BAD, Settlers.data()["words"][need][0]))
	return chip
