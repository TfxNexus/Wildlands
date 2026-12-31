class_name StoresPage
extends VBoxContainer
## Everything in the chests of a settlement at a glance (3.0, D-140), with a filter for each kind
## and a search box. A click on something locks it: settlers don't use it up. On the page of a
## settlement (settlement_menu.gd).

const WIDE := 290
const ACROSS := 14
const HIGH := 122
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const LOCK: Array[String] = [".###.", ".#.#.", "#####", "#####", "#####"]

var town := Settlement.NONE

var _world: Node2D
var _search := LineEdit.new()
var _filters := {}            # kind -> Button
var _filter := StoreRules.ANY
var _grid := GridContainer.new()
var _slots := {}              # item id -> Button
var _about := CraftMenu.text(HINT_COLOR)
var _total := CraftMenu.text(HINT_COLOR)
var _none := CraftMenu.text(HINT_COLOR)
var _over := ""               # the item under the mouse
var _filter_over := ""


func _init(world: Node2D) -> void:
	_world = world
	add_theme_constant_override("separation", 3)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 1)
	add_child(top)
	for kind: Dictionary in StoreRules.kinds():
		if kind["id"] == StoreRules.MINE:
			continue
		var made := Button.new()
		made.icon = Icons.texture(kind["icon"])
		made.toggle_mode = true
		made.focus_mode = Control.FOCUS_NONE
		made.custom_minimum_size = Vector2(22, 20)
		made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiStyle.dress(made, "button", "button_lit", "button_down", 2, 1)
		made.pressed.connect(func() -> void:
			_filter = kind["id"]
			refresh())
		made.mouse_entered.connect(func() -> void:
			_filter_over = kind["id"]
			_tell())
		made.mouse_exited.connect(func() -> void:
			_filter_over = ""
			_tell())
		top.add_child(made)
		_filters[kind["id"]] = made
	_search.placeholder_text = "Search"
	_search.context_menu_enabled = false
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_text: String) -> void: refresh())
	_search.text_submitted.connect(func(_text: String) -> void: _search.release_focus())
	top.add_child(_search)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(WIDE, HIGH)
	add_child(scroll)
	_grid.columns = ACROSS
	_grid.add_theme_constant_override("h_separation", 0)
	_grid.add_theme_constant_override("v_separation", 0)
	scroll.add_child(_grid)
	_none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_none.custom_minimum_size.x = WIDE
	add_child(_none)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_about.custom_minimum_size = Vector2(WIDE, 20)
	add_child(_about)
	add_child(_total)


## The search box has the keyboard. Esc should then leave the box, not the page.
func is_typing() -> bool:
	return _search.has_focus()


func stop_typing(empty: bool) -> void:
	if empty:
		_search.text = ""
	if _search.is_inside_tree():
		_search.release_focus()


func is_over_search(at: Vector2) -> bool:
	return _search.get_global_rect().has_point(at)


func refresh() -> void:
	var there: Dictionary = _world.settlers.everything(town)
	var ids := there.keys().filter(func(id: String) -> bool:
		return (_filter == StoreRules.ANY or StoreRules.kind_of(id) == _filter) \
			and (_search.text.strip_edges() == "" or (ItemDefs.display_name(id) + " " + ItemDefs.group(id) + " " + id).containsn(_search.text.strip_edges())))
	ids.sort_custom(func(a: String, b: String) -> bool:
		return there[a] > there[b] if there[a] != there[b] else a < b)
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
		(_slots[id].get_node("Count") as Label).text = short(there[id]) if there[id] > 1 else ""
		(_slots[id].get_node("Lock") as Control).visible = StoreRules.is_kept(id)
	for id: String in _filters:
		(_filters[id] as Button).set_pressed_no_signal(id == _filter)
	_none.visible = ids.is_empty()
	_none.text = "Nothing like that in the chests" if not there.is_empty() else "The chests on your land are empty, or there are none yet"
	_grid.get_parent().visible = not ids.is_empty()
	_tell()


func _make_slot(id: String) -> Button:
	var slot := Hud.make_slot()
	var lock := Control.new()
	lock.name = "Lock"
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock.draw.connect(func() -> void:
		lock.draw_rect(Rect2(1, 1, 7, 7), Color("1a1020"))
		for y in LOCK.size():
			for x in LOCK[y].length():
				if LOCK[y][x] == "#":
					lock.draw_rect(Rect2(2 + x, 2 + y, 1, 1), Color("ffd23c")))
	slot.add_child(lock)
	slot.pressed.connect(func() -> void:
		StoreRules.keep(id, not StoreRules.is_kept(id))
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


## 1240 is 1.2k, so that it fits.
static func short(many: int) -> String:
	return str(many) if many < 1000 else "%.1fk" % (many / 1000.0) if many < 10000 else "%dk" % (many / 1000)


func _tell() -> void:
	_about.add_theme_color_override("font_color", TITLE_COLOR if _over != "" or _filter_over != "" else HINT_COLOR)
	if _over != "":
		_about.text = "%s: %d. %s" % [ItemDefs.display_name(_over), int(_world.settlers.everything(town).get(_over, 0)),
			"Locked, settlers leave it alone. Click to let them use it" if StoreRules.is_kept(_over) else "Click to lock it, then settlers don't use it up"]
	elif _filter_over != "":
		_about.text = "Show: %s" % String(StoreRules.kind(_filter_over)["name"]).to_lower()
	else:
		_about.text = "Click something to lock it: settlers won't use it up. In a chest, the chest button at the top says what goes into it"
	var stores: Array = _world.settlers.town_of(town)["stores"]
	var full := 0
	for cell: Vector2i in stores:
		full += GameState.storage.get(cell, []).filter(func(slot: Variant) -> bool: return slot != null).size()
	_total.text = "%d %s, %d of %d slots used, %d locked" % [stores.size(), "chest" if stores.size() == 1 else "chests", full, stores.size() * ChestSlots.SIZE, GameState.kept_items.size()]
