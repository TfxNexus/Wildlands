class_name CraftMenu
extends CanvasLayer
## Crafting window (toggle with C). UI only: using a recipe emits craft_requested
## and the world does the crafting. Recipes come from Crafting (data/recipes.json).
## The game keeps running while the menu is open.

signal toggled(open: bool)
signal craft_requested(recipe: Dictionary)

const ICONS_PATH := "res://assets/art/pack/icons.png"
const PANEL_PATH := "res://assets/art/ui_panel.png"
const ICON := 16
const NAME_WIDTH := 76
const TEXT_COLOR := Color("f4efe6")
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const LACKING_COLOR := Color("ff7a86")
const SHADOW_COLOR := Color(0.07, 0.04, 0.12, 0.9)
const SELECT_COLOR := Color(1, 1, 1, 0.16)
const UNAFFORDABLE_ALPHA := 0.4

var is_open := false
## Set to false (e.g. when the player is dead) to stop the menu from opening.
var enabled := true
## Returns true when the player stands by a campfire (set by the world).
var near_fire := Callable()
## The same for a furnace.
var near_furnace := Callable()
var near_anvil := Callable()

var _inventory: Inventory
var _recipes: Array[Dictionary] = []
var _selected := 0
var _tabs: Array[String] = []
var _tab := 0
var _tab_row := HBoxContainer.new()
var _note: Label
var _stats: Label  # what the chosen recipe makes
var _fire_was := false
var _furnace_was := false
var _anvil_was := false
var _icons: Texture2D = load(ICONS_PATH)
var _icon_cache := {}
var _root := Control.new()
var _list := VBoxContainer.new()


func _ready() -> void:
	layer = 11
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Hud.make_theme()
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(8))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)
	var title := _label("CRAFTING", TITLE_COLOR)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	_tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_tab_row.add_theme_constant_override("separation", 10)
	vb.add_child(_tab_row)
	_list.add_theme_constant_override("separation", 2)
	vb.add_child(_list)
	_stats = _label("", TITLE_COLOR)
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats.custom_minimum_size = Vector2(220, 0)
	vb.add_child(_stats)
	_note = _label("", LACKING_COLOR)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_note)
	vb.add_child(_label("%s/%s Tab  %s/%s Pick  %s Craft  %s Close" % [Keybinds.name_of("move_left"), Keybinds.name_of("move_right"), Keybinds.name_of("move_up"), Keybinds.name_of("move_down"), Keybinds.name_of("interact"), Keybinds.name_of("craft")], HINT_COLOR))


func setup(inventory: Inventory) -> void:
	_inventory = inventory
	_tabs.assign(Crafting.tabs())
	_inventory.changed.connect(_refresh)
	show_tab(0)


## Shows one tab of recipes.
func show_tab(index: int) -> void:
	if _tabs.is_empty():
		return
	_tab = posmod(index, _tabs.size())
	_recipes = Crafting.recipes().filter(func(r: Dictionary) -> bool: return r.get("tab", "") == _tabs[_tab])
	_selected = 0
	_refresh()


func _process(_delta: float) -> void:
	if is_open and (_by_fire() != _fire_was or _by_furnace() != _furnace_was or _by_anvil() != _anvil_was):
		_refresh()


func _by_fire() -> bool:
	return near_fire.is_valid() and near_fire.call()


func _by_furnace() -> bool:
	return Crafting.costless or (near_furnace.is_valid() and near_furnace.call())


func _by_anvil() -> bool:
	return Crafting.costless or (near_anvil.is_valid() and near_anvil.call())


## False if the recipe needs a fire, furnace or anvil that is not here.
func _station_ok(recipe: Dictionary) -> bool:
	match String(recipe.get("near", "")):
		"fire": return _by_fire()
		"furnace": return _by_furnace()
		"anvil": return _by_anvil()
	return true


func set_open(value: bool) -> void:
	if value == is_open or (value and not enabled):
		return
	is_open = value
	_root.visible = value
	if value:
		_refresh()
	toggled.emit(value)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("craft"):
		set_open(not is_open)
	elif not is_open:
		return
	elif event.is_action_pressed("ui_cancel"):
		set_open(false)
	elif event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
		show_tab(_tab - 1)
	elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
		show_tab(_tab + 1)
	elif event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		_move_selection(-1)
	elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		_move_selection(1)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		if not _recipes.is_empty():
			craft_requested.emit(_recipes[_selected])
	else:
		return
	get_viewport().set_input_as_handled()


func _move_selection(step: int) -> void:
	if _recipes.is_empty():
		return
	_selected = posmod(_selected + step, _recipes.size())
	_refresh()


# --- Building the list --------------------------------------------------------

func _refresh() -> void:
	if not is_open or _inventory == null:
		return
	_fire_was = _by_fire()
	_furnace_was = _by_furnace()
	_anvil_was = _by_anvil()
	for child in _tab_row.get_children():
		_tab_row.remove_child(child)
		child.queue_free()
	for i in _tabs.size():
		_tab_row.add_child(_label(_tabs[i].to_upper(), TITLE_COLOR if i == _tab else HINT_COLOR.darkened(0.35)))
	_note.visible = not _recipes.all(_station_ok)
	var missing := _recipes.filter(func(r: Dictionary) -> bool: return not _station_ok(r))
	if not missing.is_empty():
		_note.text = {"furnace": "Needs a furnace nearby", "anvil": "Metal gear needs an anvil nearby"} \
			.get(missing[0].get("near", ""), "Needs a campfire nearby")
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_stats.text = "" if _recipes.is_empty() else ", ".join(ItemStats.lines(Crafting.output_id(_recipes[_selected])))
	if _recipes.is_empty():
		_list.add_child(_label("No recipes", LACKING_COLOR))
		return
	for i in _recipes.size():
		_list.add_child(_make_row(_recipes[i], i == _selected))


func _make_row(recipe: Dictionary, selected: bool) -> Control:
	var row := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = SELECT_COLOR if selected else Color(0, 0, 0, 0)
	sb.content_margin_left = 3
	sb.content_margin_right = 3
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	row.add_theme_stylebox_override("panel", sb)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	row.add_child(hb)
	hb.add_child(_icon_rect(ItemDefs.icon_index(Crafting.output_id(recipe))))
	var item_name := _label(Crafting.display_name(recipe))
	item_name.custom_minimum_size = Vector2(NAME_WIDTH, 0)
	hb.add_child(item_name)
	if Crafting.is_capped(recipe, _inventory):
		hb.add_child(_label("Owned", HINT_COLOR))
	else:
		var inputs: Dictionary = recipe["inputs"]
		for id in inputs:
			var need := int(inputs[id])
			var have := Crafting.have(String(id), _inventory)
			hb.add_child(_icon_rect(ItemDefs.icon_index(String(id))))
			hb.add_child(_label("%d/%d" % [have, need], LACKING_COLOR if have < need else TEXT_COLOR))
	var possible: bool = Crafting.can_craft(recipe, _inventory) and _station_ok(recipe)
	row.modulate.a = 1.0 if possible else UNAFFORDABLE_ALPHA
	return row


func _icon_rect(index: int) -> TextureRect:
	if not _icon_cache.has(index):
		var a := AtlasTexture.new()
		a.atlas = _icons
		a.region = Rect2(index * ICON, 0, ICON, ICON)
		_icon_cache[index] = a
	var tr := TextureRect.new()
	tr.texture = _icon_cache[index]
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _label(text: String, color: Color = TEXT_COLOR) -> Label:
	var l := Label.new()
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", SHADOW_COLOR)
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
