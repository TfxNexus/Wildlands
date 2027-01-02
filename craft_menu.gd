class_name CraftMenu
extends CanvasLayer
## Crafting window (toggle with C): everything you can make on the left, the chosen recipe on
## the right (craft_details.gd). Mouse or keys. UI only: using a recipe emits craft_requested
## and the world does the crafting. Recipes come from Crafting (data/recipes.json).
## The game keeps running while the menu is open.

signal toggled(open: bool)
signal craft_requested(recipe: Dictionary, times: int)

const TEXT_COLOR := Color("f4efe6")
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const LACKING_COLOR := Color("ff7a86")
const SHADOW_COLOR := Color(0.07, 0.04, 0.12, 0.9)
const LACKING_ALPHA := 0.38
const ALL := "All"
const LIST := Vector2(292, 164)   # at least; larger where the screen has room
const TALLEST := 252.0
const AROUND := 106.0     # px, everything above and below the list
const CARD := 18          # px, a picture without a name
const LOW := 18           # px, how high it is: all rows fit without scrolling
const ACROSS := 13        # pictures in a row, on the smallest view
const SPARE := 6          # and up to so many more on a wider one
const HEADING := 52       # px, the name in front of a row
const NAMED := 22         # this few recipes also show their names
const PLACES: Array[String] = ["", "hand", "fire", "pot", "oven", "furnace", "anvil", "core_forge"]
const PLACE_NAMES: Array[String] = ["any", "none", "campfire", "pot", "oven", "furnace", "anvil", "ancient forge"]
const MEALS := "Meals"     # they have a tab of their own, in rows by "shelf"

var is_open := false
## Set to false (e.g. when the player is dead) to stop the menu from opening.
var enabled := true
## Returns true when the player stands by a campfire (set by the world).
var near_fire := Callable()
## The same for a furnace.
var near_furnace := Callable()
var near_anvil := Callable()
var near_pot := Callable()
var near_oven := Callable()
var across := ACROSS   # pictures in a row now
var near_core_forge := Callable()

var _inventory: Inventory
var _tabs: Array[String] = []
var _tab := 0
var _place := 0           # which of PLACES the list is narrowed to
var _cards: Array[Dictionary] = []   # {"recipe", "button", "icon", "name", "tick", "frame"}
var _chosen := {}         # the recipe on the right
var _stations := []       # what was nearby when the list was last drawn
var _tools := SlotTools.new()
var _details := CraftDetails.new(_tools)
var _root := Control.new()
var _search := LineEdit.new()
var _ready_only := Button.new()
var _place_button := Button.new()
var _tab_row := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _count := text(HINT_COLOR)


func _ready() -> void:
	layer = 11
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
	panel.add_theme_stylebox_override("panel", Hud.panel_style(8))
	center.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	panel.add_child(body)
	_build_top(body)
	_tab_row.add_theme_constant_override("separation", 1)
	body.add_child(_tab_row)

	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 5)
	body.add_child(halves)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 3)
	halves.add_child(left)
	_scroll.custom_minimum_size = LIST
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(_scroll)
	_list.add_theme_constant_override("separation", 0)
	_scroll.add_child(_list)
	left.add_child(_count)
	halves.add_child(VSeparator.new())
	_details.is_near = is_near
	_details.make.connect(func(recipe: Dictionary, times: int) -> void: craft_requested.emit(recipe, times))
	_details.look_up.connect(look_up)
	_details.kind_changed.connect(_refresh)
	halves.add_child(_details)

	body.add_child(text(HINT_COLOR, "%s%s%s%s Choose   1-%d Tab   %s Other kind   %s Craft   %s Close" % [
		Keybinds.name_of("move_up"), Keybinds.name_of("move_left"), Keybinds.name_of("move_down"), Keybinds.name_of("move_right"),
		(Crafting.tabs().size() + 1) % 10, Keybinds.name_of("drop"), Keybinds.name_of("interact"), Keybinds.name_of("craft")]))
	_root.add_child(_tools.tip)
	_root.resized.connect(_fit)
	_fit()


func _fit() -> void:
	var more := clampi(int((_root.size.x - 480.0) / CARD), 0, SPARE)
	var other := across != ACROSS + more
	across = ACROSS + more
	_scroll.custom_minimum_size = Vector2(LIST.x + more * CARD, clampf(_root.size.y - AROUND, LIST.y, TALLEST))
	if other and is_open:
		_fill_list()


## Title, search box, the two filters and the close button.
func _build_top(body: Control) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 3)
	body.add_child(top)
	var title := text(TITLE_COLOR, "CRAFTING")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_search.placeholder_text = "Search"
	_search.right_icon = SlotTools.picture("search")
	_search.context_menu_enabled = false
	_search.custom_minimum_size = Vector2(110, 0)
	_search.text_changed.connect(_on_typed)
	_search.text_submitted.connect(func(_text: String) -> void: _search.release_focus())
	_search.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):  # Esc leaves the box, not the screen
			_search.text = ""
			_search.release_focus()
			_fill_list()
			_search.accept_event())
	top.add_child(_search)
	_ready_only.text = "Can make now"
	_ready_only.icon = SlotTools.picture("box")
	_ready_only.toggle_mode = true
	_ready_only.toggled.connect(func(on: bool) -> void:
		_ready_only.icon = SlotTools.picture("ticked" if on else "box")
		_fill_list())
	_place_button.custom_minimum_size = Vector2(106, 0)
	_place_button.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
			_step_place(-1))
	_place_button.pressed.connect(_step_place.bind(1))
	for button: Button in [_ready_only, _place_button]:
		button.focus_mode = Control.FOCUS_NONE
		UiStyle.dress(button, "button", "button_lit", "button_down", 4, 2)
		top.add_child(button)
	_ready_only.add_theme_color_override("font_pressed_color", CraftDetails.GOOD)
	_step_place(0)
	_tools.button(top, "close", func() -> String: return "Close", set_open.bind(false))


func setup(inventory: Inventory) -> void:
	_inventory = inventory
	_details.setup(inventory)
	_tabs.assign([ALL] + Crafting.tabs())
	for i in _tabs.size():
		var button := Button.new()
		button.text = _tabs[i]
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiStyle.dress(button, "chip", "button_lit", "button_lit", 4, 2)
		button.pressed.connect(show_tab.bind(i))
		_tab_row.add_child(button)
	_inventory.changed.connect(_refresh)
	show_tab(0)


# --- Opening and choosing ---------------------------------------------------------------

func set_open(value: bool) -> void:
	if value == is_open or (value and not enabled):
		return
	is_open = value
	_root.visible = value
	_search.text = ""
	_search.release_focus()
	_tools.tip.visible = false
	if value:
		Crafting.forget_missing(_inventory)
		_fill_list()
		_details.show_recipe(_chosen)
	toggled.emit(value)


## Right click on a pot or an oven: what you can cook there.
func open_for(station: String) -> void:
	set_open(true)
	if is_open:
		_place = 0
		_step_place(PLACES.find(station))
		show_tab(_tabs.find(MEALS))


func show_tab(index: int) -> void:
	if _tabs.is_empty():
		return
	_tab = posmod(index, _tabs.size())
	_search.text = ""
	_scroll.scroll_vertical = 0
	_fill_list()


func _on_typed(typed: String) -> void:
	if typed.strip_edges() != "":
		_tab = 0  # a search looks everywhere
	_fill_list()


func _step_place(by: int) -> void:
	_place = posmod(_place + by, PLACES.size())
	_place_button.text = "Station: " + PLACE_NAMES[_place]
	if _inventory != null:
		_fill_list()


func choose(recipe: Dictionary) -> void:
	_chosen = recipe
	_details.show_recipe(recipe)
	_mark()


## Shows how to make an item, if it can be made.
func look_up(item: String) -> void:
	for recipe in Crafting.listed():
		var ways := Crafting.ways(recipe).filter(func(way: Dictionary) -> bool: return item in Crafting.outputs(way))
		if not ways.is_empty():
			Crafting.pick_for(ways[0], item, _inventory)
			if not _cards.any(func(card: Dictionary) -> bool: return card["recipe"] == recipe):
				_place = 0
				_step_place(0)
				_ready_only.button_pressed = false
				show_tab(_tabs.find(MEALS) if recipe["tab"] == MEALS else 0)
			choose(recipe)
			return


func _on_card(recipe: Dictionary) -> void:
	if recipe != _chosen:
		choose(recipe)


# --- The list ---------------------------------------------------------------------------

## Every word must be in the name of what it makes, an ingredient, its tab or its station.
func _wanted(recipe: Dictionary) -> bool:
	var near: String = recipe.get("near", "")
	if _tab > 0 and recipe["tab"] != _tabs[_tab]:
		return false
	if recipe["tab"] == MEALS and _shows_everything():
		return false
	if _place > 0 and PLACES[_place] != (near if near != "" else "hand"):
		return false
	if _ready_only.button_pressed and not _can_make(recipe):
		return false
	var words := PackedStringArray([recipe["tab"], CraftDetails.STATIONS[near][0] if near != "" else ""])
	for way in Crafting.ways(recipe):
		for id: String in way["inputs"].keys() + Crafting.outputs(way):
			words.append("%s %s" % [id.replace("_", " "), ItemDefs.display_name(id)])
	var everything := " ".join(words).to_lower()
	for word in _search.text.to_lower().split(" ", false):
		if not everything.contains(word):
			return false
	return true


## Nothing narrows the list down: then meals would only crowd it.
func _shows_everything() -> bool:
	return _tab == 0 and _place == 0 and not _ready_only.button_pressed and _search.text.strip_edges() == ""


func _can_make(recipe: Dictionary) -> bool:
	return Crafting.ways(recipe).any(func(way: Dictionary) -> bool: return why_not(way, _inventory, is_near) == "")


## Builds the list again. Only for a new tab, search or filter, so that nothing moves away
## under the mouse while you craft.
func _fill_list() -> void:
	if _inventory == null:
		return
	for i in _tab_row.get_child_count():
		(_tab_row.get_child(i) as Button).set_pressed_no_signal(i == _tab)
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_cards.clear()
	var found := Crafting.listed().filter(_wanted)
	if found.size() <= NAMED:
		var grid := _grid(2)
		_list.add_child(grid)
		for recipe: Dictionary in found:
			_add_card(grid, recipe, true)
	else:
		var rows := _tabs.slice(1)
		if _tabs[_tab] == MEALS:
			rows.clear()
			for recipe: Dictionary in found:
				if not recipe["shelf"] in rows:
					rows.append(recipe["shelf"])
		for tab: String in rows:
			var here := found.filter(func(r: Dictionary) -> bool: return tab == r["shelf" if _tabs[_tab] == MEALS else "tab"])
			if not here.is_empty():
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 0)
				_list.add_child(row)
				var heading := text(HINT_COLOR, tab)
				heading.custom_minimum_size = Vector2(HEADING, LOW)
				row.add_child(heading)
				var grid := _grid(across)
				row.add_child(grid)
				for recipe: Dictionary in here:
					_add_card(grid, recipe, false)
	if found.is_empty():
		_list.add_child(text(LACKING_COLOR, "Nothing to make here right now" if _search.text == "" else "Nothing called that"))
	elif not _chosen in found:
		choose(found[0])
	_refresh()


func _grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 0 if columns > 2 else 2)
	grid.add_theme_constant_override("v_separation", 0 if columns > 2 else 1)
	return grid


func _add_card(grid: GridContainer, recipe: Dictionary, named: bool) -> void:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2((_scroll.custom_minimum_size.x - 12) / 2.0 if named else float(CARD), CARD if named else LOW)
	button.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.double_click and click.button_index == MOUSE_BUTTON_LEFT:
			_details.press_craft.call_deferred())
	button.button_down.connect(_on_card.bind(recipe))
	grid.add_child(button)
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
	if not named:
		line.offset_top = 1
		line.offset_bottom = -1
	line.add_theme_constant_override("separation", 4)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(line)
	var icon := icon_rect()
	line.add_child(icon)
	var label := text()
	label.visible = named
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	line.add_child(label)
	var tick := TextureRect.new()   # you own it and can't carry another
	tick.texture = SlotTools.picture("tick")
	tick.modulate = CraftDetails.GOOD
	tick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 1)
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(tick)
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box("focus", 0, 0))
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(frame)
	_cards.append({"recipe": recipe, "button": button, "icon": icon, "name": label, "tick": tick, "frame": frame})


## Updates pictures and colours in place.
func _refresh() -> void:
	if not is_open or _inventory == null:
		return
	_stations = _nearby()
	var able := 0
	for card in _cards:
		var recipe: Dictionary = card["recipe"]
		var made := Crafting.output_id(recipe, _inventory)
		var can := _can_make(recipe)
		able += 1 if can else 0
		var owned := Crafting.is_capped(recipe, _inventory)
		card["icon"].texture = Icons.texture(made)
		card["name"].text = ItemDefs.display_name(made)
		card["tick"].visible = owned
		# bright on wood: ready. Bright on dark: only the station is missing. Faint: materials are.
		var close := Crafting.ways(recipe).any(func(way: Dictionary) -> bool: return Crafting.can_craft(way, _inventory))
		card["icon"].modulate.a = 1.0 if close else LACKING_ALPHA
		card["name"].modulate.a = 1.0 if close else 0.6
		UiStyle.dress(card["button"], "button" if can else "slot", "button_lit", "button_down", 0, 0)
	_count.text = "" if _cards.is_empty() else "%d of %d ready to make%s" % [able, _cards.size(), ". Meals have their own tab" if _shows_everything() else ""]
	_mark()
	_details.refresh()


func _mark() -> void:
	for card in _cards:
		card["frame"].visible = card["recipe"] == _chosen


# --- Stations ---------------------------------------------------------------------------

func is_near(station: String) -> bool:
	var check: Callable = {"fire": near_fire, "furnace": near_furnace, "anvil": near_anvil, "pot": near_pot, "oven": near_oven, "core_forge": near_core_forge}.get(station, Callable())
	return station == "" or Crafting.costless or (check.is_valid() and check.call())


func _nearby() -> Array:
	return CraftDetails.STATIONS.keys().map(is_near)


## Why a recipe can't be used now, short enough for a button. "" if it can.
static func why_not(recipe: Dictionary, inventory: Inventory, near: Callable) -> String:
	if Crafting.is_capped(recipe, inventory):
		var most := ItemDefs.max_stack(Crafting.output_id(recipe, inventory))
		return "Owned" if most == 1 else "You have %d" % most
	if not Crafting.can_craft(recipe, inventory):
		return "Not enough"
	var station: String = recipe.get("near", "")
	return "" if near.call(station) else "No %s" % CraftDetails.STATIONS[station][0].to_lower()


## What an item does, without what it is used for.
static func facts(id: String) -> PackedStringArray:
	var out := PackedStringArray()
	for line in ItemStats.lines(id):
		if line != "Material" and not line.begins_with("Used in") and not line.begins_with("e.g."):
			out.append(line)
	return out


# --- Input ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_open:
		return
	if _nearby() != _stations:
		_refresh()
	var at := _root.get_global_mouse_position()
	var tip := ""
	for card in _cards:
		if card["button"].get_global_rect().has_point(at) and _scroll.get_global_rect().has_point(at):
			var why := why_not(card["recipe"], _inventory, is_near)
			tip = "%s\n%s" % [Crafting.display_name(card["recipe"], _inventory), "Click twice to craft" if _can_make(card["recipe"]) else why]
	var item := _details.item_at(at)
	if item != "":
		tip = ItemStats.describe(item)
	_tools.update_tip(tip, at, _root.size, delta)


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and not _search.has_focus() \
			and key.physical_keycode >= KEY_0 and key.physical_keycode <= KEY_9:
		var to := posmod(key.physical_keycode - KEY_1, 10)   # 0 is the tenth
		if to < _tabs.size():
			show_tab(to)
		get_viewport().set_input_as_handled()
	var click := event as InputEventMouseButton
	if click != null and click.pressed and not _search.get_global_rect().has_point(_root.get_global_mouse_position()):
		_search.release_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("craft"):
		set_open(not is_open)
	elif not is_open:
		return
	elif event.is_action_pressed("ui_cancel"):
		set_open(false)
	elif event.is_action_pressed("drop"):
		_details.next_kind()
	elif event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
		_move(Vector2.LEFT)
	elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
		_move(Vector2.RIGHT)
	elif event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		_move(Vector2.UP)
	elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		_move(Vector2.DOWN)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		_details.press_craft()
	else:
		return
	get_viewport().set_input_as_handled()


## Chooses the nearest picture in a direction.
func _move(way: Vector2) -> void:
	var from := _cards.filter(func(card: Dictionary) -> bool: return card["recipe"] == _chosen)
	if from.is_empty():
		return
	var start: Vector2 = from[0]["button"].get_global_rect().get_center()
	var nearest := INF
	var found := {}
	for card in _cards:
		var off: Vector2 = card["button"].get_global_rect().get_center() - start
		var ahead := off.dot(way)
		var aside := absf(off.dot(way.orthogonal()))
		if ahead > 1.0 and (way.x == 0.0 or aside < 1.0) and ahead * 20.0 + aside < nearest:
			nearest = ahead * 20.0 + aside
			found = card
	if not found.is_empty():
		choose(found["recipe"])
		_scroll.ensure_control_visible(found["button"])


# --- Pieces -----------------------------------------------------------------------------

static func icon_rect() -> TextureRect:
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(16, 16)
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


static func text(color: Color = TEXT_COLOR, words: String = "") -> Label:
	var l := Label.new()
	l.text = words
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", SHADOW_COLOR)
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
