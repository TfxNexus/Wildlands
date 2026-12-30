class_name HammerBar
extends VBoxContainer
## What the hammer builds (2.6): a row of shapes, a row of materials, the price and a short hint.
## Shown above the hotbar while you hold it. Click a picture, or use the keys.

const PLAIN := Color("cfc4e0")
const SHORT := Color("ff8a7a")
const ONE_ROW := 19       # plans side by side
const MOST_SHOWN := 999   # what fits in a slot

var _world: Node2D
var _hammer: Hammer
var _shapes := {}      # shape -> Button
var _kinds := {}       # material -> Button
var _tabs: Array[Button] = []   # one for each page
var _plan_slots := {}  # name in Plans -> Button
var _shape_row: HBoxContainer
var _plan_row := GridContainer.new()   # two rows once you know many
var _plan_key := Label.new()
var _sure := ""        # the one of your own that a second click throws away
var _page_key := Label.new()
var _title := Label.new()
var _hint := Label.new()
var _lacks := Label.new()       # what a plan has room for but you don't carry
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
	for label: Label in [_title, _hint, _lacks]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		label.add_theme_stylebox_override("normal", UiStyle.box("chip", 4, 1))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
	_hint.add_theme_color_override("font_color", PLAIN)
	_lacks.add_theme_color_override("font_color", Color("9fd4ff"))
	var tabs := HBoxContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tabs.add_theme_constant_override("separation", 2)
	for i in Hammer.PAGES.size():
		var tab := Button.new()
		tab.text = Hammer.PAGES[i]
		tab.focus_mode = Control.FOCUS_NONE
		tab.pressed.connect(func() -> void:
			_hammer.turn_page(i))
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
	_shape_row = row
	_plan_row.add_theme_constant_override("h_separation", 0)
	_plan_row.add_theme_constant_override("v_separation", 0)
	_tray(_plan_key).add_child(_plan_row)
	row = _tray(_kind_key)
	for kind: String in Hammer.RAW:
		var slot := Hud.make_slot()
		slot.tooltip_text = ItemDefs.display_name(Hammer.RAW[kind]) if not Hammer.ALSO.has(kind) else "%s and %s" % [ItemDefs.display_name(Hammer.RAW[kind]), ItemDefs.display_name(Hammer.ALSO[kind]).to_lower()]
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
	var plan: Plans.Plan = _hammer.plans.now() if _hammer.shape == Hammer.PLAN else null
	var why := drag.plan_problem() if plan != null else ""
	var box: Rect2i = drag.house_box() if _hammer.shape == Hammer.HOUSE else Rect2i()
	var counts := all.map(func(each: String) -> Array: return [_world.inventory.count(Hammer.RAW[each]), _hammer.has(each)])
	var up: Storeys.Plan = _storey()
	var now := [_hammer.plans.chosen, _hammer.plans.names(), plan, why, _sure, _hammer.plans.missing(plan) if plan != null else "", up.price if up != null else {}, up.why if up != null else "", _hammer.shape, kind, all, counts, box.size, drag.is_active(), Crafting.costless, Keybinds.name_of("build_shape"), Keybinds.name_of("build_kind"), Keybinds.name_of("build_page"), Keybinds.name_of("restart")]
	if now == _shown:
		return
	_shown = now
	for shape: String in _shapes:
		_shapes[shape].visible = _hammer.page().has(shape)
		if not _shapes[shape].visible:
			continue
		Hud.fill_slot(_shapes[shape], [_picture(shape, kind), 1])
		Hud.mark_slot(_shapes[shape], shape == _hammer.shape)
	_shape_row.get_parent().visible = _hammer.shape != Hammer.PLAN
	(_plan_row.get_parent().get_parent() as Control).visible = _hammer.shape == Hammer.PLAN
	(_kind_key.get_parent().get_parent() as Control).visible = _hammer.shape != Hammer.PLAN or Plans.ready_made().has(_hammer.plans.chosen)
	if _hammer.shape == Hammer.PLAN:
		_fill_plans()
	for each: String in _kinds:
		_kinds[each].visible = each in all
		Hud.fill_slot(_kinds[each], [Hammer.RAW[each] if not Hammer.ALSO.has(each) else each + "_wall", mini(_hammer.has(each), MOST_SHOWN)])
		Hud.mark_slot(_kinds[each], each == kind)
	_title.text = title(box)
	_title.add_theme_color_override("font_color", Color("ffe9a8") if _enough(box) else SHORT)
	_hint.text = up.why if up != null and up.why != "" else _plan_hint(plan, why) if _hammer.shape == Hammer.PLAN else hint_of(_hammer.shape)
	var lacks: String = _hammer.plans.missing(plan) if plan != null else ""
	_lacks.visible = lacks != ""
	_lacks.text = "Placed too if you have it: %s" % lacks
	for i in _tabs.size():
		_tabs[i].modulate = Color.WHITE if i == _hammer.page_of(_hammer.shape) else Color(0.6, 0.6, 0.7)
	_page_key.text = Keybinds.name_of("build_page")
	_plan_key.text = Keybinds.name_of("build_shape")
	_shape_key.text = Keybinds.name_of("build_shape")
	_kind_key.text = Keybinds.name_of("build_kind")


## A small blueprint for each, made again when there are others.
func _fill_plans() -> void:
	var plans := _hammer.plans
	if _plan_slots.keys() != plans.names():
		for slot: Button in _plan_slots.values():
			slot.free()
		_plan_slots.clear()
		var many := plans.names().size()
		_plan_row.columns = many if many <= ONE_ROW else ceili(many / 2.0)
		for named: String in plans.names():
			var slot := Hud.make_slot()
			var icon: TextureRect = slot.get_node("Icon")
			icon.texture = plans.make(named, "", "").picture() if Plans.is_own(named) else Icons.texture("plan_" + named)
			slot.tooltip_text = plans.title_of(named) + ("\nRight click: throw it away" if Plans.is_own(named) else "" if named == Plans.COPY else "\n" + String(Plans.ready_made()[named]["info"]))
			slot.pressed.connect(plans.pick.bind(named))
			if Plans.is_own(named):
				slot.gui_input.connect(_on_own_input.bind(named))
			_plan_row.add_child(slot)
			_plan_slots[named] = slot
	for named: String in _plan_slots:
		Hud.mark_slot(_plan_slots[named], named == plans.chosen)


## The first right click asks.
func _on_own_input(event: InputEvent, named: String) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_RIGHT:
		return
	accept_event()
	if _sure == named:
		_sure = ""
		_hammer.plans.forget.call_deferred(named)
		_world.hud.toast("Threw away %s" % named.trim_prefix(Plans.OWN))
	else:
		_sure = named
		_world.hud.toast("Right click again to throw away %s" % named.trim_prefix(Plans.OWN), 2.5)


func _plan_hint(plan: Plans.Plan, why: String) -> String:
	if plan == null:
		return "Hold right click and drag over a building to keep it as a plan"
	if why != "" and not why.begins_with("Needs"):
		return why
	return "%s. %s turns it" % [plan.info, Keybinds.name_of("restart")]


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
	if _hammer.shape == Hammer.PLAN:
		return _hammer.plans.price(_hammer.plans.now()) if _hammer.plans.now() != null else {}
	return Hammer.house_price(box, _hammer.kind()) if _hammer.shape == Hammer.HOUSE else Hammer.worth(_hammer.piece())


func _enough(box: Rect2i) -> bool:
	var price := _price(box)
	return Crafting.costless or price.keys().all(func(raw: String) -> bool: return _world.building.stores.count(raw) >= int(price[raw]))


## "Cottage 7 x 6: 62 wood (you have 99)".
func _plan_title() -> String:
	var plan := _hammer.plans.now()
	if plan == null:
		return "Copy a building"
	var what := "%s, %d x %d" % [plan.title, plan.size.x, plan.size.y]
	if Crafting.costless:
		return what + ": free"
	var price := _price(Rect2i())
	return "%s: %s" % [what, _parts_of(price)]


## "70 granite (99), 14 oak log (159)": what it takes, and what you have.
func _parts_of(price: Dictionary) -> String:
	return ", ".join(price.keys().map(func(raw: String) -> String:
		return "%d %s (%d)" % [price[raw], ItemDefs.display_name(raw).to_lower(), _world.building.stores.count(raw)]))


## "Birch wall: 1 birch log each, you have 34".
func title(box: Rect2i) -> String:
	if _hammer.shape == Hammer.PLAN:
		return _plan_title()
	var raw: String = Hammer.RAW[_hammer.kind()]
	var name := ItemDefs.display_name(raw).to_lower()
	var what := "House %d x %d" % [box.size.x, box.size.y] if _hammer.shape == Hammer.HOUSE else "Upper floor" if _hammer.shape == Hammer.STOREY else "Cellar" if _hammer.shape == Hammer.CELLAR else ItemDefs.display_name(_hammer.piece())
	if Crafting.costless:
		return "%s: free" % what
	var parts := _price(box)
	if parts.is_empty():
		return what
	if parts.size() > 1:
		return "%s: %s" % [what, _parts_of(parts)]
	var price := int(parts.values()[0])
	var near: int = _world.building.stores.in_chests(raw)
	return "%s: %d %s, you have %d%s" % [what, price, name, _world.inventory.count(raw), " + %d in chests" % near if near > 0 else ""]
