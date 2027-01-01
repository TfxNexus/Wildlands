class_name ForgeMenu
extends CanvasLayer
## The page at the anvil (3.3, D-159): your gear on the left, and what you can make of the chosen
## piece on the right: the next upgrade, and the enchantments that suit it. Opens with a right
## click on an anvil. The rules are in forge.gd.

signal toggled(open: bool)

const ACROSS := 4
const CARD := Vector2(142, 31)
const HIGH := 196
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const GOOD := Color("9fe08a")
const BAD := Color("ff9a86")

var is_open := false
var chosen := -1               # a slot of the bag

var _world: Node2D
var _root := Control.new()
var _grid := GridContainer.new()
var _slots := {}               # bag slot -> Button
var _picture: Button
var _name := CraftMenu.text(TITLE_COLOR)
var _facts := CraftMenu.text(HINT_COLOR)
var _upgrade: Button
var _heading := CraftMenu.text(TITLE_COLOR, "Enchant")
var _cards := GridContainer.new()
var _empty := CraftMenu.text(HINT_COLOR, "You carry no gear.\nMake a tool, a weapon\nor armour first.")
var _right := VBoxContainer.new()


func _init(world: Node2D) -> void:
	_world = world
	layer = 11


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Hud.make_theme()
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(7))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	var title := CraftMenu.text(TITLE_COLOR, "WORK ON YOUR GEAR")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_button(top, "X", set_open.bind(false))

	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 7)
	box.add_child(halves)
	var field := PanelContainer.new()
	field.add_theme_stylebox_override("panel", UiStyle.box("field", 3, 3))
	halves.add_child(field)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(ACROSS * (Hud.SLOT + 1) + 8, HIGH)
	field.add_child(scroll)
	_grid.columns = ACROSS
	_grid.add_theme_constant_override("h_separation", 1)
	_grid.add_theme_constant_override("v_separation", 1)
	scroll.add_child(_grid)

	_right.add_theme_constant_override("separation", 4)
	_right.custom_minimum_size.x = CARD.x * 2 + 4
	halves.add_child(_right)
	_right.add_child(_empty)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 5)
	_right.add_child(head)
	_picture = Hud.make_slot()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(_picture)
	var about := VBoxContainer.new()
	about.add_theme_constant_override("separation", 1)
	head.add_child(about)
	about.add_child(_name)
	about.add_child(_facts)
	_upgrade = _button(_right, "", func() -> void: _world.forge.upgrade(chosen))
	_upgrade.custom_minimum_size = Vector2(CARD.x * 2 + 4, CARD.y)
	_upgrade.draw.connect(_draw_upgrade)
	_right.add_child(_heading)
	_cards.columns = 2
	_cards.add_theme_constant_override("h_separation", 4)
	_cards.add_theme_constant_override("v_separation", 3)
	_right.add_child(_cards)
	_world.inventory.changed.connect(refresh)


func _button(into: Control, text: String, action: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(action)
	into.add_child(made)
	return made


func set_open(value: bool) -> void:
	if value == is_open:
		return
	is_open = value
	_root.visible = value
	if value:
		chosen = _world.inventory.selected   # what you hold, if it is gear
		refresh()
	toggled.emit(value)


func choose(index: int) -> void:
	chosen = index
	refresh()


func refresh() -> void:
	if not is_open:
		return
	var pieces: Array[int] = _world.forge.pieces()
	if not chosen in pieces:
		chosen = pieces[0] if not pieces.is_empty() else -1
	for old in _grid.get_children():
		_grid.remove_child(old)
		old.queue_free()
	_slots.clear()
	for index in pieces:
		var slot := Hud.make_slot()
		_grid.add_child(slot)
		var stack: Array = _world.inventory.slots[index]
		var make: int = _world.inventory.make_at(index)
		Hud.fill_slot(slot, [stack[0], 1, make])
		Hud.mark_slot(slot, index == chosen)
		slot.tooltip_text = ItemStats.named(stack[0], make) + ("\nYou wear this" if _world.forge.is_worn(index) else "")
		slot.pressed.connect(choose.bind(index))
		_slots[index] = slot
	for part in _right.get_children():
		part.visible = (part == _empty) == (chosen < 0)
	for old in _cards.get_children():
		_cards.remove_child(old)
		old.queue_free()
	if chosen < 0:
		return
	var id: String = _world.inventory.slots[chosen][0]
	var make: int = _world.inventory.make_at(chosen)
	Hud.fill_slot(_picture, [id, 1, make])
	_name.text = ItemStats.named(id, make)
	_facts.text = _numbers(id, make)
	_upgrade.disabled = _world.forge.why_not_upgrade(chosen) != ""
	_upgrade.queue_redraw()
	_heading.text = "Enchant" if Gear.enchantment(make) == 0 else "Enchant (takes the place of %s)" % Gear.spell(make)["name"]
	for spell: Dictionary in Gear.spells_for(id):
		var card := _button(_cards, "", func() -> void: _world.forge.enchant(chosen, spell))
		card.custom_minimum_size = CARD
		card.disabled = _world.forge.why_not_enchant(chosen, spell) != ""
		card.draw.connect(_draw_spell.bind(card, spell))


## The lines of its description with a number that work on it can change.
static func _numbers(id: String, make: int) -> String:
	var out := PackedStringArray()
	for line in ItemStats.lines(id, make):
		if ["Damage", "Defence", "Blocks", "Stamina", "Chop power", "Mine power", "Arrows hit"].any(line.begins_with):
			out.append(line)
	return ", ".join(out)


## "Damage 9 > 10": what an upgrade changes.
static func changes(id: String, make: int) -> String:
	var now := ItemStats.lines(id, make)
	var then := ItemStats.lines(id, make + 10)
	var out := PackedStringArray()
	for line in then:
		if not line in now and not line.begins_with("Stamina"):
			var number := line.get_slice(" ", line.get_slice_count(" ") - 1)
			var words := line.trim_suffix(number)
			var old := ""
			for before in now:
				if before.begins_with(words):
					old = before.trim_prefix(words) + " > "
			out.append(words + old + number)
	return ", ".join(out)


func _draw_upgrade() -> void:
	if chosen < 0:
		return
	var id: String = _world.inventory.slots[chosen][0]
	var make: int = _world.inventory.make_at(chosen)
	var font := _upgrade.get_theme_font("font")
	_upgrade.draw_texture_rect(Icons.texture("hammer"), Rect2(5, 7, 16, 16), false)
	var costs := Forge.upgrade_cost(id, make)
	if costs.is_empty():
		_upgrade.draw_string(font, Vector2(26, 18), "+%d is as good as it gets" % Gear.level(make), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, GOOD)
		return
	_upgrade.draw_string(font, Vector2(26, 12), "Upgrade to +%d" % (Gear.level(make) + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, TITLE_COLOR)
	_upgrade.draw_string(font, Vector2(26, 24), changes(id, make), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, HINT_COLOR)
	_draw_costs(_upgrade, costs, Vector2(222, 9))


func _draw_spell(card: Button, spell: Dictionary) -> void:
	var font := card.get_theme_font("font")
	var there: bool = chosen >= 0 and Gear.enchantment(_world.inventory.make_at(chosen)) == int(spell["n"])
	card.draw_texture_rect(Hud.gem_picture(Color(spell["color"])), Rect2(6, 4, 7, 7), false)
	card.draw_string(font, Vector2(19, 12), spell["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, TITLE_COLOR)
	card.draw_string(font, Vector2(6, 25), spell["words"], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, HINT_COLOR)
	if there:
		card.draw_string(font, Vector2(CARD.x - 34, 12), "On it", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, GOOD)
	else:
		_draw_costs(card, spell["inputs"], Vector2(CARD.x - 4 - 28 * spell["inputs"].size(), 3))


## Small pictures with how many it takes, red if you lack them.
func _draw_costs(card: Button, costs: Dictionary, at: Vector2) -> void:
	var font := card.get_theme_font("font")
	for id: String in costs:
		var need := int(costs[id])
		var enough := Crafting.costless or Crafting.have(id, _world.inventory) >= need
		card.draw_texture_rect(Icons.texture(Crafting.members(id)[0]), Rect2(at, Vector2(12, 12)), false)
		card.draw_string(font, at + Vector2(13, 10), str(need), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, GOOD if enough else BAD)
		at.x += 28.0


func _process(_delta: float) -> void:
	if is_open and _world.is_over():
		set_open(false)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		set_open(false)
	elif not (event.is_action_pressed("craft") or event.is_action_pressed("map")):
		return
	get_viewport().set_input_as_handled()
