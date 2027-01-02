class_name StorageMenu
extends CanvasLayer
## A storage chest, opened with right click: the chest on top, your whole backpack and
## hotbar below. Click or drag to move stacks, right click splits, shift click sends a
## stack across. The game keeps running while it is open.
## A slot "address" is a pack slot (0-35), or CHEST + a chest slot.

signal toggled(open: bool)

const CHEST := 100
const COLUMNS := 9
const SHOWN_ROWS := 3    # a converted old chest can have more; they scroll
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const NOT_STORABLE: Array[String] = ["water"]  # it is inside the waterskin

var is_open := false
var cell := Vector2i.ZERO
var boat := {}           # the hold of a boat instead of a chest (boats.gd)
var cursor := 0          # the address the keyboard is on

var _world: Node2D
var _root := Control.new()
var _panel := PanelContainer.new()
var _title := Label.new()
var _scroll := ScrollContainer.new()
var _chest_grid := GridContainer.new()
var _chest_buttons: Array[Button] = []
var _pack_buttons: Array[Button] = []
var _held: Button         # the stack being carried, under the mouse
var _from := -1
var _from_id := ""
var _amount := 0
var _press := -1          # address the mouse went down on, while dragging
var _hover := -1
var _tools := SlotTools.new()
var _picker: RulePicker    # what the chest is for, on your land
var _rule_button: Button
var _keys := false       # the keyboard moved last, so its slot shows the tooltip
var _sort_at := [0, 0]   # next sort order for the chest and for the backpack


func _init(world: Node2D) -> void:
	_world = world
	layer = 11


func _ready() -> void:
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
	_panel.add_theme_stylebox_override("panel", Hud.panel_style(6))
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	_panel.add_child(box)

	var top := SlotTools.bar(box, _title)
	_rule_button = _tools.button(top, "all", func() -> String: return "Settlers put here: %s" % String(StoreRules.kind(StoreRules.rule(cell))["name"]).to_lower(), func() -> void:
		_from = -1
		if _picker.visible:
			_picker.visible = false
		else:
			_picker.open(cell))
	_rule_button.custom_minimum_size.x = 19
	_tools.add_finders(top, _title, _dim)
	_tools.button(top, "sort", func() -> String: return "Sort chest by " + ChestSlots.SORTS[_sort_at[0]], _pressed(sort_chest))
	_tools.button(top, "take_all", func() -> String: return "Take all", _pressed(take_all))
	_tools.button(top, "restock", func() -> String: return "Take what you already carry", _pressed(restock))
	_scroll.custom_minimum_size = Vector2(COLUMNS * 20 + 8, SHOWN_ROWS * 20)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_setup_grid(_chest_grid)
	_chest_grid.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	_scroll.add_child(_chest_grid)
	box.add_child(_scroll)

	var pack := Label.new()
	pack.text = "BACKPACK"
	var bottom := SlotTools.bar(box, pack)
	_tools.button(bottom, "sort", func() -> String: return "Sort backpack by " + ChestSlots.SORTS[_sort_at[1]], _pressed(sort_pack))
	_tools.button(bottom, "deposit", func() -> String: return "Deposit all, keeping the hotbar", _pressed(deposit_all))
	_tools.button(bottom, "stack", func() -> String: return "Deposit what the chest already has", _pressed(quick_stack))
	_pack_buttons.resize(Inventory.SIZE)
	for part: Array in [[Inventory.HOTBAR, Inventory.SIZE], [0, Inventory.HOTBAR]]:
		var grid := GridContainer.new()
		_setup_grid(grid)
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(grid)
		for i in range(part[0], part[1]):
			_pack_buttons[i] = _new_slot(grid, i)
		if part[0] > 0:
			box.add_child(HSeparator.new())  # the hotbar sits apart

	var hint := Label.new()
	hint.text = "%s move one, Shift+%s stack, %s close" % [Keybinds.name_of("interact"),
		Keybinds.name_of("interact"), Keybinds.name_of("inventory")]
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", HINT_COLOR)
	box.add_child(hint)

	_held = Hud.make_slot()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		_held.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_held.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_held)
	_picker = RulePicker.new(_world)
	_picker.chosen.connect(refresh)
	_root.add_child(_picker)
	_root.add_child(_tools.tip)
	_world.inventory.changed.connect(refresh)


## A button press first puts back whatever you were carrying.
func _pressed(action: Callable) -> Callable:
	return func() -> void:
		_from = -1
		action.call()
		refresh()


func _setup_grid(grid: GridContainer) -> void:
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)


func _new_slot(into: GridContainer, address: int) -> Button:
	var button := Hud.make_slot()
	button.gui_input.connect(_on_slot_input.bind(address))
	button.mouse_entered.connect(func() -> void:
		_hover = address
		_keys = false)
	button.mouse_exited.connect(func() -> void:
		if _hover == address:
			_hover = -1)
	into.add_child(button)
	return button


func open_hold(of: Dictionary) -> void:
	_open(Vector2i.ZERO, of)


func open_chest(at: Vector2i) -> void:
	_open(at, {})


func _open(at: Vector2i, of: Dictionary) -> void:
	cell = at
	boat = of
	_from = -1
	_press = -1
	_hover = -1
	_keys = false
	_tools.reset()
	cursor = CHEST
	for address in _order().slice(slots().size()):  # start on your first stack
		if stack_at(address) != null:
			cursor = address
			break
	set_open(true)


func set_open(value: bool) -> void:
	if value == is_open:
		return
	is_open = value
	_root.visible = value
	_picker.visible = false
	_from = -1
	_press = -1
	if value:
		refresh()
	else:
		_tools.close_search()
	toggled.emit(value)


## The chest's slots (see ChestSlots).
func slots() -> Array:
	return GameState.storage.get(cell, ChestSlots.empty()) if boat.is_empty() else boat["hold"]


## What the chest holds: {item id: count}.
func contents() -> Dictionary:
	return ChestSlots.totals(slots())


## Keeps a changed chest. An empty one is forgotten, so it can be broken.
func _store(box: Array) -> void:
	if not boat.is_empty():
		boat["hold"] = box
		return
	while box.size() > ChestSlots.SIZE and box[-1] == null:
		box.pop_back()
	if ChestSlots.totals(box).is_empty():
		GameState.storage.erase(cell)
	else:
		GameState.storage[cell] = box


## [id, count] for the pack, [id, count, quality] for the chest, or null.
func stack_at(address: int) -> Variant:
	if address < CHEST:
		return _world.inventory.slots[address]
	var box := slots()
	return box[address - CHEST] if address - CHEST < box.size() else null


## You can't wear what you no longer carry.
func _gave_away(id: String) -> void:
	if _world.inventory.count(id) == 0:
		_world.survival.forget(id)


## How many more of an item the carry limit allows.
func _allowed(id: String) -> int:
	var cap := ItemDefs.max_stack(id)
	return cap - _world.inventory.count(id) if cap > 0 else 1_000_000


## Moves up to `amount` of an item from the pack into the chest. Returns how many moved.
func put(id: String, amount: int) -> int:
	var n: int = mini(amount, _world.inventory.count(id))
	if n <= 0 or NOT_STORABLE.has(id):
		return 0
	var box := slots()
	var went := 0
	for i in range(Inventory.SIZE - 1, -1, -1):
		var stack: Variant = _world.inventory.slots[i]
		if went < n and stack != null and stack[0] == id:
			var fits := ChestSlots.add(box, id, mini(n - went, int(stack[1])), _world.inventory.make_at(i))
			_world.inventory.take_from(i, fits)
			went += fits
	if went > 0:
		_store(box)
		_gave_away(id)
	return went


## Moves up to `amount` from the chest into the pack, never past what you can carry.
func take(id: String, amount: int) -> int:
	var n: int = mini(amount, mini(int(contents().get(id, 0)), _world.drops.room(id)))
	if n <= 0:
		return 0
	var box := slots()
	var left := n
	while left > 0:   # one make at a time, so each piece stays what it is
		var taken := ChestSlots.remove(box, id, left, true)
		if taken[0] <= 0:
			break
		_world.inventory.add(id, taken[0], taken[1])
		left -= int(taken[0])
	_store(box)
	return n - left


func sort_chest() -> void:
	_store(_padded(ChestSlots.sorted(slots(), ChestSlots.SORTS[_sort_at[0]])))
	_sort_at[0] = (_sort_at[0] + 1) % ChestSlots.SORTS.size()
	_redraw()


func sort_pack() -> void:
	var mode: String = ChestSlots.SORTS[_sort_at[1]]
	_sort_at[1] = (_sort_at[1] + 1) % ChestSlots.SORTS.size()
	_world.inventory.sort_bag(mode)


func _padded(stacks: Array) -> Array:
	while stacks.size() < (ChestSlots.SIZE if boat.is_empty() else slots().size()):
		stacks.append(null)
	return stacks


func take_all() -> void:
	_send_many(range(CHEST, CHEST + slots().size()), func(_id: String) -> bool: return true)


func restock() -> void:
	var carried: Dictionary = _world.inventory.all()
	_send_many(range(CHEST, CHEST + slots().size()), func(id: String) -> bool: return carried.has(id))


func deposit_all() -> void:
	_send_many(range(Inventory.HOTBAR, Inventory.SIZE), func(_id: String) -> bool: return true)


func quick_stack() -> void:
	var stored := contents()
	_send_many(range(Inventory.HOTBAR, Inventory.SIZE), func(id: String) -> bool: return stored.has(id))


## Sends every wanted stack at these addresses across, as far as each fits.
func _send_many(addresses: Array, wanted: Callable) -> void:
	var left := false
	var moved := 0
	for address: int in addresses:
		var stack: Variant = stack_at(address)
		if stack == null or not wanted.call(stack[0]) or NOT_STORABLE.has(stack[0]):
			continue
		var all := int(stack[1])
		var went := send(address, all, true)
		moved += went
		left = left or went < all
	if moved > 0:
		_world.audio.play("craft")
	if left:
		_world.hud.toast("Not everything fitted")
	refresh()


## Sends up to `amount` from one slot to the other side. Returns how many went.
func send(address: int, amount: int, quiet: bool = false) -> int:
	var stack: Variant = stack_at(address)
	if stack == null:
		return 0
	var id: String = stack[0]
	var n := mini(amount, int(stack[1]))
	var box := slots()
	if address < CHEST:
		if NOT_STORABLE.has(id):
			if not quiet:
				_world.hud.toast("That stays with you")
			return 0
		n = ChestSlots.add(box, id, n, _world.inventory.make_at(address))
		if n == 0:
			if not quiet:
				_world.hud.toast("The chest is full")
			return 0
		_world.inventory.take_from(address, n)
		_store(box)
		_gave_away(id)
	else:
		n = mini(n, _world.drops.room(id))
		if n <= 0:
			if not quiet:
				_world.hud.toast("You can't carry more")
			return 0
		var quality := int(stack[2])
		_shrink(box, address - CHEST, n)
		_world.inventory.add(id, n, quality)
	if not quiet:
		_world.audio.play("craft")
		refresh()
	return n


func _shrink(box: Array, index: int, by: int) -> void:
	box[index][1] = int(box[index][1]) - by
	if box[index][1] <= 0:
		box[index] = null
	_store(box)


## Moves up to `amount` from one slot onto another. Different stacks swap places,
## but only when the whole stack is being moved.
func move_stack(from: int, to: int, amount: int) -> void:
	var source: Variant = stack_at(from)
	if from == to or source == null:
		return
	var inventory: Inventory = _world.inventory
	if from < CHEST and to < CHEST:
		inventory.move(from, to, amount)
		return
	var box := slots()
	var target: Variant = stack_at(to)
	var id: String = source[0]
	var n := mini(amount, int(source[1]))
	if from >= CHEST and to >= CHEST:
		var i := from - CHEST
		var j := to - CHEST
		if target == null:
			box[j] = [id, n, source[2]]
			_shrink(box, i, n)
		elif target[0] == id and int(target[2]) == int(source[2]):
			n = mini(n, ChestSlots.stack_limit(id) - int(target[1]))
			box[j][1] = int(target[1]) + n
			_shrink(box, i, n)
		elif n == int(source[1]):
			box[i] = target
			box[j] = source
			_store(box)
	elif from < CHEST:
		if NOT_STORABLE.has(id):
			_world.hud.toast("That stays with you")
			return
		var quality := inventory.make_at(from)
		var j := to - CHEST
		if target == null or (target[0] == id and int(target[2]) == quality):
			var there := 0 if target == null else int(target[1])
			n = mini(n, ChestSlots.stack_limit(id) - there)
			if n > 0:
				inventory.take_from(from, n)
				box[j] = [id, there + n, quality]
				_store(box)
				_gave_away(id)
		elif n == int(source[1]):
			_swap(from, to)
	else:
		var i := from - CHEST
		if target == null or (target[0] == id and not ItemDefs.is_gear(id)):
			var there := 0 if target == null else int(target[1])
			n = mini(n, mini(Inventory.limit(id) - there, _allowed(id)))
			if n > 0:
				var quality := int(source[2])
				_shrink(box, i, n)
				inventory.put_at(to, id, n, quality)
		elif n == int(source[1]):
			_swap(to, from)


## Trades a whole pack stack for a whole chest stack.
func _swap(pack: int, chest: int) -> void:
	var inventory: Inventory = _world.inventory
	var box := slots()
	var mine: Array = inventory.slots[pack].duplicate()
	var theirs: Array = box[chest - CHEST]
	var id: String = theirs[0]
	var cap := ItemDefs.max_stack(id)
	var carried := inventory.count(id) - (int(mine[1]) if mine[0] == id else 0)
	if NOT_STORABLE.has(mine[0]) or int(mine[1]) > ChestSlots.stack_limit(mine[0]) \
			or (cap > 0 and carried + int(theirs[1]) > cap):
		return
	var quality := inventory.make_at(pack)
	inventory.take_from(pack, int(mine[1]))
	box[chest - CHEST] = [mine[0], mine[1], quality]
	_store(box)
	var placed := inventory.put_at(pack, id, int(theirs[1]), int(theirs[2]))
	inventory.add(id, int(theirs[1]) - placed, int(theirs[2]))
	_gave_away(mine[0])


## One click on a slot: pick a stack up, or put it down.
func click(address: int, right: bool = false, shift: bool = false) -> void:
	cursor = address
	var stack: Variant = stack_at(address)
	if shift:
		_from = -1
		send(address, 1_000_000)
	elif _from < 0:
		if stack != null:
			_from = address
			_from_id = stack[0]
			_amount = ceili(stack[1] / 2.0) if right else int(stack[1])
	elif right and address != _from:  # put down one at a time
		var before := int(stack_at(_from)[1])
		move_stack(_from, address, 1)
		var left: Variant = stack_at(_from)
		if left == null or left[0] != _from_id:
			_from = -1
		else:
			_amount -= before - int(left[1])
			if _amount <= 0:
				_from = -1
	else:
		var from := _from
		_from = -1
		move_stack(from, address, _amount)
	refresh()


## Drops the carried stack on the ground.
func throw_carried() -> void:
	if _from < 0:
		return
	var from := _from
	_from = -1
	if from < CHEST:
		_world.drops.throw(from, _amount)
	elif _world.player.boating:
		_world.hud.toast("It would sink. Go ashore first")
	else:
		var stack: Array = stack_at(from)
		var id: String = stack[0]
		var quality := int(stack[2])
		var n := mini(_amount, int(stack[1]))
		_shrink(slots(), from - CHEST, n)
		var here: Vector2 = _world.player.position
		_world.drops.spawn(id, n, quality, here + Vector2(_world.player.facing) * 24.0, false, here,
			Balance.num("loot", "drop_delay"))
	refresh()


func _on_slot_input(event: InputEvent, address: int) -> void:
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var picking := _from < 0
		click(address, mouse.button_index == MOUSE_BUTTON_RIGHT, mouse.shift_pressed)
		_press = address if picking and _from == address else -1


## Finishes a drag, and drops what you carry when you click outside the window.
func _on_mouse(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse == null:
		return
	var at := _root.get_global_mouse_position()
	var outside := not _panel.get_global_rect().has_point(at)
	if _picker.visible:
		if mouse.pressed and not _picker.get_global_rect().has_point(at) and not _rule_button.get_global_rect().has_point(at):
			_picker.visible = false   # that click only closes it
			get_viewport().set_input_as_handled()
		return
	if mouse.pressed:
		if not _tools.search.get_global_rect().has_point(at):
			_tools.search.release_focus()
		if _from >= 0 and mouse.button_index == MOUSE_BUTTON_LEFT and outside:
			throw_carried()
			get_viewport().set_input_as_handled()
		return
	if _press < 0:
		return
	var start := _press
	_press = -1
	if _from != start:
		return
	if outside:
		throw_carried()
		return
	if _hover == start:
		return  # a plain click: keep carrying it
	for address: int in _order():
		var button := _button(address)
		var seen := address < CHEST or _scroll.get_global_rect().has_point(at)
		if seen and button != null and button.get_global_rect().has_point(at):
			if address != start:
				click(address)
			return
	_from = -1  # let go on the window itself: it goes back
	refresh()


func _button(address: int) -> Button:
	if address < CHEST:
		return _pack_buttons[address]
	return _chest_buttons[address - CHEST] if address - CHEST < _chest_buttons.size() else null


## Every address as laid out on screen: chest, backpack, hotbar.
func _order() -> Array:
	var out: Array = []
	for i in slots().size():
		out.append(CHEST + i)
	for i in range(Inventory.HOTBAR, Inventory.SIZE):
		out.append(i)
	for i in Inventory.HOTBAR:
		out.append(i)
	return out


## A number key swaps the pointed-at stack into that hotbar slot, or brings the hotbar
## stack to an empty one.
func hotkey(address: int, slot: int) -> void:
	_from = -1
	var from := address
	var to := slot
	if stack_at(from) == null:
		from = slot
		to = address
	var stack: Variant = stack_at(from)
	if stack != null:
		move_stack(from, to, int(stack[1]))
	refresh()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	var key := event as InputEventKey
	if key != null:
		var address := cursor if _keys else _hover
		if key.pressed and not key.echo and address >= 0 and not _tools.search.has_focus() \
				and key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_9:
			hotkey(address, key.physical_keycode - KEY_1)
			get_viewport().set_input_as_handled()
		return
	_on_mouse(event)


func _step(by: int) -> void:
	var order := _order()
	cursor = order[clampi(order.find(cursor) + by, 0, order.size() - 1)]
	_keys = true
	refresh()
	if cursor >= CHEST:
		_scroll.ensure_control_visible(_button(cursor))


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel") and _picker.visible:
		_picker.visible = false
	elif event.is_action_pressed("ui_cancel"):
		set_open(false)
	elif event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
		_step(-1)
	elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
		_step(1)
	elif event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		_step(-COLUMNS)
	elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		_step(COLUMNS)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		var key := event as InputEventKey
		_from = -1
		send(cursor, 1_000_000 if key != null and key.shift_pressed else 1)
	elif not (event.is_action_pressed("craft") or event.is_action_pressed("map")):
		return
	get_viewport().set_input_as_handled()


func refresh() -> void:
	if is_open:
		_redraw()


func _redraw() -> void:
	var box := slots()
	while _chest_buttons.size() < box.size():
		_chest_buttons.append(_new_slot(_chest_grid, CHEST + _chest_buttons.size()))
	for i in _chest_buttons.size():
		_chest_buttons[i].visible = i < box.size()
		if i < box.size():
			Hud.fill_slot(_chest_buttons[i], box[i])
	for i in Inventory.SIZE:
		Hud.fill_slot(_pack_buttons[i], _world.inventory.slots[i])
	for address: int in _order():
		Hud.mark_slot(_button(address), address == (_from if _from >= 0 else cursor))
	var rule := StoreRules.rule(cell)
	_rule_button.visible = boat.is_empty() and Settlement.owns(cell)
	_rule_button.icon = Icons.texture(StoreRules.kind(rule)["icon"])
	_title.text = "%s  %d/%d" % [(Boats.name_of(boat) if not boat.has("ready") else "%s's bags" % boat["name"]).to_upper(), Boats.full_slots(boat), box.size()] if not boat.is_empty() else "%s  %d/%d" % ["CHEST" if rule == StoreRules.ANY or not _rule_button.visible else StoreRules.title(rule).to_upper(), box.size() - box.count(null), ChestSlots.SIZE]
	if _from >= 0 and (stack_at(_from) == null or stack_at(_from)[0] != _from_id):
		_from = -1
	var held: Variant = stack_at(_from) if _from >= 0 else null
	Hud.fill_slot(_held, [_from_id, _amount, int(held[2]) if held != null and held.size() > 2 else 0] if _from >= 0 else null)
	_dim()


## Fades what the search and filter leave out.
func _dim() -> void:
	for address: int in _order():
		var button := _button(address)
		if button == null:
			continue
		var stack: Variant = stack_at(address)
		var miss: bool = stack != null and not _tools.matches(stack[0])
		button.modulate.a = 0.25 if miss else 1.0


## The tooltip text for a slot.
func describe(address: int) -> String:
	var stack: Variant = stack_at(address)
	if stack == null:
		return ""
	return ItemStats.describe(stack[0], int(stack[2]) if stack.size() > 2 else 0)


func _process(delta: float) -> void:
	if not is_open:
		return
	var at := _root.get_global_mouse_position()
	_held.visible = _from >= 0
	_held.position = at - Vector2(10, 10)
	var address := cursor if _keys else _hover
	var text := describe(address) if address >= 0 and _from < 0 else ""
	if _keys and address >= 0 and _button(address) != null:
		at = _button(address).get_global_rect().end
	_tools.update_tip(text, at, _root.size, delta)
