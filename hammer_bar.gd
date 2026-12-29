class_name HammerBar
extends VBoxContainer
## What the hammer builds (2.6): a row of shapes, a row of materials, the price and a short hint.
## Shown above the hotbar while you hold it. Click a picture, or use the keys.

const PLAIN := Color("cfc4e0")
const SHORT := Color("ff8a7a")

var _world: Node2D
var _hammer: Hammer
var _shapes := {}      # shape -> Button
var _kinds := {}       # material -> Button
var _tabs: Array[Button] = []   # house, furniture
var _page_key := Label.new()
var _title := Label.new()
var _hint := Label.new()
var _shape_key := Label.new()   # the key beside each row
var _kind_key := Label.new()
var _shown := []


func _init(world: Node2D) -> void:
	_world = world
	_hammer = world.building.hammer
	add_theme_constant_override("separation", 1)
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _ready() -> void:
	for label: Label in [_title, _hint]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		label.add_theme_stylebox_override("normal", UiStyle.box("chip", 4, 1))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
	_hint.add_theme_color_override("font_color", PLAIN)
	var tabs := HBoxContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tabs.add_theme_constant_override("separation", 2)
	for i in 2:
		var tab := Button.new()
		tab.text = ["House", "Furniture"][i]
		tab.focus_mode = Control.FOCUS_NONE
		tab.pressed.connect(func() -> void:
			if (_hammer.page() == Hammer.FURNITURE) != (i == 1):
				_hammer.turn_page())
		tabs.add_child(tab)
		_tabs.append(tab)
	_page_key.add_theme_color_override("font_color", Color("ffd870"))
	tabs.add_child(_page_key)
	add_child(tabs)
	var row := _tray(_shape_key)
	for shape: String in Hammer.COST.keys() + Hammer.FURNITURE.keys():
		var slot := Hud.make_slot()
		slot.tooltip_text = "%s\n%s" % ["Upper floor" if shape == Hammer.STOREY else shape.capitalize(), hint_of(shape)]
		slot.pressed.connect(func() -> void: _hammer.pick_shape(shape))
		row.add_child(slot)
		_shapes[shape] = slot
	row = _tray(_kind_key)
	for kind: String in Hammer.RAW:
		var slot := Hud.make_slot()
		slot.tooltip_text = ItemDefs.display_name(Hammer.RAW[kind])
		slot.pressed.connect(func() -> void: _hammer.pick_kind(kind))
		row.add_child(slot)
		_kinds[kind] = slot
	visible = false


func _tray(key: Label) -> HBoxContainer:
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel", UiStyle.box("tray", 2, 2))
	tray.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	key.add_theme_color_override("font_color", Color("ffd870"))
	key.custom_minimum_size.x = 12
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(key)
	tray.add_child(row)
	add_child(tray)
	return row


func _process(_delta: float) -> void:
	visible = _hammer.is_held() and not _world.hud.quiet and not _world.is_over() and not _world.creative.tools.active
	if visible:
		refresh()


## Only when something changed: the game asks every frame.
func refresh() -> void:
	var kind := _hammer.kind()
	var all := _hammer.kinds()
	var drag: BuildDrag = _world.building.drag
	var box: Rect2i = drag.house_box() if _hammer.shape == Hammer.HOUSE else Rect2i()
	var counts := all.map(func(each: String) -> int: return _world.inventory.count(Hammer.RAW[each]))
	var up: Storeys.Plan = _storey()
	var now := [up.price if up != null else {}, up.why if up != null else "", _hammer.shape, kind, all, counts, box.size, drag.is_active(), Crafting.costless, Keybinds.name_of("build_shape"), Keybinds.name_of("build_kind"), Keybinds.name_of("build_page"), Keybinds.name_of("restart")]
	if now == _shown:
		return
	_shown = now
	for shape: String in _shapes:
		_shapes[shape].visible = _hammer.page().has(shape)
		if not _shapes[shape].visible:
			continue
		Hud.fill_slot(_shapes[shape], [_picture(shape, kind), 1])
		Hud.mark_slot(_shapes[shape], shape == _hammer.shape)
	for each: String in _kinds:
		_kinds[each].visible = each in all
		Hud.fill_slot(_kinds[each], [Hammer.RAW[each], _world.inventory.count(Hammer.RAW[each])])
		Hud.mark_slot(_kinds[each], each == kind)
	_title.text = title(box)
	_title.add_theme_color_override("font_color", Color("ffe9a8") if _enough(box) else SHORT)
	_hint.text = up.why if up != null and up.why != "" else hint_of(_hammer.shape)
	for i in 2:
		_tabs[i].modulate = Color.WHITE if (i == 1) == Hammer.FURNITURE.has(_hammer.shape) else Color(0.6, 0.6, 0.7)
	_page_key.text = Keybinds.name_of("build_page")
	_shape_key.text = Keybinds.name_of("build_shape")
	_kind_key.text = Keybinds.name_of("build_kind")


static func hint_of(shape: String) -> String:
	return String(Hammer.HINTS[shape]).replace("%s", Keybinds.name_of("restart"))


static func _picture(shape: String, kind: String) -> String:
	return "build_" + shape if shape in Hammer.WHOLE else Hammer.piece_of(shape, kind)


## What one more floor or a cellar would be here, while you chose that.
func _storey() -> Storeys.Plan:
	return _world.storeys.plan_of(_hammer.shape, _world.controls.target_cell(), _hammer.kind())


func _price(box: Rect2i) -> Dictionary:
	if _storey() != null:
		return _storey().price
	return Hammer.house_price(box, _hammer.kind()) if _hammer.shape == Hammer.HOUSE else Hammer.worth(_hammer.piece())


func _enough(box: Rect2i) -> bool:
	var price := _price(box)
	return Crafting.costless or price.keys().all(func(raw: String) -> bool: return _world.inventory.count(raw) >= int(price[raw]))


## "Birch wall: 1 birch log each, you have 34".
func title(box: Rect2i) -> String:
	var raw: String = Hammer.RAW[_hammer.kind()]
	var name := ItemDefs.display_name(raw).to_lower()
	var what := "House %d x %d" % [box.size.x, box.size.y] if _hammer.shape == Hammer.HOUSE else "Upper floor" if _hammer.shape == Hammer.STOREY else "Cellar" if _hammer.shape == Hammer.CELLAR else ItemDefs.display_name(_hammer.piece())
	if Crafting.costless:
		return "%s: free" % what
	var parts := _price(box)
	if parts.is_empty():
		return what
	var price := int(parts.values()[0])
	return "%s: %d %s, you have %d" % [what, price, name, _world.inventory.count(raw)]
