class_name CraftMenu
extends CanvasLayer
## Crafting window (toggle with C). On the left the kinds of things, in the middle what you can
## make, sorted by what is missing, on the right the chosen recipe (craft_details.gd).
## Mouse or keys. UI only: using a recipe emits craft_requested and the world does the crafting.
## Recipes come from Crafting (data/recipes.json). The game keeps running while it is open.

signal toggled(open: bool)
signal craft_requested(recipe: Dictionary, times: int)

const TEXT_COLOR := Color("f4efe6")
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const LACKING_COLOR := Color("ff7a86")
const SHADOW_COLOR := Color(0.07, 0.04, 0.12, 0.9)
const LACKING_ALPHA := 0.38
const ALL := "All"
const MEALS := "Meals"    # they have rows of their own, by "shelf"
const LIST := Vector2(196, 206)   # at least; larger where the screen has room
const LARGEST := Vector2(364, 262)
const AROUND := Vector2(284, 62)  # px, everything beside and above the list
const CARD := 18          # px, a picture without a name
const WORDY := 90         # px, at least this much for one with its name
const HEADING := 52       # px, the name in front of a row of pictures
const PLACES: Array[String] = ["", "hand", "fire", "pot", "oven", "furnace", "anvil", "core_forge"]
const PLACE_NAMES: Array[String] = ["any", "your hands", "campfire", "pot", "oven", "furnace", "anvil", "ancient forge"]
const PLACE_ICONS: Array[String] = ["", "work_gloves", "campfire", "cooking_pot", "oven", "furnace", "anvil", "machine_heart"]
## The picture of each tab.
const TAB_ICONS := {ALL: "hammer", "Tools": "iron_pickaxe", "Build": "wall", "Weapons": "iron_sword", "Armour": "iron_chestplate",
	"Food": "cooked_meat", MEALS: "stew", "Camp": "campfire", "Materials": "iron_ingot", "Special": "raft"}
## How close you are to making something, and what the list calls it.
enum State { READY, STATION, MISSING, OWNED }
const STATES := ["You can make these now", "Only a place to work is missing", "Something is missing", "You have these already"]
const STATE_COLORS: Array[Color] = [Color("9be08a"), Color("ffd23c"), HINT_COLOR, HINT_COLOR]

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
var near_core_forge := Callable()
var across := 8           # pictures without a name in a row now

var _inventory: Inventory
var _tabs: Array[String] = []
var _tab := 0
var _place := 0           # which of PLACES the list is narrowed to
var _cards: Array[Dictionary] = []   # {"recipe", "button", "icon", "name", "tick", "frame", "state"}
var _states := {}         # recipe id -> State
var _stale := false       # something moved to another group since the list was built
var _chosen := {}         # the recipe on the right
var _before: Array[Dictionary] = []   # the recipes you came from by clicking on ingredients
var _stations := []       # what was nearby when the list was last drawn
var _tools := SlotTools.new()
var _details := CraftDetails.new(_tools)
var _root := Control.new()
var _search := LineEdit.new()
var _back := Button.new()
var _place_row := HBoxContainer.new()
var _names_button: Button
var _tab_row := VBoxContainer.new()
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

	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 5)
	body.add_child(halves)
	_tab_row.add_theme_constant_override("separation", 1)
	halves.add_child(_tab_row)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	halves.add_child(_scroll)
	_list.add_theme_constant_override("separation", 1)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	halves.add_child(VSeparator.new())
	_details.is_near = is_near
	_details.make.connect(func(recipe: Dictionary, times: int) -> void: craft_requested.emit(recipe, times))
	_details.look_up.connect(_follow)
	_details.kind_changed.connect(_refresh)
	_details.pin.connect(_pin)
	halves.add_child(_details)

	var foot := HBoxContainer.new()
	body.add_child(foot)
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count.clip_text = true
	foot.add_child(_count)
	foot.add_child(text(HINT_COLOR, "Click twice to craft   %s%s%s%s Choose   %s Craft   %s Close" % [
		Keybinds.name_of("move_up"), Keybinds.name_of("move_left"), Keybinds.name_of("move_down"), Keybinds.name_of("move_right"),
		Keybinds.name_of("interact"), Keybinds.name_of("craft")]))
	_root.add_child(_tools.tip)
	_root.resized.connect(_fit)
	_fit()


## As large as the screen has room for.
func _fit() -> void:
	var size := (_root.size - AROUND).clamp(LIST, LARGEST).floor()
	var other := size != _scroll.custom_minimum_size
	_scroll.custom_minimum_size = size
	across = int((size.x - HEADING - 8) / CARD)
	if other and is_open:
		_fill_list()


## Title, the way back, the places to work at, the search box and the close button.
func _build_top(body: Control) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 3)
	body.add_child(top)
	top.add_child(text(TITLE_COLOR, "CRAFTING"))
	_back.focus_mode = Control.FOCUS_NONE
	_back.icon = SlotTools.picture("left")
	_back.clip_text = true
	_back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back.pressed.connect(go_back)
	UiStyle.dress(_back, "button", "button_lit", "button_down", 3, 1)
	var room := HBoxContainer.new()   # keeps its width when there is no way back
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_child(_back)
	top.add_child(room)
	top.add_child(text(HINT_COLOR, "Made at"))
	_place_row.add_theme_constant_override("separation", 0)
	top.add_child(_place_row)
	for i in range(1, PLACES.size()):
		var button := _tools.button(_place_row, "box", func() -> String:
			return "Show everything again" if _place == i else "Show only what is made at: %s%s" % [PLACE_NAMES[i], "" if i == 1 or not is_near(PLACES[i]) else " (one is near you)"],
			func() -> void: set_place(0 if _place == i else i))
		button.icon = null
		button.custom_minimum_size = Vector2(18, 18)
		var picture := MenuParts.small_picture(Icons.texture(PLACE_ICONS[i]))
		picture.position = Vector2(1, 1)
		button.add_child(picture)
	_search.placeholder_text = "Search"
	_search.right_icon = SlotTools.picture("search")
	_search.context_menu_enabled = false
	_search.custom_minimum_size = Vector2(88, 0)
	_search.add_theme_stylebox_override("normal", UiStyle.box("field", 4, 1))
	_search.add_theme_stylebox_override("focus", UiStyle.box("focus", 4, 1))
	_search.text_changed.connect(_on_typed)
	_search.text_submitted.connect(func(_text: String) -> void: _search.release_focus())
	_search.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):  # Esc leaves the box, not the screen
			_search.text = ""
			_search.release_focus()
			_fill_list()
			_search.accept_event())
	top.add_child(_search)
	_names_button = _tools.button(top, "sort", func() -> String: return "Show names" if GameSettings.craft_pictures else "Show only pictures: more at a glance", func() -> void:
		show_names(GameSettings.craft_pictures)
		GameSettings.save())
	_tools.button(top, "close", func() -> String: return "Close", set_open.bind(false))


func setup(inventory: Inventory) -> void:
	_inventory = inventory
	_details.setup(inventory)
	_tabs.assign([ALL] + Crafting.tabs())
	for i in _tabs.size():
		_tab_row.add_child(MenuParts.rail_button(Icons.texture(TAB_ICONS.get(_tabs[i], "hammer")), _tabs[i], show_tab.bind(i)))
	_inventory.changed.connect(_refresh)
	show_names(not GameSettings.craft_pictures)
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
	_before.clear()
	if value:
		Crafting.forget_missing(_inventory)
		_fill_list()
		_details.show_recipe(_chosen)
	toggled.emit(value)


## Right click on a pot or an oven: what you can cook there.
func open_for(station: String) -> void:
	set_open(true)
	if is_open:
		_tab = 0
		set_place(PLACES.find(station))


func show_tab(index: int) -> void:
	if _tabs.is_empty():
		return
	_tab = posmod(index, _tabs.size())
	_search.text = ""
	_scroll.scroll_vertical = 0
	_fill_list()


## Lists with names and groups, or every picture at once.
func show_names(on: bool) -> void:
	GameSettings.craft_pictures = not on
	_names_button.icon = SlotTools.picture("all" if on else "sort")
	_fill_list()


func _on_typed(typed: String) -> void:
	if typed.strip_edges() != "":
		_tab = 0  # a search looks everywhere
	_fill_list()


## Only what is made at one of PLACES; 0 for everything.
func set_place(place: int) -> void:
	_place = place
	_scroll.scroll_vertical = 0
	_fill_list()


func choose(recipe: Dictionary) -> void:
	_chosen = recipe
	_details.show_recipe(recipe)
	_mark()


## A click on an ingredient or a station: to its recipe, and the way back stays open.
func _follow(item: String) -> void:
	var from := _chosen
	look_up(item)
	if _chosen != from:
		_before.append(from)
		_mark()


func go_back() -> void:
	if not _before.is_empty():
		_show(_before.pop_back())


## Shows how to make an item, if it can be made.
func look_up(item: String) -> void:
	var recipe := Sources.recipe_for(item)
	if recipe.is_empty():
		return
	for way in Crafting.ways(recipe):
		if item in Crafting.outputs(way):
			Crafting.pick_for(way, item, _inventory)
			break
	_show(recipe)


func _show(recipe: Dictionary) -> void:
	if not _cards.any(func(card: Dictionary) -> bool: return card["recipe"] == recipe):
		_place = 0
		show_tab(_tabs.find(recipe["tab"]))
	choose(recipe)
	for card in _cards:
		if card["recipe"] == recipe:
			_reveal.call_deferred(card["button"])


## Later, when the list has its size; it may have been built again by then.
func _reveal(button: Variant) -> void:
	if is_instance_valid(button) and _list.is_ancestor_of(button):
		_scroll.ensure_control_visible(button)


func _on_card(recipe: Dictionary) -> void:
	_before.clear()
	if recipe != _chosen:
		choose(recipe)
	else:
		_mark()


## Keeps a recipe on the screen while you play (pinned_recipe.gd), or takes it off.
func _pin(recipe: Dictionary) -> void:
	GameState.pinned = "" if GameState.pinned == recipe["id"] else String(recipe["id"])
	_details.refresh()


# --- The list ---------------------------------------------------------------------------

## Every word must be in the name of what it makes, an ingredient, its tab or its station.
func _wanted(recipe: Dictionary) -> bool:
	var near: String = recipe.get("near", "")
	if _tab > 0 and recipe["tab"] != _tabs[_tab]:
		return false
	if recipe["tab"] == MEALS and GameSettings.craft_pictures and _shows_everything():
		return false
	if _place > 0 and PLACES[_place] != (near if near != "" else "hand"):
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


## Nothing narrows the list down.
func _shows_everything() -> bool:
	return _tab == 0 and _place == 0 and _search.text.strip_edges() == ""


func _can_make(recipe: Dictionary) -> bool:
	return state_of(recipe) == State.READY


## The best that any way of making it allows.
func state_of(recipe: Dictionary) -> State:
	if Crafting.is_capped(recipe, _inventory):
		return State.OWNED
	var best := State.MISSING
	for way in Crafting.ways(recipe):
		if Crafting.can_craft(way, _inventory):
			if _stations.is_empty() or way.get("near", "") == "" or _stations[CraftDetails.STATIONS.keys().find(way["near"])]:
				return State.READY
			best = State.STATION
	return best


## Looks at every recipe once, for the groups and for the numbers on the left.
func _look() -> void:
	_stations = _nearby()
	_states.clear()
	var ready := {}
	for recipe in Crafting.listed():
		var state := state_of(recipe)
		_states[recipe["id"]] = state
		if state == State.READY:
			ready[recipe["tab"]] = int(ready.get(recipe["tab"], 0)) + 1
			ready[ALL] = int(ready.get(ALL, 0)) + 1
	for i in _tab_row.get_child_count():
		MenuParts.set_badge(_tab_row.get_child(i), str(ready.get(_tabs[i], "")))


## [name, colour, recipes] for each group, in the order they are shown.
func _groups(found: Array[Dictionary]) -> Array:
	var out := []
	if GameSettings.craft_pictures:   # by kind, so that everything keeps its place
		var key := "shelf" if _tabs[_tab] == MEALS else "tab"
		for recipe in found:
			if not out.any(func(group: Array) -> bool: return group[0] == recipe[key]):
				out.append([recipe[key], HINT_COLOR, found.filter(func(r: Dictionary) -> bool: return r.get(key, "") == recipe[key])])
		out.sort_custom(func(a: Array, b: Array) -> bool: return _tabs.find(a[0]) < _tabs.find(b[0])) if key == "tab" else null
		return out
	for state: int in STATES.size():
		var here := found.filter(func(r: Dictionary) -> bool: return _states[r["id"]] == state)
		if not here.is_empty():
			out.append(["%s (%d)" % [STATES[state], here.size()], STATE_COLORS[state], here])
	return out


## Builds the list again. Only for a new tab, search or filter, or when the mouse is elsewhere,
## so that nothing moves away under it while you craft.
func _fill_list() -> void:
	if not is_open or _inventory == null:
		return
	_look()
	_stale = false
	for i in _tab_row.get_child_count():
		MenuParts.light_rail(_tab_row.get_child(i), i == _tab)
	for i in _place_row.get_child_count():
		UiStyle.dress(_place_row.get_child(i), "button_lit" if i + 1 == _place else "slot", "button_lit", "button_down", 1, 1)
		_place_row.get_child(i).get_child(0).modulate.a = 1.0 if _place in [0, i + 1] else 0.5
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_cards.clear()
	var found: Array[Dictionary] = []
	found.assign(Crafting.listed().filter(_wanted))
	for group: Array in _groups(found):
		var into: Control = _list
		var grid := GridContainer.new()
		grid.columns = across
		for side in ["h_separation", "v_separation"]:
			grid.add_theme_constant_override(side, 0)
		if GameSettings.craft_pictures:
			into = HBoxContainer.new()
			into.add_theme_constant_override("separation", 0)
			_list.add_child(into)
			var heading := text(group[1], group[0])
			heading.custom_minimum_size = Vector2(HEADING, CARD)
			into.add_child(heading)
		else:
			_list.add_child(MenuParts.heading(group[0], group[1]))
			grid.columns = maxi(1, int((_scroll.custom_minimum_size.x - 8) / WORDY))
		into.add_child(grid)
		for recipe: Dictionary in group[2]:
			_add_card(grid, recipe, not GameSettings.craft_pictures)
	if found.is_empty():
		_list.add_child(text(LACKING_COLOR, "Nothing like that. Look for a thing or what it is made of" if _search.text != "" else "Nothing here"))
	elif not _chosen in found:
		choose(_cards[0]["recipe"])
	_refresh()


func _add_card(grid: GridContainer, recipe: Dictionary, named: bool) -> void:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(floorf((_scroll.custom_minimum_size.x - 8) / grid.columns) if named else float(CARD), CARD)
	button.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.double_click and click.button_index == MOUSE_BUTTON_LEFT:
			_details.press_craft.call_deferred())
	button.button_down.connect(_on_card.bind(recipe))
	grid.add_child(button)
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 1)
	line.add_theme_constant_override("separation", 3)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(line)
	var icon := icon_rect()
	line.add_child(icon)
	var label := text()
	label.visible = named
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
	_cards.append({"recipe": recipe, "button": button, "icon": icon, "name": label, "tick": tick, "frame": frame, "state": _states[recipe["id"]]})


## Updates pictures, colours and numbers in place.
func _refresh() -> void:
	if not is_open or _inventory == null:
		return
	_look()
	for card in _cards:
		var recipe: Dictionary = card["recipe"]
		var state: State = _states[recipe["id"]]
		_stale = _stale or state != card["state"]
		var made := Crafting.output_id(recipe, _inventory)
		card["icon"].texture = Icons.texture(made)
		card["name"].text = ItemDefs.display_name(made)
		card["tick"].visible = state == State.OWNED
		card["icon"].modulate.a = LACKING_ALPHA if state == State.MISSING else 1.0
		card["name"].modulate.a = 0.65 if state == State.MISSING else 1.0
		if card.get("dressed", -1) != state:
			card["dressed"] = state
			UiStyle.dress(card["button"], "button" if state == State.READY else "slot", "button_lit", "button_down", 0, 0)
	_count.text = "Bright: you can make it" if GameSettings.craft_pictures else ""
	_mark()
	_details.refresh()


func _mark() -> void:
	for card in _cards:
		card["frame"].visible = card["recipe"] == _chosen
	_back.visible = not _before.is_empty()
	if _back.visible:
		_back.text = "Back to " + Crafting.display_name(_before[-1], _inventory).to_lower()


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
	if _stale and not GameSettings.craft_pictures and not _scroll.get_global_rect().has_point(at):
		var down := _scroll.scroll_vertical
		_fill_list()
		_scroll.set_deferred("scroll_vertical", down)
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
