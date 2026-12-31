class_name WorksPage
extends VBoxContainer
## The great works of a town (3.0, D-144): a card for each, and below it what the chosen one gives,
## what it is made of and how far it is. On the page of a settlement (settlement_menu.gd). The
## rules are in works.gd.

const WIDE := 290
const CARD := Vector2(57, 58)
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const GOOD := Color("9fe08a")
const BAD := Color("ff9a86")

var town := Settlement.NONE
var chosen := "harbour"

var _world: Node2D
var _cards := {}               # kind -> Button
var _title := CraftMenu.text(TITLE_COLOR)
var _gives := CraftMenu.text(GOOD)
var _needs := HBoxContainer.new()
var _slots := {}               # item id -> [Button, Label]
var _slots_of := ""
var _state := CraftMenu.text(HINT_COLOR)
var _go: Button
var _tick := SlotTools.draw_icon(SettlementMenu.TICK)
var _give: Button


func _init(world: Node2D) -> void:
	_world = world
	add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	add_child(row)
	for one: Dictionary in Works.data()["works"]:
		var kind: String = one["id"]
		var card := Button.new()
		card.toggle_mode = true
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = CARD
		card.tooltip_text = one["how"]
		card.pressed.connect(func() -> void:
			chosen = kind
			refresh())
		card.draw.connect(_draw_card.bind(card, one))
		row.add_child(card)
		_cards[kind] = card
	add_child(_title)
	add_child(_gives)
	_needs.add_theme_constant_override("separation", 6)
	add_child(_needs)
	add_child(_state)
	for label: Label in [_gives, _state]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(WIDE, 20)
	var end := HBoxContainer.new()
	end.add_theme_constant_override("separation", 2)
	add_child(end)
	_go = _button(end, _on_go)
	_give = _button(end, _on_give)
	_give.text = "Give what you carry"


func _button(into: Control, action: Callable) -> Button:
	var made := Button.new()
	made.focus_mode = Control.FOCUS_NONE
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.pressed.connect(action)
	into.add_child(made)
	return made


func _draw_card(card: Button, one: Dictionary) -> void:
	if not GameState.settlements.has(town):
		return
	var cell := Works.find(town, one["id"])
	var picture := Icons.texture(one["icon"])
	var there := cell != Works.NONE
	card.draw_texture_rect(picture, Rect2((CARD.x - 32) / 2.0, 3, 32, 32), false, Color.WHITE if there else Color(1, 1, 1, 0.75))
	var font := get_theme_default_font()
	var wide := font.get_string_size(one["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	card.draw_string(font, Vector2(roundf((CARD.x - wide) / 2.0), 45), one["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, TITLE_COLOR if chosen == one["id"] else Color.WHITE)
	if there and Works.is_done(cell):
		card.draw_texture(_tick, Vector2(CARD.x - 13, 4), GOOD)
	elif there:
		var bar := Rect2(6, 50, CARD.x - 12, 4)
		card.draw_rect(bar, Color(0.08, 0.05, 0.1, 0.7))
		card.draw_rect(Rect2(bar.position, Vector2(bar.size.x * Works.supplied(GameState.works[cell]), 4)), Color("6a5a7c"))
		card.draw_rect(Rect2(bar.position, Vector2(bar.size.x * Works.progress(GameState.works[cell]), 4)), GOOD)


func refresh() -> void:
	if not GameState.settlements.has(town):
		return
	for kind: String in _cards:
		(_cards[kind] as Button).set_pressed_no_signal(kind == chosen)
		(_cards[kind] as Button).queue_redraw()
	var one := Works.def(chosen)
	var cell := Works.find(town, chosen)
	var there := cell != Works.NONE
	var done := Works.is_done(cell)
	_title.text = one["name"] + ("" if not there else ", finished" if done else ", %d%% built" % floori(Works.progress(GameState.works[cell]) * 100.0))
	_gives.text = one["how"]
	_show_needs(one, cell, done)
	var why: String = _world.works.problem(town, chosen)
	_state.add_theme_color_override("font_color", HINT_COLOR)
	_go.visible = not there
	_give.visible = there and not done
	if done:
		_state.text = "Everyone in town is proud of it"
	elif there:
		var stuck: String = GameState.works[cell].get("why", "")
		_state.text = stuck if stuck != "" else "Everyone at work helps, builders most of all. Hit it with your hammer to help too"
		if stuck != "":
			_state.add_theme_color_override("font_color", BAD)
		_give.disabled = not Crafting.costless and not Works.missing(GameState.works[cell]).keys().any(func(id: String) -> bool:
			return Works.takes(id).any(func(each: String) -> bool: return _world.inventory.count(each) > 0))
	else:
		var carried: bool = _world.inventory.count(chosen) > 0
		_state.text = why if why != "" else "You have the plan. Take it in your hand and right click where it should stand" if carried else "%s%s. Settlers bring what it needs from the chests" % [one["where"], _ground(one)]
		_go.text = "Begin" if chosen == Works.WALL else "Take the plan"
		_go.disabled = why != "" or carried


static func _ground(one: Dictionary) -> String:
	return ", on %d x %d tiles" % [int(one["size"][0]), int(one["size"][1])] if one.has("size") else ""


func _show_needs(one: Dictionary, cell: Vector2i, done: bool) -> void:
	if _slots_of != one["id"]:
		_slots_of = one["id"]
		_slots.clear()
		for old in _needs.get_children():
			_needs.remove_child(old)
			old.queue_free()
		for id: String in one["needs"]:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 2)
			var slot := Hud.make_slot()
			slot.mouse_default_cursor_shape = Control.CURSOR_ARROW
			slot.tooltip_text = {"wood": "Logs of any kind", "stone": "Stone of any kind", "cotton_cloth": "Cloth of any kind"}.get(id, ItemDefs.display_name(id))
			line.add_child(slot)
			Hud.fill_slot(slot, [id, 1])
			var words := CraftMenu.text(HINT_COLOR)
			words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(words)
			_needs.add_child(line)
			_slots[id] = [slot, words]
	var there: Dictionary = _world.settlers.stock(town)
	for id: String in _slots:
		var wanted := int(one["needs"][id])
		var given := wanted if done else 0 if cell == Works.NONE else int(GameState.works[cell]["given"].get(id, 0))
		var stock := 0
		for each: String in Works.takes(id):
			stock += int(there.get(each, 0))
		var label: Label = _slots[id][1]
		label.text = "%d of %d" % [given, wanted] + ("" if given >= wanted else "\nchests: %s" % StoresPage.short(stock))
		label.add_theme_color_override("font_color", GOOD if given >= wanted else HINT_COLOR if stock >= wanted - given else BAD)


func _on_go() -> void:
	if _world.works.problem(town, chosen) != "":
		return
	if chosen == Works.WALL:
		_world.works.begin_wall(town)
		_world.audio.play("chime")
	else:
		if _world.drops.room(chosen) < 1:
			_world.hud.toast("Your bag is full")
			return
		_world.inventory.add(chosen, 1)
		for i: int in _world.inventory.slots.size():   # into your hand
			if _world.inventory.slots[i] != null and _world.inventory.slots[i][0] == chosen:
				if i < Inventory.HOTBAR:
					_world.inventory.select(i)
				else:
					_world.inventory.move(i, _world.inventory.selected)
		_world.settlement_menu.set_open(false)
		_world.hud.toast("Right click where the %s should stand. %s" % [String(Works.def(chosen)["name"]).to_lower(), Works.def(chosen)["where"]], 5.0)
		return
	refresh()


func _on_give() -> void:
	var gave: int = _world.works.give(Works.find(town, chosen))
	_world.hud.toast("You gave %d" % gave if gave > 0 else "You carry nothing it needs")
	if gave > 0:
		_world.audio.play("craft")
	refresh()
