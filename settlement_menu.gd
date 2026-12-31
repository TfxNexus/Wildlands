class_name SettlementMenu
extends CanvasLayer
## The page of a settlement (3.0, D-138): right click its banner. Its name and colour, how far it
## has come, what the next rank asks for and what you have of it. A second page has its people and
## their jobs (D-139), then what is in all the chests (D-140), its defence (D-142), trade (D-143) and great works (D-144). The rules are in settlement.gd and settlers.gd.

signal toggled(open: bool)

const WIDE := 290
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const GOOD := Color("9fe08a")
const TOO_FAR := 80.0        # px
const TICK: Array[String] = [".........", "........#", ".......##", "#.....##.", "##...##..", ".##.##...", "..###....", "...#.....", "........."]
const OPEN: Array[String] = [".........", ".#######.", ".#.....#.", ".#.....#.", ".#.....#.", ".#.....#.", ".#.....#.", ".#######.", "........."]
const FLAG := Rect2(18, 4, 30, 34)   # in the first cell of settlement.png

const PLACE := 0
const PEOPLE := 1
const STORES := 2
const DEFENCE := 3
const TRADE := 4
const WORKS := 5
const PEOPLE_HIGH := 58
const ACROSS := 9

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
var _page := PLACE
var _stores: StoresPage
var _defence: DefencePage
var _trade: TradePage
var _works: WorksPage
var _tabs: Array[Button] = []
var _at := Settlement.NONE     # what you clicked: the banner or a trading post
var _move_button: Button
var _place := VBoxContainer.new()
var _people := VBoxContainer.new()
var _faces := GridContainer.new()
var _who := CraftMenu.text(TITLE_COLOR)
var _home_button: Button
var _nobody := CraftMenu.text(HINT_COLOR)
var _under := VBoxContainer.new()
var _card: SettlerCard
var _tiles := {}             # area of a settler -> Button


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

	var tabs := _row(box, 2)
	for i in 6:
		var tab := _button(tabs, "", show_page.bind(i))
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs.append(tab)
	_make_people(box)
	_stores = StoresPage.new(_world)
	box.add_child(_stores)
	_defence = DefencePage.new(_world)
	box.add_child(_defence)
	_trade = TradePage.new(_world)
	box.add_child(_trade)
	_works = WorksPage.new(_world)
	box.add_child(_works)
	_place.add_theme_constant_override("separation", 5)
	box.add_child(_place)
	box = _place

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


func _make_people(box: Control) -> void:
	_people.add_theme_constant_override("separation", 3)
	box.add_child(_people)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(WIDE, PEOPLE_HIGH)
	_people.add_child(scroll)
	_faces.columns = ACROSS
	_faces.add_theme_constant_override("h_separation", 1)
	_faces.add_theme_constant_override("v_separation", 1)
	scroll.add_child(_faces)
	_nobody.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_nobody.custom_minimum_size.x = WIDE
	_nobody.text = "Nobody lives here yet. Make friends with people out there (%d hearts), then ask them on the page \"Move in\" when you talk to them. Each needs a bed of their own." % Settlers.HEARTS
	_people.add_child(_nobody)
	var line := _row(_people, 4)
	_who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_who)
	_move_button = _button(line, "", _on_move)
	_home_button = _button(line, "Send home", func() -> void:
		_world.settlers.send_home(_card.key)
		refresh())
	_people.add_child(_under)


func show_page(index: int) -> void:
	_page = index
	refresh()


## A tile for everyone who lives here, and below it the one you chose.
func _show_people() -> void:
	var all := Settlers.of_town(cell)
	if _tiles.keys() != all:
		_clear(_faces)
		_tiles.clear()
		for key: Vector2i in all:
			var tile := _button(_faces, "", _choose.bind(key))
			tile.custom_minimum_size = Vector2(31, 28)
			tile.toggle_mode = true
			tile.draw.connect(_draw_face.bind(tile, key))
			_tiles[key] = tile
	_nobody.visible = all.is_empty()
	_faces.get_parent().visible = not all.is_empty()
	(_faces.get_parent() as Control).custom_minimum_size.y = PEOPLE_HIGH if all.size() > ACROSS else PEOPLE_HIGH / 2.0
	if all.is_empty():
		_choose_nobody()
	elif _card == null or not _card.key in all:
		_choose(all[0])
	_who.get_parent().visible = _card != null
	if _card == null:
		return
	for key: Vector2i in _tiles:
		(_tiles[key] as Button).set_pressed_no_signal(key == _card.key)
		(_tiles[key] as Button).tooltip_text = "%s, %s" % [GameState.folk[key]["name"], String(Settlers.job(GameState.folk[key]["job"])["name"]).to_lower()]
		(_tiles[key] as Button).queue_redraw()
	var one: Dictionary = GameState.folk[_card.key]
	_who.text = "%s, %s" % [one["name"], one["person"]] + (". Comes tomorrow" if one["comes"] > 0 else "   (+ good at it)")
	var others := _others()
	_move_button.visible = not others.is_empty()
	_move_button.text = "Move" if others.size() != 1 else "To %s" % String(GameState.settlements[others[0]]["name"]).left(12)
	_move_button.tooltip_text = "To another settlement of yours. It needs a free bed there"
	_card.refresh()


## The settlements someone could move to, one after the other with each click if there are more.
func _on_move() -> void:
	var others := _others()
	if others.is_empty() or _card == null:
		return
	var to: Vector2i = others[0]
	for town: Vector2i in others:   # the first that has room
		if _world.settlers.move_problem(_card.key, town) == "":
			to = town
			break
	var why: String = _world.settlers.move_problem(_card.key, to)
	if why != "":
		_world.hud.toast(why, 3.0)
		return
	var named: String = GameState.folk[_card.key]["name"]
	_world.settlers.move_to(_card.key, to)
	_world.hud.toast("%s moves to %s" % [named, GameState.settlements[to]["name"]], 3.0)
	refresh()


func _others() -> Array:
	return GameState.settlements.keys().filter(func(town: Vector2i) -> bool: return town != cell)


func _choose_nobody() -> void:
	_clear(_under)
	_card = null


func _choose(key: Vector2i) -> void:
	_choose_nobody()
	_card = SettlerCard.new(_world, key, WIDE)
	_under.add_child(_card)
	refresh()


## Their face, how they feel, and a dot if they can't work.
func _draw_face(tile: Button, key: Vector2i) -> void:
	if not GameState.folk.has(key):
		return
	var one: Dictionary = GameState.folk[key]
	var face: Texture2D = _world.people.face(key, _world.settlers.homes.get(key, {"person": one["person"], "look": one["look"]}))
	if face != null:
		tile.draw_texture(face, Vector2(3, 2), Color(1, 1, 1, 0.45 if one["comes"] > 0 else 1.0))
	if one["comes"] == 0:
		tile.draw_texture(Moods.picture(one), Vector2(19, 16))
	if one.get("why", "") != "":
		tile.draw_rect(Rect2(24, 2, 5, 5), Color("1a1020"))
		tile.draw_rect(Rect2(25, 3, 3, 3), SettlerCard.BAD)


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


func open(banner: Vector2i, page: int = -1, from: Vector2i = Settlement.NONE) -> void:
	cell = banner
	_at = from if from != Settlement.NONE else banner
	if page >= 0:
		_page = page
	_trade.town = cell
	_trade.leave()
	_world.settlement.look(cell)
	set_open(true)


## The page Works with one of them, from beside it.
func open_work(banner: Vector2i, from: Vector2i, kind: String) -> void:
	_works.chosen = kind
	open(banner, WORKS, from)


func set_open(value: bool) -> void:
	if value == is_open:
		return
	if not value:
		_name.release_focus()
		_stores.stop_typing(true)
		_at = Settlement.NONE
	is_open = value
	_root.visible = value
	refresh()
	toggled.emit(value)


func refresh() -> void:
	if not is_open:
		return
	var one: Dictionary = GameState.settlements[cell]
	var now := Settlement.rank(one["rank"])
	var people := Settlers.of_town(cell).size()
	var wide := int(now["reach"]) * 2 + 1
	_flag.region = Rect2(FLAG.position + Vector2(0, one["colour"] * 72), FLAG.size)
	if not _name.has_focus():
		_name.text = one["name"]
	var moods := Moods.count(cell)
	_about.text = "%s, founded on day %d\n%d x %d tiles, %d %s%s" % [now["name"], one["day"], wide, wide, people, "settler" if people == 1 else "settlers", "" if moods == "" else ": " + moods]
	_tabs[0].text = "Home"
	_tabs[1].text = "People %d/%d" % [people, Settlers.room(cell)]
	_tabs[2].text = "Stores"
	_tabs[3].text = "Defence"
	_tabs[4].text = "Trade"
	_tabs[5].text = "Works"
	for i in 6:
		_tabs[i].set_pressed_no_signal(_page == i)
	_place.visible = _page == PLACE
	_people.visible = _page == PEOPLE
	_stores.visible = _page == STORES
	_defence.visible = _page == DEFENCE
	_trade.visible = _page == TRADE
	_works.visible = _page == WORKS
	if _page == PEOPLE:
		_show_people()
		return
	if _page == STORES:
		_stores.town = cell
		_stores.refresh()
		return
	if _page == DEFENCE:
		_defence.town = cell
		_defence.refresh()
		return
	if _page == WORKS:
		_works.town = cell
		_works.refresh()
		return
	if _page == TRADE:
		_trade.town = cell
		_trade.refresh()
		return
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
		row.add_child(mark(true))
	row.add_child(CraftMenu.text(TITLE_COLOR if number <= reached else HINT_COLOR, Settlement.rank(number)["name"]))
	_steps.add_child(chip)


static func mark(done: bool) -> TextureRect:
	var out := TextureRect.new()
	out.texture = SlotTools.draw_icon(TICK if done else OPEN)
	out.modulate = GOOD if done else HINT_COLOR
	out.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	return out


func _add_need(need: String, wanted: int) -> void:
	var have: int = _world.settlement.have(cell, need)
	var words: Dictionary = Settlement.data()["needs"][need]
	var row := _row(_list, 5)
	var tick := mark(have >= wanted)
	tick.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(tick)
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
		out += ". The hammer builds from every chest on it, and friends can move in"
	if reached >= Settlement.TOWN:
		out += ". Trade routes, great works, a second settlement"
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
	if not GameState.settlements.has(cell) or _world.is_over() or _world.cell_to_world(_at if _at != Settlement.NONE else cell).distance_to(_world.player.position) > TOO_FAR:
		set_open(false)
		return
	_wait -= delta
	if _wait <= 0.0:       # the wall is still being looked at
		_wait = 0.5
		refresh()


## Esc leaves the name, not the page. (Before the name box can swallow it.)
func _input(event: InputEvent) -> void:
	if is_open and _stores.is_typing():
		var mouse := event as InputEventMouseButton
		if event.is_action_pressed("ui_cancel"):
			_stores.stop_typing(true)
			_stores.refresh()
			get_viewport().set_input_as_handled()
		elif mouse != null and mouse.pressed and not _stores.is_over_search(_root.get_global_mouse_position()):
			_stores.stop_typing(false)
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
