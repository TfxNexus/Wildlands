class_name StorageMenu
extends CanvasLayer
## A storage chest, opened with right click: your pack on the left, the chest on the right.
## Contents live in GameState.storage. The game keeps running while it is open.

signal toggled(open: bool)

const ICONS_PATH := "res://assets/art/pack/icons.png"
const ICON := 16
const ROWS := 8
const COLUMN_WIDTH := 160
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const SELECT_COLOR := Color(1, 1, 1, 0.16)
const NOT_STORABLE: Array[String] = ["water"]  # it is inside the waterskin

var is_open := false
var cell := Vector2i.ZERO

var _world: Node2D
var _side := 0          # 0 = pack, 1 = chest
var _selected := [0, 0]
var _root := Control.new()
var _columns: Array[VBoxContainer] = []
var _stats := Label.new()  # what the chosen item does
var _icons: Texture2D = load(ICONS_PATH)


func _init(world: Node2D) -> void:
	_world = world
	layer = 11


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Hud.make_theme()
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(8))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	for i in 2:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 1)
		column.custom_minimum_size = Vector2(COLUMN_WIDTH, (ROWS + 1) * (ICON + 1))
		row.add_child(column)
		_columns.append(column)
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats.add_theme_color_override("font_color", TITLE_COLOR)
	box.add_child(_stats)
	var hint := Label.new()
	hint.text = "%s/%s Side  %s/%s Pick  %s Move one\nShift+%s Move all  %s Close" % [Keybinds.name_of("move_left"), Keybinds.name_of("move_right"), Keybinds.name_of("move_up"), Keybinds.name_of("move_down"), Keybinds.name_of("interact"), Keybinds.name_of("interact"), Keybinds.name_of("inventory")]
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", HINT_COLOR)
	box.add_child(hint)


func open_chest(at: Vector2i) -> void:
	cell = at
	_side = 0 if not _ids(0).is_empty() else 1
	_selected = [0, 0]
	set_open(true)


func set_open(value: bool) -> void:
	if value == is_open:
		return
	is_open = value
	_root.visible = value
	if value:
		refresh()
	toggled.emit(value)


## What the chest holds: {item id: count}.
func contents() -> Dictionary:
	return GameState.storage.get(cell, {})


## Moves up to `amount` of an item from the pack into the chest. Returns how many moved.
func put(id: String, amount: int) -> int:
	var n: int = mini(amount, _world.inventory.count(id))
	if n <= 0 or NOT_STORABLE.has(id):
		return 0
	var box := contents()
	var quality: int = _world.inventory.quality(id)
	if quality > 0:
		var kept: Dictionary = GameState.storage_data.get(cell, {})
		kept[id] = {"quality": maxi(quality, _quality(id))}
		GameState.storage_data[cell] = kept
	_world.inventory.remove(id, n)
	box[id] = int(box.get(id, 0)) + n
	GameState.storage[cell] = box
	return n


## Moves up to `amount` from the chest into the pack, never past the carry limit.
func take(id: String, amount: int) -> int:
	var box := contents()
	var n: int = mini(amount, int(box.get(id, 0)))
	var limit := ItemDefs.max_stack(id)
	if limit > 0:
		n = mini(n, limit - _world.inventory.count(id))
	if n <= 0:
		return 0
	box[id] = int(box[id]) - n
	if box[id] <= 0:
		box.erase(id)
	if box.is_empty():
		GameState.storage.erase(cell)
	_world.inventory.add(id, n)
	var quality := _quality(id)
	if quality > 0:
		_world.inventory.set_quality(id, maxi(quality, _world.inventory.quality(id)))
		GameState.storage_data[cell].erase(id)
		if GameState.storage_data[cell].is_empty():
			GameState.storage_data.erase(cell)
	return n


func _quality(id: String) -> int:
	return int(GameState.storage_data.get(cell, {}).get(id, {}).get("quality", 0))


## Moves the selected item to the other side.
func move_selected(all: bool) -> void:
	var ids := _ids(_side)
	if ids.is_empty():
		return
	var id: String = ids[clampi(_selected[_side], 0, ids.size() - 1)]
	var amount := 1_000_000 if all else 1
	var moved := put(id, amount) if _side == 0 else take(id, amount)
	if moved == 0:
		_world.hud.toast("You can't carry more" if _side == 1 else "That stays with you")
	else:
		_world.audio.play("craft")
	refresh()


func _ids(side: int) -> Array[String]:
	var out: Array[String] = []
	var box := contents()
	for id in ItemDefs.order():
		var n: int = _world.inventory.count(id) if side == 0 else int(box.get(id, 0))
		if n > 0 and not (side == 0 and NOT_STORABLE.has(id)):
			out.append(id)
	return out


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pickup"):
		set_open(false)
	elif event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
		_side = 0
		refresh()
	elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
		_side = 1
		refresh()
	elif event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		_step(-1)
	elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		_step(1)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		var key := event as InputEventKey
		move_selected(key != null and key.shift_pressed)
	elif not (event.is_action_pressed("craft") or event.is_action_pressed("map")):
		return
	get_viewport().set_input_as_handled()


func _step(by: int) -> void:
	var count := _ids(_side).size()
	if count > 0:
		_selected[_side] = posmod(clampi(_selected[_side], 0, count - 1) + by, count)
	refresh()


func refresh() -> void:
	_stats.text = ""
	for side in 2:
		var column := _columns[side]
		for child in column.get_children():
			column.remove_child(child)
			child.queue_free()
		var title := Label.new()
		title.text = "PACK" if side == 0 else "CHEST"
		title.add_theme_color_override("font_color", TITLE_COLOR if side == _side else HINT_COLOR.darkened(0.35))
		column.add_child(title)
		var ids := _ids(side)
		if ids.is_empty():
			var none := Label.new()
			none.text = "empty"
			none.add_theme_color_override("font_color", HINT_COLOR.darkened(0.35))
			column.add_child(none)
			continue
		var at: int = clampi(_selected[side], 0, ids.size() - 1)
		_selected[side] = at
		if side == _side:
			var quality: int = _world.inventory.quality(ids[at]) if side == 0 else _quality(ids[at])
			_stats.text = ItemStats.quality_prefix(quality) + ", ".join(ItemStats.lines(ids[at]))
		var first := clampi(at - ROWS / 2, 0, maxi(0, ids.size() - ROWS))
		for i in range(first, mini(first + ROWS, ids.size())):
			var n: int = _world.inventory.count(ids[i]) if side == 0 else int(contents()[ids[i]])
			column.add_child(_row(ids[i], n, side == _side and i == at))


func _row(id: String, n: int, selected: bool) -> Control:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = SELECT_COLOR if selected else Color(0, 0, 0, 0)
	panel.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	panel.add_child(row)
	var atlas := AtlasTexture.new()
	atlas.atlas = _icons
	atlas.region = Rect2(ItemDefs.icon_index(id) * ICON, 0, ICON, ICON)
	var icon := TextureRect.new()
	icon.texture = atlas
	row.add_child(icon)
	var label := Label.new()
	label.text = "%s %d" % [ItemDefs.display_name(id), n]
	row.add_child(label)
	return panel
