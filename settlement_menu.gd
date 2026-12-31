class_name SettlementMenu
extends CanvasLayer
## The page of a settlement (3.0, D-138): right click its banner. Its name and colour, how far it
## has come, what the next rank asks for and what you have of it. The rules are in settlement.gd.

signal toggled(open: bool)

const WIDE := 290
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const GOOD := Color("9fe08a")
const TOO_FAR := 80.0        # px
const TICK: Array[String] = [".........", "........#", ".......##", "#.....##.", "##...##..", ".##.##...", "..###....", "...#.....", "........."]
const OPEN: Array[String] = [".........", ".#######.", ".#.....#.", ".#.....#.", ".#.....#.", ".#.....#.", ".#.....#.", ".#######.", "........."]
const FLAG := Rect2(18, 4, 30, 34)   # in the first cell of settlement.png

var is_open := false
var cell := Settlement.NONE

var _world: Node2D
var _root := Control.new()
var _flag := AtlasTexture.new()
var _name := LineEdit.new()
var _about := CraftMenu.text(HINT_COLOR)
var _steps := HBoxContainer.new()
var _next := CraftMenu.text(TITLE_COLOR)
var _list := VBoxContainer.new()
var _gives := CraftMenu.text(GOOD)
var _colours: Array[Button] = []
var _border: Button
var _wait := 0.0


func _init(world: Node2D) -> void:
	_world = world
	layer = 11


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Hud.make_theme()
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(7))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	box.custom_minimum_size.x = WIDE
	panel.add_child(box)

	var top := _row(box, 6)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box("field", 2, 2))
	top.add_child(frame)
	_flag.atlas = load("res://assets/art/settlement.png")
	var picture := TextureRect.new()
	picture.texture = _flag
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.custom_minimum_size = FLAG.size
	frame.add_child(picture)
	var beside := VBoxContainer.new()
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	beside.add_theme_constant_override("separation", 3)
	top.add_child(beside)
	var named := _row(beside, 2)
	_name.max_length = Settlement.NAME_MAX
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.tooltip_text = "Click to give it another name"
	_name.add_theme_color_override("font_color", TITLE_COLOR)
	_name.text_submitted.connect(func(_text: String) -> void: _name.release_focus())
	_name.focus_exited.connect(_save_name)
	named.add_child(_name)
	_button(named, "X", set_open.bind(false))
	beside.add_child(_about)

	_steps.add_theme_constant_override("separation", 2)
	box.add_child(_steps)
	box.add_child(_next)
	_list.add_theme_constant_override("separation", 2)
	box.add_child(_list)
	_gives.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gives.custom_minimum_size.x = WIDE
	box.add_child(_gives)

	var end := _row(box, 2)
	for i in Settlement.LINES.size():
		var swatch := _button(end, "", _on_colour.bind(i))
		swatch.custom_minimum_size = Vector2(20, 14)
		swatch.tooltip_text = "%s banner" % Settlement.data()["colours"][i]
		swatch.draw.connect(func() -> void:
			swatch.draw_rect(Rect2(Vector2(4, 4), swatch.size - Vector2(8, 8)), Settlement.LINES[i])
			if GameState.settlements.has(cell) and GameState.settlements[cell]["colour"] == i:
				swatch.draw_rect(Rect2(Vector2.ZERO, swatch.size), Color.WHITE, false, 1.0))
		_colours.append(swatch)
	_border = _button(end, "", func() -> void:
		_world.settlement.always = not _world.settlement.always
		_world.settlement.queue_redraw()
		refresh())
	_border.tooltip_text = "Always show where your land ends"
	_border.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(end, "Show on map", _on_map).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _row(into: Control, gap: int) -> HBoxContainer:
	var made := HBoxContainer.new()
	made.add_theme_constant_override("separation", gap)
	into.add_child(made)
	return made


## Buttons never take focus, so Space and Enter keep their game meaning.
func _button(into: Control, text: String, action: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(action)
	into.add_child(made)
	return made


func open(banner: Vector2i) -> void:
	cell = banner
	_world.settlement.look(cell)
	set_open(true)


func set_open(value: bool) -> void:
	if value == is_open:
		return
	if not value:
		_name.release_focus()
	is_open = value
	_root.visible = value
	refresh()
	toggled.emit(value)


func refresh() -> void:
	if not is_open:
		return
	var one: Dictionary = GameState.settlements[cell]
	var now := Settlement.rank(one["rank"])
	var wide := int(now["reach"]) * 2 + 1
	_flag.region = Rect2(FLAG.position + Vector2(0, one["colour"] * 72), FLAG.size)
	if not _name.has_focus():
		_name.text = one["name"]
	_about.text = "%s, founded on day %d\n%d x %d tiles, %d %s" % [now["name"], one["day"], wide, wide, one["settlers"], "settler" if one["settlers"] == 1 else "settlers"]
	_clear(_steps)
	for i in range(Settlement.CAMP, Settlement.CITY + 1):
		_add_step(i, one["rank"])
	_clear(_list)
	var needs := Settlement.needs(cell)
	_next.text = "Nothing stands higher than a city" if needs.is_empty() else "To become %s it needs" % Settlement.rank(one["rank"] + 1)["a"]
	for need: Array in needs:
		_add_need(need[0], int(need[1]))
	_gives.text = _what_it_gives(one["rank"])
	_border.text = "Border: %s" % ("On" if _world.settlement.always else "Off")
	for swatch in _colours:
		swatch.queue_redraw()


func _clear(box: Control) -> void:
	for old in box.get_children():
		box.remove_child(old)
		old.queue_free()


func _add_step(number: int, reached: int) -> void:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiStyle.box("tray_gold" if number == reached else "tray", 4, 3))
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 3)
	chip.add_child(row)
	if number <= reached:
		row.add_child(_mark(true))
	row.add_child(CraftMenu.text(TITLE_COLOR if number <= reached else HINT_COLOR, Settlement.rank(number)["name"]))
	_steps.add_child(chip)


func _mark(done: bool) -> TextureRect:
	var mark := TextureRect.new()
	mark.texture = SlotTools.draw_icon(TICK if done else OPEN)
	mark.modulate = GOOD if done else HINT_COLOR
	mark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	return mark


func _add_need(need: String, wanted: int) -> void:
	var have: int = _world.settlement.have(cell, need)
	var words: Dictionary = Settlement.data()["needs"][need]
	var row := _row(_list, 5)
	var mark := _mark(have >= wanted)
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(mark)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	text.add_child(CraftMenu.text(GOOD if have >= wanted else CraftMenu.TEXT_COLOR, words["name"] + ("  %d of %d" % [mini(have, wanted), wanted] if wanted > 1 else "")))
	if have < wanted:
		var how := CraftMenu.text(HINT_COLOR, words["how"])
		how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		how.custom_minimum_size.x = WIDE - 16
		text.add_child(how)


func _what_it_gives(reached: int) -> String:
	var out := "No slime appears on your land"
	if reached >= Settlement.CAMP:
		out += ". The hammer builds from every chest on it"
	if reached >= Settlement.TOWN:
		out += ". You may plant a second banner, far from here"
	return out


func _on_colour(colour: int) -> void:
	_world.settlement.paint(cell, colour)
	refresh()


func _save_name() -> void:
	if GameState.settlements.has(cell):
		_world.settlement.rename(cell, _name.text)
		_name.text = GameState.settlements[cell]["name"]


func _on_map() -> void:
	set_open(false)
	_world.minimap.set_full(true)
	_world.minimap.screen.view.centre = Vector2(Levels.flat(cell))
	_world.minimap.screen.refresh()


func _process(delta: float) -> void:
	if not is_open:
		return
	if not GameState.settlements.has(cell) or _world.is_over() or _world.cell_to_world(cell).distance_to(_world.player.position) > TOO_FAR:
		set_open(false)
		return
	_wait -= delta
	if _wait <= 0.0:       # the wall is still being looked at
		_wait = 0.5
		refresh()


## Esc leaves the name, not the page. (Before the name box can swallow it.)
func _input(event: InputEvent) -> void:
	if is_open and _name.has_focus():
		var click := event as InputEventMouseButton
		if event.is_action_pressed("ui_cancel"):
			_name.text = GameState.settlements[cell]["name"]
			_name.release_focus()
			get_viewport().set_input_as_handled()
		elif click != null and click.pressed and not _name.get_global_rect().has_point(_name.get_global_mouse_position()):
			_name.release_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		set_open(false)
	elif not (event.is_action_pressed("craft") or event.is_action_pressed("map")):
		return
	get_viewport().set_input_as_handled()
