class_name CollectionMenu
extends CanvasLayer
## The collection book (3.5, D-169), key K: on the left its five pages, in the middle a picture of
## everything there is, dark until you have found it, on the right what you point out and the
## prizes of the page. What is in it is kept by collection.gd; this only shows it.

signal toggled(open: bool)

const LIST := Vector2(186, 196)
const CARD := 29
const ACROSS := 6
const SIDE := 150              # px, the page on the right
const PAPER := 54
const WAITING := Color("ffd23c")
const PLACE := 24              # the largest picture on a card

var is_open := false
var page := 0
var picked := ""               # id on this page

var _world: Node2D
var _root := Control.new()
var _rail := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _side := VBoxContainer.new()
var _total := CraftMenu.text(CraftMenu.HINT_COLOR)
var _search := LineEdit.new()
var _missing_only := false
var _missing: Button
var _cards := {}               # id -> Button
var _shown := -1               # the changes of the book that are on the screen


func _init(world: Node2D) -> void:
	_world = world
	layer = 11


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Hud.make_theme()
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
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
	panel.add_child(box)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	box.add_child(top)
	top.add_child(CraftMenu.text(CraftMenu.TITLE_COLOR, "COLLECTION"))
	_total.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_total)
	_missing = MenuParts.chip(top, "Still missing", false, func() -> void:
		_missing_only = not _missing_only
		MenuParts.light(_missing, _missing_only)
		_fill())
	_missing.tooltip_text = "Show only what you haven't found"
	_search.placeholder_text = "Search"
	_search.right_icon = SlotTools.picture("search")
	_search.context_menu_enabled = false
	_search.custom_minimum_size.x = 78
	_search.add_theme_stylebox_override("normal", UiStyle.box("field", 4, 1))
	_search.add_theme_stylebox_override("focus", UiStyle.box("focus", 4, 1))
	_search.text_changed.connect(func(_text: String) -> void: _fill())
	_search.text_submitted.connect(func(_text: String) -> void: _search.release_focus())
	top.add_child(_search)
	var journal := MenuParts.chip(top, "Journal", false, _to_journal)
	journal.tooltip_text = "The places themselves, and the way there (%s)" % Keybinds.name_of("journal")
	MenuParts.chip(top, "", false, set_open.bind(false), SlotTools.picture("close")).tooltip_text = "Close"

	var parts := HBoxContainer.new()
	parts.add_theme_constant_override("separation", 5)
	box.add_child(parts)
	_rail.add_theme_constant_override("separation", 1)
	parts.add_child(_rail)
	for i in Collection.PAGES.size():
		_rail.add_child(MenuParts.rail_button(Collection.page_picture(i), Collection.NAMES[i], show_page.bind(i)))
		_rail.get_child(i).custom_minimum_size.x = 100   # the name and how much of it you have
	_scroll.custom_minimum_size = LIST
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parts.add_child(_scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 2)
	_scroll.add_child(_list)
	parts.add_child(VSeparator.new())
	_side.custom_minimum_size = Vector2(SIDE, LIST.y)
	_side.add_theme_constant_override("separation", 2)
	parts.add_child(_side)
	var hint := CraftMenu.text(CraftMenu.HINT_COLOR, "1-5 Page   %s / %s Close" % [Keybinds.name_of("collection"), Keybinds.name_of("inventory")])
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)


func set_open(value: bool) -> void:
	if value == is_open:
		return
	is_open = value
	_root.visible = value
	_search.release_focus()
	if value:
		_world.collection.look_around()
		_fill()
	toggled.emit(value)


func _process(_delta: float) -> void:
	if is_open and _shown != _world.collection.changes:   # the game goes on: something new came in
		_fill(true)


func show_page(number: int) -> void:
	page = number
	picked = ""
	_fill()


func _to_journal() -> void:
	set_open(false)
	_world.journal.open_at()


func _clear(box: Control) -> void:
	for old in box.get_children():
		box.remove_child(old)
		old.queue_free()


# --- The pictures ----------------------------------------------------------------------------------

func _fill(stay: bool = false) -> void:
	var book: Collection = _world.collection
	var here := Collection.PAGES[page]
	_shown = book.changes
	for i in _rail.get_child_count():
		var one := Collection.PAGES[i]
		MenuParts.light_rail(_rail.get_child(i), i == page)
		MenuParts.set_badge(_rail.get_child(i), "!" if book.is_waiting(one) else "%d%%" % floori(100.0 * book.found(one) / book.size_of(one)))
	_total.text = "%d of %d" % [book.found_in_all(), book.total()]
	_clear(_list)
	_cards.clear()
	var words := _search.text.to_lower().strip_edges()
	for group: Array in book.groups(here):
		var fits: Array = group[1].filter(func(entry: Dictionary) -> bool: return _fits(here, entry, words))
		if fits.is_empty():
			continue
		var have: int = group[1].filter(func(entry: Dictionary) -> bool: return Collection.has(here, entry["id"])).size()
		_list.add_child(MenuParts.heading("%s  %d/%d" % [group[0], have, group[1].size()], CraftDetails.GOOD if have == group[1].size() else MenuParts.TITLE))
		var grid := GridContainer.new()
		grid.columns = ACROSS
		grid.add_theme_constant_override("h_separation", 1)
		grid.add_theme_constant_override("v_separation", 1)
		_list.add_child(grid)
		for entry: Dictionary in fits:
			grid.add_child(_card(here, entry))
	if _cards.is_empty():
		_list.add_child(CraftMenu.text(CraftMenu.HINT_COLOR, "You have found all of these!" if words == "" else "Nothing like that here"))
	if not _cards.has(picked):
		picked = "" if _cards.is_empty() else String(_cards.keys()[0])
	if not stay:
		_scroll.scroll_vertical = 0
	_mark()
	_show_side()


## What you haven't found can be looked for by the place it lives in, not by its name.
func _fits(here: String, entry: Dictionary, words: String) -> bool:
	var known := Collection.has(here, entry["id"])
	if known and _missing_only:
		return false
	return words == "" or ("%s %s" % [entry["name"], entry["about"]] if known else String(entry["hint"])).to_lower().contains(words)


func _card(here: String, entry: Dictionary) -> Button:
	var known := Collection.has(here, entry["id"])
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(CARD, CARD)
	card.tooltip_text = entry["name"] if known else "Not found yet"
	card.pressed.connect(pick.bind(entry["id"]))
	var image := _image(here, entry["id"], known, PLACE)
	image.size = image.custom_minimum_size
	image.position = ((Vector2(CARD, CARD) - image.size) / 2.0).floor()
	card.add_child(image)
	if not known and _is_square(here, entry["id"]):
		var mark := CraftMenu.text(CraftMenu.HINT_COLOR, "?")
		mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		card.add_child(mark)
	_cards[entry["id"]] = card
	return card


## Land and blueprints are full squares: their dark shape says nothing.
static func _is_square(here: String, id: String) -> bool:
	return here == "blueprints" or (here == "places" and Collection.data()["biomes"].has(id))


static func _image(here: String, id: String, known: bool, size: int) -> TextureRect:
	var texture := Collection.picture(here, id)
	var image := MenuParts.small_picture(texture, size)
	var real := texture.get_size()
	if maxf(real.x, real.y) <= size:   # never stretched by half a pixel
		var times := floorf(size / maxf(real.x, real.y))
		image.custom_minimum_size = real * times
		image.size = real * times
	if not known:
		image.modulate = Color(0, 0, 0, 0.75)
	return image


func pick(id: String) -> void:
	picked = id
	_mark()
	_show_side()


func _mark() -> void:
	for id: String in _cards:
		if id == picked:
			UiStyle.dress(_cards[id], "button_lit", "button_lit", "button_lit", 2, 1)
		else:
			UiStyle.dress(_cards[id], "button", "button_lit", "button_down", 2, 1)


# --- What you picked, and the prizes ---------------------------------------------------------------

func _show_side() -> void:
	_clear(_side)
	var here := Collection.PAGES[page]
	if picked != "":
		_show_picked(here, _world.collection.entry(here, picked))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side.add_child(gap)
	_show_prizes(here)


func _show_picked(here: String, entry: Dictionary) -> void:
	var known := Collection.has(here, picked)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box("field", 2, 2))
	_side.add_child(frame)
	var middle := CenterContainer.new()
	middle.custom_minimum_size = Vector2(SIDE - 4, PAPER)
	frame.add_child(middle)
	var image := _image(here, picked, known, 48)
	if not known:
		image.modulate = Color(0.1, 0.07, 0.16)
	middle.add_child(image)
	_line(entry["name"] if known else "???", CraftMenu.TITLE_COLOR)
	if not known:
		_line("Not found yet.", WAITING)
		_line(entry["hint"])
		return
	var kept: Array = GameState.collected[here + ":" + picked]
	var often := ""
	if int(kept[1]) > 0:
		often = {"fish": ", caught: %d", "creatures": ", beaten: %d", "blueprints": ", built: %d"}.get(here, "")
		often = often % kept[1] if often != "" else ""
	_line("Found on day %d%s" % [kept[0], often], CraftMenu.HINT_COLOR)
	_line(entry["about"])
	var leaves := _leaves(picked) if here == "creatures" else []
	if not leaves.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		_side.add_child(row)
		row.add_child(CraftMenu.text(CraftMenu.HINT_COLOR, "Leaves"))
		for item: String in leaves:
			var icon := MenuParts.small_picture(Icons.texture(item))
			icon.mouse_filter = Control.MOUSE_FILTER_STOP
			icon.tooltip_text = ItemDefs.display_name(item)
			row.add_child(icon)


## What a creature can leave behind: up to five different things.
static func _leaves(id: String) -> Array:
	var out := []
	var table: String = Families.family(id)["loot"] if Families.has(id) else id
	for drop: Dictionary in DropTables.tables().get(table, []):
		if not drop["item"] in out and out.size() < 5:
			out.append(drop["item"])
	return out


func _line(words: String, color: Color = CraftMenu.TEXT_COLOR) -> void:
	var label := CraftMenu.text(color, words)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = SIDE
	_side.add_child(label)


func _show_prizes(here: String) -> void:
	var book: Collection = _world.collection
	var have := book.found(here)
	_side.add_child(MenuParts.heading("Prizes  %d/%d" % [have, book.size_of(here)]))
	var number := 0
	for prize: Dictionary in book.prizes(here):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		_side.add_child(row)
		var icon := MenuParts.small_picture(Icons.texture(prize["item"]))
		row.add_child(icon)
		var named := CraftMenu.text(CraftMenu.HINT_COLOR if prize["taken"] else CraftMenu.TEXT_COLOR, ("%d " % prize["amount"] if prize["amount"] > 1 else "") + ItemDefs.display_name(prize["item"]))
		named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		named.clip_text = true
		named.mouse_filter = Control.MOUSE_FILTER_STOP
		named.tooltip_text = "%s: find %d of this page" % [named.text, prize["need"]]
		row.add_child(named)
		if prize["taken"]:
			row.add_child(MenuParts.small_picture(SlotTools.picture("tick"), 9))
		elif have >= prize["need"]:
			var take := MenuParts.chip(row, "Take", true, _take.bind(number))
			take.add_theme_color_override("font_color", WAITING)
		else:
			row.add_child(CraftMenu.text(CraftMenu.HINT_COLOR, "at %d" % prize["need"]))
		number += 1


func _take(number: int) -> void:
	if _world.collection.take(Collection.PAGES[page], number):
		_fill.call_deferred(true)


# --- Keys ------------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if event.is_action_pressed("collection"):
		if not is_open and (_world.is_over() or _world.minimap.screen.is_editing()):
			return
		if not is_open and _world.journal.is_open:
			_world.journal.set_open(false)
		elif not is_open and _world.player.locked:
			return
		if _world.minimap.full_open:
			_world.minimap.set_full(false)
		set_open(not is_open)
	elif not is_open:
		return
	elif event.is_action_pressed("ui_cancel"):
		set_open(false)
	elif event.is_action_pressed("journal"):
		_to_journal()
	elif key != null and key.pressed and not key.echo and key.physical_keycode >= KEY_1 and key.physical_keycode < KEY_1 + Collection.PAGES.size():
		show_page(key.physical_keycode - KEY_1)
	elif event.is_action_pressed("map"):
		set_open(false)
		_world.minimap.set_full(true)
	elif not event.is_action_pressed("craft"):
		return
	get_viewport().set_input_as_handled()
