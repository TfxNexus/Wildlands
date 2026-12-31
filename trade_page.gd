class_name TradePage
extends VBoxContainer
## The trade routes of a settlement (3.0, D-143): what is under way, and a second view where you
## choose a place, by road or by boat, and what goes there and comes back. On the page of a
## settlement (settlement_menu.gd). The rules are in trade.gd.

const WIDE := 290
const ACROSS := 14
const HIGH := 54.0              # two and a half rows of goods, so you see that there are more
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const GOOD := Color("9fe08a")
const BAD := Color("ff9a86")

var town := Settlement.NONE

var _world: Node2D
var _list := VBoxContainer.new()
var _rows := VBoxContainer.new()
var _about := CraftMenu.text(HINT_COLOR)
var _new: Button
var _made_of := []              # what the rows were made for
var _states: Array[Label] = []

var _edit := VBoxContainer.new()
var _editing := {}              # the route being changed, {} for a new one
var _is_open := false           # the second view
var _to := Settlement.NONE
var _by := "road"
var _picked := {"out": [] as Array, "back": [] as Array}
var _side := "out"
var _place := CraftMenu.text(TITLE_COLOR)
var _far := CraftMenu.text(HINT_COLOR)
var _arrows: Array[Button] = []
var _means := {}                # "road", "boat" -> Button
var _news := CraftMenu.text(HINT_COLOR)
var _sides := {}                # "out", "back" -> Button
var _grid := GridContainer.new()
var _slots := {}                # item id -> Button
var _hint := CraftMenu.text(HINT_COLOR)
var _over := ""
var _go: Button


func _init(world: Node2D) -> void:
	_world = world
	add_theme_constant_override("separation", 3)
	_list.add_theme_constant_override("separation", 3)
	add_child(_list)
	_rows.add_theme_constant_override("separation", 2)
	_list.add_child(_rows)
	_wrap(_about, 0)
	_list.add_child(_about)
	_new = _button(_list, "New route", func() -> void: _open({}))
	_edit.add_theme_constant_override("separation", 2)
	add_child(_edit)

	var top := _line(_edit)
	_arrows.append(_button(top, "<", _turn.bind(-1)))
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	for label: Label in [_place, _far]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		names.add_child(label)
	_arrows.append(_button(top, ">", _turn.bind(1)))
	var by := _line(_edit)
	for id: String in ["road", "boat"]:
		var made := _button(by, "", func() -> void:
			_by = id
			refresh())
		made.toggle_mode = true
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		made.icon = Discoveries.picture_of(Trade.ICONS[id])
		_means[id] = made
	_wrap(_news, 0)
	_edit.add_child(_news)
	var sides := _line(_edit)
	for id: String in ["out", "back"]:
		var made := _button(sides, "", func() -> void:
			_side = id
			_over = ""
			refresh())
		made.toggle_mode = true
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		made.custom_minimum_size.y = 22
		made.draw.connect(_draw_side.bind(made, id))
		_sides[id] = made
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(WIDE, HIGH)
	_edit.add_child(scroll)
	_grid.columns = ACROSS
	_grid.add_theme_constant_override("h_separation", 0)
	_grid.add_theme_constant_override("v_separation", 0)
	scroll.add_child(_grid)
	_wrap(_hint, 20)
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_edit.add_child(_hint)
	var end := _line(_edit)
	_go = _button(end, "", _on_go)
	_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(end, "Back", leave)


static func _wrap(label: Label, high: float) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDE, high)


static func _line(into: Control) -> HBoxContainer:
	var made := HBoxContainer.new()
	made.add_theme_constant_override("separation", 2)
	into.add_child(made)
	return made


static func _button(into: Control, text: String, action: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(action)
	into.add_child(made)
	return made


## Back to the list.
func leave() -> void:
	_is_open = false
	_made_of = []
	refresh()


func refresh() -> void:
	if not GameState.settlements.has(town):
		return
	if _is_open and not Trade.is_place(_to):
		_is_open = false
	_list.visible = not _is_open
	_edit.visible = _is_open
	if _is_open:
		_show_edit()
	else:
		_show_list()


# --- What is under way -----------------------------------------------------------------------------

func _show_list() -> void:
	var routes := Trade.routes_of(town)
	var now := routes.map(func(route: Dictionary) -> Array: return [route["id"], route["to"], route["by"], route["out"].duplicate(), route["back"].duplicate()])
	if now != _made_of or _states.size() != routes.size():
		_made_of = now
		_states.clear()
		for old in _rows.get_children():
			_rows.remove_child(old)
			old.queue_free()
		for route: Dictionary in routes:
			_add_row(route)
	for i in routes.size():
		var waits: bool = routes[i]["why"] != "" and int(routes[i]["leg"]) == Trade.HOME
		_states[i].text = Trade.status(routes[i])
		_states[i].add_theme_color_override("font_color", BAD if waits else HINT_COLOR)
		_states[i].tooltip_text = _states[i].text
	var most := Trade.room(town)
	_new.visible = most > 0
	_new.disabled = routes.size() >= most
	if most == 0:
		_about.text = "Trade begins with a town. Then carts and boats bring goods to your other settlements, and swap them in villages you know."
	elif routes.is_empty():
		_about.text = "No routes yet. A cart needs a trading post on your land, a boat needs a boat landing by the water. You find both in crafting, tab Build."
	else:
		_about.text = "%d of %d routes. They take at most half of what the chests have, and nothing you locked under Stores." % [routes.size(), most]


func _add_row(route: Dictionary) -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box("tray", 4, 2))
	_rows.add_child(frame)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	frame.add_child(line)
	var icon := TextureRect.new()
	icon.texture = Discoveries.picture_of(Trade.ICONS[route["by"]])
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	line.add_child(icon)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	var first := HBoxContainer.new()
	first.add_theme_constant_override("separation", 3)
	words.add_child(first)
	first.add_child(CraftMenu.text(TITLE_COLOR, Trade.name_of(route["to"])))
	for id: String in route["out"]:
		first.add_child(_small(id))
	first.add_child(CraftMenu.text(HINT_COLOR, "for" if not Trade.is_own(route["to"]) else "there, back" if not route["back"].is_empty() else ""))
	for id: String in route["back"]:
		first.add_child(_small(id))
	var state := CraftMenu.text(HINT_COLOR)
	state.clip_text = true
	state.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	state.mouse_filter = Control.MOUSE_FILTER_PASS
	words.add_child(state)
	_states.append(state)
	_button(line, "Change", _open.bind(route)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var stop := _button(line, "End", func() -> void:
		_world.trade.end(route)
		refresh())
	stop.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stop.tooltip_text = "What it carries comes back to you"


static func _small(id: String) -> TextureRect:
	var made := TextureRect.new()
	made.texture = Icons.texture(id)
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.custom_minimum_size = Vector2(16, 16)
	made.tooltip_text = ItemDefs.display_name(id)
	return made


# --- Choosing -------------------------------------------------------------------------------------------

func _open(route: Dictionary) -> void:
	var places := Trade.places_for(town)
	if route.is_empty() and places.is_empty():
		_about.text = "You know no village near enough, and have no other settlement. Walk about and find one: it goes on your map."
		return
	_editing = route
	_is_open = true
	_side = "out"
	_over = ""
	_to = route.get("to", places[0] if not places.is_empty() else Settlement.NONE)
	_by = route.get("by", "road")
	_picked = {"out": route.get("out", []).duplicate(), "back": route.get("back", []).duplicate()}
	if route.is_empty():
		_choose_means()
	refresh()


## Starts with what you have: a landing and no post means by boat.
func _choose_means() -> void:
	if Trade.stand(town, "road") == Settlement.NONE and Trade.stand(town, "boat") != Settlement.NONE:
		_by = "boat"


func _turn(way: int) -> void:
	var places := Trade.places_for(town)
	_to = places[posmod(places.find(_to) + way, places.size())]
	_picked["back"] = []
	_picked["out"] = _picked["out"].filter(func(id: String) -> bool: return Trade.fits(id, _to))
	refresh()


## What there is to choose from on this side: id -> how many, or -1 for as many as they can carry.
func _choices() -> Dictionary:
	var out := {}
	if _side == "back" and not Trade.is_own(_to):
		for id: String in Trade.goods(_to):
			out[id] = -1
		return out
	var there: Dictionary = _world.settlers.stock(town if _side == "out" else _to)
	for id: String in there:
		if Trade.fits(id, _to):
			out[id] = there[id]
	for id: String in _picked[_side]:
		if not out.has(id):
			out[id] = 0
	return out


func _show_edit() -> void:
	var places := Trade.places_for(town)
	for arrow in _arrows:
		arrow.disabled = places.size() < 2 or not _editing.is_empty()
	_place.text = Trade.name_of(_to)
	var away := roundi((Levels.flat(_to) - Levels.flat(town)).length() / 10.0) * 10
	_far.text = "%s, %d tiles away" % ["Yours" if Trade.is_own(_to) else "Pays a quarter more: %s" % String(StoreRules.kind(Trade.loves(_to))["name"]).to_lower(), away]
	var way: TradeWays.Way = null
	for id: String in _means:
		var button: Button = _means[id]
		var says := "By cart" if id == "road" else "By boat"
		if _world.trade.problem(town, _to, id) == "":
			var found: TradeWays.Way = _world.trade.way(town, _to, id)
			says += ": %s" % ("looking" if found.state == "" else "no way" if found.state == "none" else Trade.short_time(found.time))
			if id == _by:
				way = found
		button.text = says
		button.set_pressed_no_signal(id == _by)
	var why: String = _world.trade.problem(town, _to, _by)
	if why == "" and way.state == "none":
		why = "There is water in between. Fill a narrow part with earth, or go by boat" if _by == "road" else "The water here doesn't lead there"
	if why != "":
		_news.text = why
	elif way.state == "":
		_news.text = "Looking for a way ..."
	else:
		_news.text = "%d of each kind on a trip. " % int(Trade.data()["carry"][_by]) + ("Boats need no road" if _by == "boat" else "%d%% of the way is road. More of it makes them faster" % roundi(way.road * 100.0))
	_news.add_theme_color_override("font_color", BAD if why != "" else HINT_COLOR)
	for id: String in _sides:
		(_sides[id] as Button).set_pressed_no_signal(id == _side)
		(_sides[id] as Button).queue_redraw()
	_fill_grid()
	_tell()
	_go.text = "Send it off" if _editing.is_empty() else "Keep these changes"
	var needs := "" if why != "" or way.state == "found" else "wait"
	_go.disabled = why != "" or needs != "" or not _is_enough()
	if why == "" and not _is_enough():
		_go.text = "Choose what to send" if _picked["out"].is_empty() else "Now choose what to bring back"


## Something to carry; a village wants to give something back.
func _is_enough() -> bool:
	if Trade.is_own(_to):
		return not _picked["out"].is_empty() or not _picked["back"].is_empty()
	return not _picked["out"].is_empty() and not _picked["back"].is_empty()


func _fill_grid() -> void:
	var there := _choices()
	var ids := there.keys()
	if there.values().all(func(many: int) -> bool: return many >= 0):
		ids.sort_custom(func(a: String, b: String) -> bool: return there[a] > there[b] if there[a] != there[b] else a < b)
	if ids != _slots.keys():
		_over = ""
		for old in _grid.get_children():
			_grid.remove_child(old)
			old.queue_free()
		_slots.clear()
		for id: String in ids:
			_slots[id] = _make_slot(id)
	for id: String in ids:
		Hud.fill_slot(_slots[id], [id, 1])
		(_slots[id].get_node("Count") as Label).text = StoresPage.short(there[id]) if there[id] >= 0 else ""
		Hud.mark_slot(_slots[id], id in _picked[_side])


func _make_slot(id: String) -> Button:
	var slot := Hud.make_slot()
	slot.pressed.connect(func() -> void:
		var chosen: Array = _picked[_side]
		if id in chosen:
			chosen.erase(id)
		else:
			if chosen.size() >= int(Trade.data()["kinds"]):
				chosen.pop_front()
			chosen.append(id)
		refresh())
	slot.mouse_entered.connect(func() -> void:
		_over = id
		_tell())
	slot.mouse_exited.connect(func() -> void:
		if _over == id:
			_over = ""
			_tell())
	_grid.add_child(slot)
	return slot


## "They take", and pictures of what you chose.
func _draw_side(button: Button, id: String) -> void:
	var font := get_theme_default_font()
	var words := "Send" if id == "out" else "Bring back"
	button.draw_string(font, Vector2(6, 14), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, TITLE_COLOR if id == _side else Color.WHITE)
	var at := 6.0 + font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 8.0
	for i in int(Trade.data()["kinds"]):
		var box := Rect2(at + i * 21.0, 2, 18, 18)
		button.draw_rect(box, Color(0.08, 0.05, 0.1, 0.55))
		if i < _picked[id].size():
			button.draw_texture_rect(Icons.texture(_picked[id][i]), Rect2(box.position + Vector2(1, 1), Vector2(16, 16)), false)


func _tell() -> void:
	var village := not Trade.is_own(_to)
	_hint.add_theme_color_override("font_color", TITLE_COLOR if _over != "" else HINT_COLOR)
	if _over != "":
		_hint.text = ItemDefs.display_name(_over)
		if village:
			_hint.text += ". They pay %s for one" % _price(Trade.pays(_to, _over)) if _side == "out" else ". They ask %s for one" % _price(Trade.asks(_over))
		_hint.text += ". Click to leave it out" if _over in _picked[_side] else ". Click to choose it"
	elif _slots.is_empty():
		_hint.text = "The chests there have nothing a cart can take" if _side == "back" else "Your chests have nothing they want"
	elif village and _side == "out":
		_hint.text = "Choose up to 3 things to sell. They take along just as much as pays for what you want back"
	elif village:
		_hint.text = "Choose up to 3 things to buy with it"
	else:
		_hint.text = "Choose up to 3 things that go %s" % ("there" if _side == "out" else "back to %s" % Trade.name_of(town))


static func _price(worth: float) -> String:
	return str(snappedf(worth, 0.1)).trim_suffix(".0")


func _on_go() -> void:
	var way: TradeWays.Way = _world.trade.way(town, _to, _by)
	if way.state != "found":
		return
	if _editing.is_empty():
		if Trade.routes_of(town).size() < Trade.room(town):
			_world.trade.begin(town, _to, _by, way, _picked["out"], _picked["back"])
			_world.audio.play("chime")
	else:
		_editing["out"] = _picked["out"].duplicate()
		_editing["back"] = _picked["back"].duplicate()
		if _editing["by"] != _by:   # the other one sets out from home
			var new_one: Dictionary = _world.trade.begin(town, _to, _by, way, _picked["out"], _picked["back"])
			new_one["trips"] = _editing["trips"]
			new_one["credit"] = _editing["credit"]
			_world.trade.end(_editing)
		_editing["why"] = ""
	leave()
