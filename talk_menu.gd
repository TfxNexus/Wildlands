class_name TalkMenu
extends CanvasLayer
## Talking to someone (2.8, D-127): who they are and what they think of you, what they say, and
## below it the pages: what they trade, what they ask for, what you could give them, and moving in
## with you or, for a settler, their job. The rules are in favors.gd and settlers.gd.

signal toggled(open: bool)

const TRADE := 0
const REQUEST := 1
const GIFT := 2
const LIVE := 3
const PAGES: Array[String] = ["Trade", "Request", "Gift", "Move in"]
const WIDE := 300
const PAGE_HEIGHT := 116
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const GOOD := Color("9fe08a")
const TOO_FAR := 60.0        # px: they or you went away
const FACE := Rect2(12, 4, 25, 23)   # in the first cell of their sheet

var is_open := false
var one: Person
var page := TRADE
var _town := Settlement.NONE  # where they would move

var _world: Node2D
var _root := Control.new()
var _face := TextureRect.new()
var _name := CraftMenu.text(TITLE_COLOR)
var _work := CraftMenu.text(HINT_COLOR)
var _hearts := Hearts.new()
var _words := CraftMenu.text()
var _tabs: Array[Button] = []
var _body := VBoxContainer.new()
var _tools := SlotTools.new()
var _tip := ""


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
	top.add_theme_constant_override("separation", 6)
	box.add_child(top)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box("field", 2, 2))
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(frame)
	_face.custom_minimum_size = FACE.size * 2.0
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(_face)
	var beside := VBoxContainer.new()
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	beside.add_theme_constant_override("separation", 2)
	top.add_child(beside)
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 4)
	beside.add_child(who)
	who.add_child(_name)
	who.add_child(_work)
	_hearts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(_hearts)
	_button(who, "X", set_open.bind(false))
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_words.custom_minimum_size = Vector2(WIDE - 64, 36)
	beside.add_child(_words)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	box.add_child(row)
	for i in PAGES.size():
		var tab := _button(row, PAGES[i], show_page.bind(i))
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs.append(tab)
	_body.custom_minimum_size.y = PAGE_HEIGHT
	_body.add_theme_constant_override("separation", 1)
	box.add_child(_body)
	var hint := CraftMenu.text(HINT_COLOR, "1-4 Page   %s Close" % Keybinds.name_of("inventory"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	_root.add_child(_tools.tip)
	_world.inventory.changed.connect(refresh)


func _button(into: Control, text: String, action: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(action)
	into.add_child(made)
	return made


## Starts to talk. They say something, and what matters most comes first: thanks you can collect.
func talk(to: Person) -> void:
	one = to
	var face := AtlasTexture.new()
	face.atlas = to.portrait()
	face.region = FACE
	_face.texture = face
	_words.text = _world.favors.say(to)
	page = REQUEST if _world.favors.is_done(to) or to.following else TRADE
	_tools.reset()
	set_open(true)


func set_open(value: bool) -> void:
	if value == is_open:
		return
	is_open = value
	_root.visible = value
	if not value:
		one = null
	refresh()
	toggled.emit(value)


func show_page(index: int) -> void:
	page = index
	refresh()


func refresh() -> void:
	if not is_open or not is_instance_valid(one):
		return
	_tip = ""
	_name.text = one.called
	_work.text = one.title()
	_hearts.full = _world.favors.hearts(one)
	_hearts.queue_redraw()
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == page)
	_tabs[REQUEST].text = "Request !" if _news() else "Request"
	_tabs[LIVE].text = "Job" if _settles() else "Move in"
	_tabs[LIVE].visible = _settles() or one.known_as == ""
	if page == LIVE and not _tabs[LIVE].visible:
		page = TRADE
	for old in _body.get_children():
		_body.remove_child(old)
		old.queue_free()
	[_build_trade, _build_request, _build_gift, _build_live][page].call()


## Something new on the page of requests?
func _news() -> bool:
	var asked: Dictionary = _world.favors.request(one)
	return not asked.is_empty() and (not asked["accepted"] or _world.favors.is_done(one))


# --- Trade ----------------------------------------------------------------------------------------

func _build_trade() -> void:
	var offers: Array[Dictionary] = _world.favors.offers(one)
	for i in offers.size():
		var offer := offers[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		_body.add_child(row)
		_stack(row, offer["give"], "You give")
		row.add_child(CraftMenu.text(TITLE_COLOR, ">"))
		_stack(row, offer["get"], "You get")
		var about := CraftMenu.text(TITLE_COLOR if offer["friend"] else CraftMenu.TEXT_COLOR, ItemDefs.display_name(offer["get"][0]))
		about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(about)
		var why: String = _world.favors.why_not(offer)
		row.add_child(CraftMenu.text(HINT_COLOR, why if why != "" else "%d left" % offer["left"]))
		var swap := _button(row, "Swap", _on_swap.bind(i))
		swap.disabled = why != ""
	var note := "New goods every %d days" % Favors.STOCK_DAYS
	if _world.favors.hearts(one) < Favors.FRIEND:
		note += ". Friends see one more"
	_body.add_child(CraftMenu.text(HINT_COLOR, note))


func _stack(into: Control, stack: Array, what: String) -> void:
	var slot := Hud.make_slot()
	Hud.fill_slot(slot, stack)
	slot.mouse_entered.connect(func() -> void: _tip = "%s %d %s" % [what, stack[1], ItemDefs.display_name(stack[0])])
	slot.mouse_exited.connect(func() -> void: _tip = "")
	into.add_child(slot)


func _on_swap(index: int) -> void:
	if _world.favors.swap(one, index):
		_words.text = ["A pleasure.", "Fair is fair.", "Good swap. For both of us."][index % 3]
	refresh()


# --- Requests -------------------------------------------------------------------------------------

func _build_request() -> void:
	var favors: Favors = _world.favors
	var asked := favors.request(one)
	if asked.is_empty():
		_paragraph("Nothing I need right now. Ask me again tomorrow.")
		return
	var what := Favors.rule(asked)
	_paragraph(favors.words(one, asked))
	var thanks := HBoxContainer.new()
	thanks.add_theme_constant_override("separation", 3)
	thanks.add_child(CraftMenu.text(HINT_COLOR, "For you:"))
	for row: Array in what["reward"]:
		_stack(thanks, [row[0], int(row[1])], "You get")
	_body.add_child(thanks)
	var at := favors.progress(one, asked)
	var choice := HBoxContainer.new()
	choice.add_theme_constant_override("separation", 4)
	if not asked["accepted"]:
		if what["kind"] == "bring":
			_body.add_child(CraftMenu.text(HINT_COLOR, "You have %d of %d" % at))
		_button(choice, "Come with me" if what["kind"] == "escort" else "I'll do it", _on_accept)
		_button(choice, "Not this one", _on_decline)
	else:
		_body.add_child(CraftMenu.text(GOOD if at[0] >= at[1] else TITLE_COLOR, _state(what, at)))
		if what["kind"] != "escort":
			var done := _button(choice, "Give" if what["kind"] == "bring" else "It's done", _on_finish)
			done.disabled = at[0] < at[1]
		elif not one.following:
			_button(choice, "Come with me", _on_follow)
		_button(choice, "I can't do it", _on_decline)
	_body.add_child(choice)


static func _state(what: Dictionary, at: Array) -> String:
	if what["kind"] == "find":
		return "You have it" if at[0] > 0 else "Look for the star on your map"
	if what["kind"] == "escort":
		return "Go there together. The star on your map shows where"
	return "%d of %d" % at


func _paragraph(text: String) -> void:
	var label := CraftMenu.text(CraftMenu.TEXT_COLOR, text)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDE, 32)
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_body.add_child(label)


func _on_accept() -> void:
	var walks: bool = Favors.rule(_world.favors.request(one))["kind"] == "escort"
	_world.favors.accept(one)
	_words.text = "Good. Lead the way!" if walks else "Thank you. Take all the time you need."
	refresh()
	if walks:
		set_open(false)


func _on_follow() -> void:
	_world.favors.walk(one)
	set_open(false)


func _on_decline() -> void:
	_world.favors.decline(one)
	_words.text = "That's all right. Another time."
	refresh()


func _on_finish() -> void:
	var said: String = _world.favors.finish(one)
	if said != "":
		_words.text = said
	refresh()


# --- Gifts ----------------------------------------------------------------------------------------

func _build_gift() -> void:
	var open: bool = _world.favors.can_give(one)
	_body.add_child(CraftMenu.text(HINT_COLOR, "Click something to give one of it" if open else "One gift a day is plenty. Come back tomorrow"))
	var ids: Array = _world.inventory.all().keys().filter(func(id: String) -> bool: return Favors.worth(id) > 0)
	ids.sort_custom(func(a: String, b: String) -> bool: return Favors.worth(a) > Favors.worth(b))
	if ids.is_empty():
		_paragraph("You carry nothing to give. Try food, cloth, ore, flowers or gems.")
		return
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 14
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	scroll.add_child(grid)
	for id: String in ids:
		var slot := Hud.make_slot()
		Hud.fill_slot(slot, [id, _world.inventory.count(id)])
		slot.disabled = not open
		slot.modulate.a = 1.0 if open else 0.4
		slot.pressed.connect(_on_give.bind(id))
		slot.mouse_entered.connect(func() -> void: _tip = "Give " + ItemDefs.display_name(id))
		slot.mouse_exited.connect(func() -> void: _tip = "")
		grid.add_child(slot)


func _on_give(id: String) -> void:
	var said: String = _world.favors.give(one, id)
	if said != "":
		_words.text = said
	refresh()


# --- Living with you ---------------------------------------------------------------------------------

func _settles() -> bool:
	return one.home.get("settler", false) and GameState.folk.has(one.home["area"])


func _build_live() -> void:
	if _settles():
		_body.add_child(SettlerCard.new(_world, one.home["area"], WIDE))
		return
	if one.packing:
		_paragraph("I'm packing. I'll be there tomorrow morning.")
		return
	if not _world.settlers.can_ask(one):
		_paragraph("I belong here. But thank you for asking.")
		return
	var towns := GameState.settlements.keys()
	if not _town in towns:
		_town = towns[0] if not towns.is_empty() else Settlement.NONE
	_body.add_child(CraftMenu.text(TITLE_COLOR, "To live with you, %s needs" % one.called))
	var all := true
	for row: Array in _world.settlers.asks(one, _town):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 5)
		line.add_child(SettlementMenu.mark(row[0]))
		line.add_child(CraftMenu.text(GOOD if row[0] else CraftMenu.TEXT_COLOR, row[1]))
		_body.add_child(line)
		all = all and row[0]
	_body.add_child(CraftMenu.text(HINT_COLOR, "They eat from your chests once a day. Would start as: %s" % String(Settlers.job(Settlers.data()["best"][one.def["id"]])["name"]).to_lower()))
	var choice := HBoxContainer.new()
	choice.add_theme_constant_override("separation", 4)
	_body.add_child(choice)
	_button(choice, "Come and live in %s" % (GameState.settlements[_town]["name"] if _town != Settlement.NONE else "my camp"), _on_invite).disabled = not all
	if towns.size() > 1:
		_button(choice, "Another place", func() -> void:
			_town = towns[(towns.find(_town) + 1) % towns.size()]
			refresh())


func _on_invite() -> void:
	if not _world.settlers.invite(one, _town):
		return
	_world.audio.play("chime")
	if GameState.creative:   # there already
		set_open(false)
		return
	_words.text = "Really? Yes! Give me a day to pack. I'll be there tomorrow morning."
	refresh()


# --- Keys and closing ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_open:
		return
	if not is_instance_valid(one) or one.is_queued_for_deletion() or one.asleep or _world.is_over() \
			or one.position.distance_to(_world.player.position) > TOO_FAR:
		set_open(false)
		return
	_tools.update_tip(_tip, _root.get_global_mouse_position(), _root.size, delta)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	var key := event as InputEventKey
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		set_open(false)
	elif key != null and key.pressed and not key.echo and key.physical_keycode >= KEY_1 and key.physical_keycode < KEY_1 + PAGES.size():
		show_page(key.physical_keycode - KEY_1)
	elif not (event.is_action_pressed("craft") or event.is_action_pressed("map")):
		return
	get_viewport().set_input_as_handled()


## Five small hearts, the full ones red.
class Hearts extends Control:
	const ROWS: Array[String] = [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]
	var full := 0

	func _init() -> void:
		custom_minimum_size = Vector2(Favors.HEARTS * 9, 10)

	func _draw() -> void:
		for i in Favors.HEARTS:
			var corner := Vector2(i * 9 + 1, 2)
			for pass_ in 2:
				for y in ROWS.size():
					for x in 7:
						if ROWS[y][x] != "#":
							continue
						if pass_ == 0:
							draw_rect(Rect2(corner + Vector2(x - 1, y - 1), Vector2(3, 3)), Color("1a1020"))
						else:
							var red := Color("ff5466") if y < 3 else Color("d13a55")
							draw_rect(Rect2(corner + Vector2(x, y), Vector2.ONE), red if i < full else Color("4b3d55"))
			if i < full:
				draw_rect(Rect2(corner + Vector2(1, 1), Vector2(2, 1)), Color("ffc2c4"))
