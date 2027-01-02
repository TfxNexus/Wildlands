class_name BagMenu
extends CanvasLayer
## The inventory screen (E). Click a stack then a slot to move it, right click to split,
## shift click to jump between the hotbar and the bag. UI only.

signal toggled(open: bool)

var is_open := false

var _world: Node2D
var _root := Control.new()
var _buttons: Array[Button] = []
var _from := -1
var _panel := PanelContainer.new()
var _amount := 0
var _press := -1          # slot the mouse went down on, while dragging
var _gear := {}           # slot name -> Button
var _hand: Button
var _totals := Label.new()  # your damage and defence
var _cursor: Button       # the stack being carried, under the mouse
var _tools := SlotTools.new()
var _sort_at := 0
var _model := TextureRect.new()
var _model_item := TextureRect.new()
var _model_fist := TextureRect.new()
var _model_time := 0.0


func _init(world: Node2D) -> void:
	_world = world


func _ready() -> void:
	layer = 11
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Hud.make_theme()
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_panel.add_theme_stylebox_override("panel", Hud.panel_style(8))
	center.add_child(_panel)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 8)
	_panel.add_child(columns)

	var gear := VBoxContainer.new()
	gear.custom_minimum_size = Vector2(56, 0)
	columns.add_child(gear)
	_heading(gear, "GEAR")
	_model.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_model.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_model.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_model.custom_minimum_size = Vector2(56, 72)   # twice the character
	gear.add_child(_model)
	for part: TextureRect in [_model_item, _model_fist]:   # the held item, and the fingers over it
		part.texture = AtlasTexture.new()
		part.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		part.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_model.add_child(part)
	(_model_item.texture as AtlasTexture).atlas = load(PlayerLook.HELD_PATH)
	_model_item.size = Vector2.ONE * PlayerLook.HELD_CELL * 2.0
	_model_item.flip_h = true
	_model_fist.size = PlayerLook.FIST * 2.0
	var list := GridContainer.new()
	list.columns = 2
	list.add_theme_constant_override("v_separation", 1)
	gear.add_child(list)
	var extras := HBoxContainer.new()
	extras.add_theme_constant_override("separation", 0)
	extras.alignment = BoxContainer.ALIGNMENT_CENTER
	for slot_name: String in Survival.SLOTS:
		var slot := _gear_slot(extras if slot_name in Survival.EXTRAS else list)
		slot.pressed.connect(func() -> void:
			if _from < 0 and GameState.equipment.has(slot_name):
				_world.survival.unequip(slot_name)
				refresh())
		_gear[slot_name] = slot
		if not slot_name in Survival.EXTRAS:
			list.add_child(_centered("Shield" if slot_name == "off" else slot_name.capitalize()))
	_hand = _gear_slot(list)
	list.add_child(_centered("Hand"))
	gear.add_child(_centered("Accessories"))
	gear.add_child(extras)
	gear.add_child(_totals)
	columns.add_child(VSeparator.new())

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	columns.add_child(box)
	_buttons.resize(Inventory.SIZE)
	var title := Label.new()
	title.text = "BACKPACK"
	var top := SlotTools.bar(box, title)
	_tools.add_finders(top, title, _dim)
	_tools.button(top, "sort", func() -> String: return "Sort backpack by " + ChestSlots.SORTS[_sort_at], sort_pack)
	box.add_child(_grid(Inventory.HOTBAR, Inventory.SIZE, "tray"))
	box.add_child(HSeparator.new())
	_heading(box, "HOTBAR 1-9")
	box.add_child(_grid(0, Inventory.HOTBAR, "tray_gold"))  # gold frame sets it apart

	_cursor = Hud.make_slot()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		_cursor.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_cursor)
	_root.add_child(_tools.tip)
	_world.inventory.changed.connect(refresh)


func _heading(into: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color("ffe9a8"))
	into.add_child(label)


func _centered(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _gear_slot(into: Control) -> Button:
	var slot := Hud.make_slot()
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	into.add_child(slot)
	return slot


## A block of touching slots inside a thin frame.
func _grid(from: int, to: int, frame: String) -> PanelContainer:
	var holder := PanelContainer.new()
	holder.add_theme_stylebox_override("panel", UiStyle.box(frame, 2, 2))
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var grid := GridContainer.new()
	grid.columns = Inventory.HOTBAR
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	holder.add_child(grid)
	for i in range(from, to):
		var button := Hud.make_slot()
		button.gui_input.connect(_on_slot_input.bind(i))
		grid.add_child(button)
		_buttons[i] = button
	return holder


func set_open(value: bool) -> void:
	if value == is_open or (value and (_world.is_over() or _world.player.locked)):
		return
	is_open = value
	_root.visible = value
	_from = -1
	_press = -1
	if value:
		_tools.reset()
	else:
		_tools.close_search()
	refresh()
	toggled.emit(value)


func refresh() -> void:
	if not is_open:
		return
	for i in Inventory.SIZE:
		Hud.fill_slot(_buttons[i], _world.inventory.slots[i])
		Hud.mark_slot(_buttons[i], i == _from)
	for slot_name: String in _gear:
		var id: String = GameState.equipment.get(slot_name, "")
		Hud.fill_slot(_gear[slot_name], [id, 1, _world.survival.make_worn(slot_name)] if id != "" else null)
	_totals.text = "Hit %d  Def %d" % [_world.attack_damage(), _world.survival.defense()]
	var held: String = _world.inventory.held()
	Hud.fill_slot(_hand, [held, 1, _world.inventory.held_make()] if held != "" else null)
	if _from >= 0 and _world.inventory.slots[_from] == null:
		_from = -1
	Hud.fill_slot(_cursor, [_world.inventory.slots[_from][0], _amount, _world.inventory.make_at(_from)] if _from >= 0 else null)
	_dim()


## Fades what the search and filter leave out.
func _dim() -> void:
	for i in Inventory.SIZE:
		var stack: Variant = _world.inventory.slots[i]
		_buttons[i].modulate.a = 0.25 if stack != null and not _tools.matches(stack[0]) else 1.0


## Orders the backpack; the hotbar stays as you arranged it.
func sort_pack() -> void:
	_from = -1
	_world.inventory.sort_bag(ChestSlots.SORTS[_sort_at])
	_sort_at = (_sort_at + 1) % ChestSlots.SORTS.size()
	refresh()


## Shift click: wear armour (or take it off), otherwise jump between hotbar and backpack.
func _quick(index: int) -> void:
	var stack: Variant = _world.inventory.slots[index]
	if stack == null:
		return
	var slot := ItemDefs.slot(stack[0])
	if slot == "":
		_world.inventory.quick_move(index)
	elif _world.survival.wears(stack[0], _world.inventory.make_at(index)):
		_world.survival.unequip(_world.survival.worn_in(stack[0]))
	else:
		_world.survival.wear(stack[0], "", _world.inventory.make_at(index))


## A number key swaps the pointed-at stack into that hotbar slot, or brings the hotbar
## stack to an empty one.
func hotkey(index: int, slot: int) -> void:
	_from = -1
	if _world.inventory.slots[index] != null:
		_world.inventory.move(index, slot)
	else:
		_world.inventory.move(slot, index)
	refresh()


func _under_mouse() -> int:
	var at := _root.get_global_mouse_position()
	for i in Inventory.SIZE:
		if _buttons[i].get_global_rect().has_point(at):
			return i
	return -1


## One click on a slot: pick a stack up, or put it down.
func click(index: int, right: bool = false, shift: bool = false) -> void:
	var inventory: Inventory = _world.inventory
	if shift:
		_from = -1
		_quick(index)
	elif _from < 0:
		if inventory.slots[index] != null:
			_from = index
			_amount = ceili(inventory.slots[index][1] / 2.0) if right else int(inventory.slots[index][1])
	else:
		var from := _from
		if right and index != from:  # put down one at a time
			inventory.move(from, index, 1)
			_amount -= 1
			if _amount <= 0 or inventory.slots[from] == null:
				_from = -1
		else:
			_from = -1
			inventory.move(from, index, _amount)
	refresh()


## Drops the carried stack on the ground.
func throw_carried() -> void:
	if _from < 0:
		return
	var from := _from
	_from = -1
	_world.drops.throw(from, _amount)
	refresh()


## The press picks up (or puts down); letting go over another slot finishes a drag.
func _on_slot_input(event: InputEvent, index: int) -> void:
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var picking := _from < 0
		click(index, mouse.button_index == MOUSE_BUTTON_RIGHT, mouse.shift_pressed)
		_press = index if picking and _from == index else -1


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and not _tools.search.has_focus() \
			and key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_9 and _under_mouse() >= 0:
		hotkey(_under_mouse(), key.physical_keycode - KEY_1)
		get_viewport().set_input_as_handled()
		return
	var mouse := event as InputEventMouseButton
	if mouse == null:
		return
	if mouse.pressed and not _tools.search.get_global_rect().has_point(_root.get_global_mouse_position()):
		_tools.search.release_focus()
	if mouse.pressed:  # clicking outside the window while carrying drops it
		if _from >= 0 and mouse.button_index == MOUSE_BUTTON_LEFT \
				and not _panel.get_global_rect().has_point(_root.get_global_mouse_position()):
			throw_carried()
			get_viewport().set_input_as_handled()
		return
	if _press < 0:
		return
	var start := _press
	_press = -1
	if _from != start:
		return
	var at := _root.get_global_mouse_position()
	if _buttons[start].get_global_rect().has_point(at):
		return  # a plain click: keep carrying it
	for i in Inventory.SIZE:
		if _buttons[i].get_global_rect().has_point(at):
			click(i)
			return
	var id: String = _world.inventory.slots[start][0]
	var onto := ""
	for slot_name: String in _gear:
		if (slot_name == ItemDefs.slot(id) or slot_name in Survival.EXTRAS and ItemDefs.slot(id) == "ring") and _gear[slot_name].get_global_rect().has_point(at):
			onto = slot_name
	if onto != "":
		_world.survival.wear(id, onto, _world.inventory.make_at(start))
	elif not _panel.get_global_rect().has_point(at):
		throw_carried()
		return
	_from = -1  # let go on the window itself: it goes back
	refresh()


## Keeps the carried stack and the item name under the mouse, with no delay.
func _process(delta: float) -> void:
	if not is_open:
		return
	var at := _root.get_global_mouse_position()
	_cursor.visible = _from >= 0
	_cursor.position = at - Vector2(10, 10)
	var id := ""
	var make := 0
	var empty := ""
	for i in Inventory.SIZE:
		if _buttons[i].get_global_rect().has_point(at) and _world.inventory.slots[i] != null:
			id = _world.inventory.slots[i][0]
			make = _world.inventory.make_at(i)
	for slot_name: String in _gear:
		if _gear[slot_name].get_global_rect().has_point(at):
			id = GameState.equipment.get(slot_name, "")
			make = _world.survival.make_worn(slot_name)
			if id == "" and slot_name in Survival.EXTRAS:
				empty = "Accessory\nRings, charms, belts and lamps.\nWear any three"
	if _hand.get_global_rect().has_point(at):
		id = _world.inventory.held()
		make = _world.inventory.held_make()
	_tools.update_tip(ItemStats.describe(id, make) if id != "" and _from < 0 else empty,
		at, _root.size, delta)
	_model_time += delta
	var frame := int(_model_time * 4.0) % 4
	_model.texture = _world.player.portrait(frame)
	var column: int = _world.player.portrait_column(frame)
	var held: String = _world.inventory.held()
	_model_item.visible = held != "" and held != GameState.equipment.get("off", "")
	_model_fist.visible = _model_item.visible
	if held != "":
		(_model_item.texture as AtlasTexture).region = PlayerLook.held_region(held)
		(_model_fist.texture as AtlasTexture).atlas = _model.texture.atlas
		(_model_fist.texture as AtlasTexture).region = PlayerLook.fist_region("down", column)
		# in the hand, at the same spot as in the world (2 screen px per art px)
		var frame_middle := _model.size / 2.0 + (Vector2.ONE * Player.FRAME / 2.0 - Player.PORTRAIT.get_center()) * 2.0
		for part: TextureRect in [_model_item, _model_fist]:
			part.position = frame_middle + PlayerLook.hand("down", column) * 2.0 - part.size / 2.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		if is_open or not _close_other_screen():
			set_open(not is_open)
	elif is_open and event.is_action_pressed("ui_cancel"):
		set_open(false)
	else:
		return
	get_viewport().set_input_as_handled()


## E with another screen open closes it instead. (Stats and pause freeze the game, so
## they listen for E themselves.)
func _close_other_screen() -> bool:
	if _world.craft_menu.is_open:
		_world.craft_menu.set_open(false)
	elif _world.storage_menu.is_open:
		_world.storage_menu.set_open(false)
	elif _world.talk_menu.is_open:
		_world.talk_menu.set_open(false)
	elif _world.boat_menu.is_open:
		_world.boat_menu.set_open(false)
	elif _world.companion_menu.is_open:
		_world.companion_menu.set_open(false)
	elif _world.portal_menu.is_open:
		_world.portal_menu.set_open(false)
	elif _world.forge_menu.is_open:
		_world.forge_menu.set_open(false)
	elif _world.settlement_menu.is_open:
		_world.settlement_menu.set_open(false)
	elif _world.collection_menu.is_open:
		_world.collection_menu.set_open(false)
	elif _world.journal.is_open:
		_world.journal.set_open(false)
	elif _world.minimap.full_open:
		_world.minimap.set_full(false)
	elif _world.creative_menu.is_open:
		_world.creative_menu.set_open(false)
	else:
		return false
	return true
