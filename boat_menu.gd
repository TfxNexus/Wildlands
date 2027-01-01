class_name BoatMenu
extends CanvasLayer
## The page of your boat (3.1, D-148): how it is, its hold, repairs, and what you can build in.
## Opens with a right click on the boat you are on, or on open water. The rules are in boats.gd.

signal toggled(open: bool)

const WIDE := 292
const FRAME := Vector2(104, 100)
const CARD := Vector2(144, 40)
const BAR := 96.0
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const GOOD := Color("9fe08a")
const BAD := Color("ff9a86")
const PARTS: Array[String] = ["speed", "plates", "room", "lamp"]

var is_open := false
var boat := {}

var _world: Node2D
var _root := Control.new()
var _name := CraftMenu.text(TITLE_COLOR)
var _frame := Control.new()
var _bar := ColorRect.new()
var _facts := CraftMenu.text()
var _hold: Button
var _unload: Button
var _repair: Button
var _take: Button
var _why := CraftMenu.text(HINT_COLOR)
var _cards := {}               # part -> Button
var _tick := SlotTools.draw_icon(SettlementMenu.TICK)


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
	box.add_theme_constant_override("separation", 4)
	box.custom_minimum_size.x = WIDE
	panel.add_child(box)

	var top := HBoxContainer.new()
	box.add_child(top)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_name)
	_button(top, "X", set_open.bind(false))
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 7)
	box.add_child(middle)
	var field := PanelContainer.new()
	field.add_theme_stylebox_override("panel", UiStyle.box("field", 2, 2))
	middle.add_child(field)
	_frame.custom_minimum_size = FRAME
	_frame.clip_contents = true
	_frame.draw.connect(_draw_boat)
	field.add_child(_frame)
	var beside := VBoxContainer.new()
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	beside.add_theme_constant_override("separation", 3)
	middle.add_child(beside)
	var back := ColorRect.new()
	back.color = Color("2a2030")
	back.custom_minimum_size = Vector2(BAR + 2, 6)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_bar.position = Vector2(1, 1)
	_bar.size = Vector2(BAR, 4)
	back.add_child(_bar)
	beside.add_child(back)
	beside.add_child(_facts)
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 3)
	beside.add_child(both)
	_hold = _button(both, "Open the hold", func() -> void:
		var of := boat
		set_open(false)
		_world.storage_menu.open_hold(of))
	_hold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unload = _button(both, "Unload", func() -> void:
		_world.boats.unload(boat)
		refresh())
	_repair = _button(beside, "", func() -> void:
		_world.boats.repair(boat)
		refresh())
	_take = _button(beside, "Take it out of the water", func() -> void:
		if _world.boats.take_up(boat):
			set_open(false))
	_take.icon = SlotTools.picture("take_all")
	for one: Button in [_hold, _repair, _take]:
		one.alignment = HORIZONTAL_ALIGNMENT_LEFT
	beside.add_child(_why)

	box.add_child(CraftMenu.text(TITLE_COLOR, "Build in"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 3)
	box.add_child(grid)
	for part in PARTS:
		var card := _button(grid, "", func() -> void:
			_world.boats.build_in(boat, part)
			refresh())
		card.custom_minimum_size = CARD
		card.draw.connect(_draw_card.bind(card, part))
		_cards[part] = card
	var hint := CraftMenu.text(HINT_COLOR, "%s Close" % Keybinds.name_of("inventory"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	_world.inventory.changed.connect(refresh)
	_world.stats.changed.connect(refresh)


func _button(into: Control, text: String, action: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(action)
	into.add_child(made)
	return made


func open(of: Dictionary) -> void:
	if of.is_empty():
		return
	boat = of
	set_open(true)


func set_open(value: bool) -> void:
	if value == is_open:
		return
	is_open = value
	_root.visible = value
	if value:
		refresh()
	toggled.emit(value)


## What a part does, in a few words.
static func gives(part: String) -> String:
	return {"speed": "A fifth faster", "plates": "Half as strong again", "room": "%d more slots" % Boats.MORE_ROOM, "lamp": "Light at night"}[part]


func refresh() -> void:
	if not is_open or boat.is_empty():
		return
	var most := BoatDefs.most_health(boat)
	var share: float = boat["health"] / most
	_name.text = Boats.name_of(boat).to_upper()
	_bar.size.x = ceilf(BAR * share)
	_bar.color = Color("ff5466") if share < Boats.LOW else Color("d8a060")
	_facts.text = "Health %d / %d\nHold %d of %d slots" % [ceili(boat["health"]), most, Boats.full_slots(boat), boat["hold"].size()]
	_hold.icon = Icons.texture("storage")
	var costs: Dictionary = BoatDefs.data()["repair"]["inputs"]
	_repair.icon = Icons.texture("hammer")
	_repair.text = "Repair: %s" % Boats.in_words(costs) if share < 1.0 else "Nothing to repair"
	_repair.disabled = share >= 1.0 or not _world.boats.can_pay(costs)
	var why: String = _world.boats.why_keep(boat)
	_take.disabled = why != ""
	var town: Vector2i = _world.boats.haven(boat)
	_unload.visible = town != Trade.NONE
	_unload.disabled = Boats.full_slots(boat) == 0
	_unload.tooltip_text = "Into the chests of %s" % Trade.name_of(town) if town != Trade.NONE else ""
	_why.text = "The harbour mends it" if share < 1.0 and _world.boats.is_cared_for(boat) else why
	for part: String in _cards:
		var card: Button = _cards[part]
		var there: bool = part in boat["parts"]
		card.disabled = there or not _world.boats.can_pay(BoatDefs.def(boat["kind"])["parts"][part]["inputs"])
		card.queue_redraw()
	_frame.queue_redraw()


func _draw_boat() -> void:
	if boat.is_empty():
		return
	_frame.draw_rect(Rect2(Vector2.ZERO, _frame.size), Color("2f6cb4"))
	for i in 16:
		_frame.draw_rect(Rect2(Vector2((i * 37) % 100, (i * 23) % 96), Vector2(6 + i % 3 * 2, 1)), Color("4a86cc"))
	var def := BoatDefs.def(boat["kind"])
	var cell := int(def["cell"])
	var sheet: Texture2D = load("res://assets/art/boat_%s.png" % boat["kind"])
	var more := BoatPicture.PLATED if "plates" in boat["parts"] else 0
	var at := Vector2((FRAME.x - cell) / 2.0, FRAME.y - cell + maxf(0.0, (cell - 100) / 2.0) - maxf(0.0, (88 - cell) / 2.0)).round()
	for row: int in [BoatPicture.FOAM, BoatPicture.HULL + more, BoatPicture.SAIL]:
		_frame.draw_texture_rect_region(sheet, Rect2(at, Vector2(cell, cell)), Rect2(0, row * cell, cell, cell))


func _draw_card(card: Button, part: String) -> void:
	if boat.is_empty():
		return
	var def: Dictionary = BoatDefs.def(boat["kind"])["parts"][part]
	var font := card.get_theme_font("font")
	var there: bool = part in boat["parts"]
	var picture := Icons.texture(def["icon"])
	card.draw_texture_rect(picture, Rect2(5, 4, 16, 16), false)
	card.draw_string(font, Vector2(25, 11), def["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, TITLE_COLOR)
	card.draw_string(font, Vector2(25, 21), gives(part), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, HINT_COLOR)
	if there:
		card.draw_texture(_tick, Vector2(6, 26))
		card.draw_string(font, Vector2(25, 34), "Built in", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, GOOD)
		return
	var x := 25.0
	for id: String in def["inputs"]:
		var need := int(def["inputs"][id])
		var enough := Crafting.costless or Crafting.have(id, _world.inventory) >= need
		var small := Icons.texture(id)
		card.draw_texture_rect(small, Rect2(x, 24, 12, 12), false)
		card.draw_string(font, Vector2(x + 14, 34), str(need), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, GOOD if enough else BAD)
		x += 36.0


func _process(_delta: float) -> void:
	if is_open and (_world.is_over() or GameState.boat != boat["id"]):
		set_open(false)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		set_open(false)
	elif not (event.is_action_pressed("craft") or event.is_action_pressed("map")):
		return
	get_viewport().set_input_as_handled()
