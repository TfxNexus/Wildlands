class_name HoldingsPage
extends VBoxContainer
## "Yours" beside the full map (3.0, D-145): every settlement, outpost and trade route of yours. A
## click moves the map there and tells how things are. The buttons above show or hide one kind
## of thing on the map. What there is: holdings.gd.

const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const BAD := Color("ff9a86")
const LOOK := 2.0               # seconds until it is counted again

var chosen: Variant = null      # the cell of a place, or the id of a route
var places: Array[Holdings.Place] = []

var _world: Node2D
var _view: MapView
var _kinds := {}                # group -> Button
var _list := VBoxContainer.new()
var _entries := {}              # what `chosen` can be -> Button
var _wait := 0.0
var _of := []                   # what the list was made from


func _init(world: Node2D, view: MapView) -> void:
	_world = world
	_view = view
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 3)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	add_child(row)
	for group in Holdings.GROUPS:
		var id: String = group["id"]
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.icon = Discoveries.picture_of(group["icon"])
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.custom_minimum_size = Vector2(19, 18)
		UiStyle.dress(button, "button", "button_lit", "button_down", 2, 1)
		button.tooltip_text = "%s: click to show or hide" % group["name"]
		button.pressed.connect(func() -> void:
			if not Holdings.hidden.erase(id):
				Holdings.hidden[id] = true
			_show_kinds())
		row.add_child(button)
		_kinds[id] = button
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 1)
	scroll.add_child(_list)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not Holdings.waiting.is_empty() and _world.landmarks.prepare(Holdings.waiting[0] * Landmarks.REGION):   # a little each frame
		_wait = 0.0
	_wait -= delta
	if _wait <= 0.0:
		refresh()


func _show_kinds() -> void:
	for id: String in _kinds:
		(_kinds[id] as Button).set_pressed_no_signal(not Holdings.hidden.has(id))
		(_kinds[id] as Button).self_modulate.a = 0.45 if Holdings.hidden.has(id) else 1.0
	_view.yours = places
	_view.queue_redraw()


## Counts everything again. The list is only made anew if it changed, so it doesn't jump while you scroll.
func refresh() -> void:
	_wait = LOOK
	var here := Levels.flat(_world.world_to_cell(_world.player.position))
	places = Holdings.all(_world, here)
	_show_kinds()
	var rows := []
	for one in places:
		var note: String = Waypoints.bearing(here, one.cell) + ["", ", caves", ", the Deeps", ", the Core", ", a dungeon"][-Levels.layer(one.cell)]
		if one.is_town:
			note = "%s, %s" % [Settlement.rank(GameState.settlements[one.cell]["rank"])["name"], note]
		var lines := Holdings.news(_world, one)
		var bad := lines.filter(func(line: Array) -> bool: return line[1]).size()
		rows.append([one.cell, Holdings.icon(one), Holdings.title(one), note, lines if chosen == one.cell else [], bad, "Settlements" if one.is_town else "Outposts"])
	for route: Dictionary in GameState.routes:
		var cargo: String = "Carries nothing" if route["cargo"].is_empty() else "Carries " + Trade.words(route["cargo"])
		var waits: bool = route["why"] != "" and int(route["leg"]) == Trade.HOME
		rows.append([int(route["id"]), Trade.ICONS[route["by"]], "To %s" % Trade.name_of(route["to"]), "from %s" % Trade.name_of(route["from"]),
			[[Trade.status(route), waits], [cargo, false]] if chosen is int and chosen == int(route["id"]) else [], int(waits), "On the way"])
	if rows == _of and _list.get_child_count() > 0:
		return
	_of = rows
	_entries.clear()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	if rows.is_empty():
		_line("Nothing is yours yet. Put down a bed, a chest or a banner, and you find it here again.", HINT_COLOR)
	var heading := ""
	for row: Array in rows:
		if row[6] != heading:
			heading = row[6]
			_line(heading, TITLE_COLOR)
		_add_entry(row)


func _line(words: String, colour: Color, inset: int = 0) -> void:
	var label := CraftMenu.text(colour, words)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 146 - inset
	var around := MarginContainer.new()
	around.add_theme_constant_override("margin_left", inset)
	around.add_child(label)
	_list.add_child(around)


func _add_entry(row: Array) -> void:
	var entry := Button.new()
	entry.focus_mode = Control.FOCUS_NONE
	entry.text = "%s\n%s" % [row[2], row[3]]
	entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
	entry.clip_text = true
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lit: bool = typeof(chosen) == typeof(row[0]) and chosen == row[0]
	var style := UiStyle.box("button_lit" if lit else "button", 18, 1)
	for state: String in ["normal", "hover", "pressed"]:
		entry.add_theme_stylebox_override(state, style)
	var picture := Discoveries.picture_of(row[1])
	var bad: bool = row[5] > 0
	entry.draw.connect(func() -> void:
		entry.draw_texture(picture, Vector2(4, roundf(entry.size.y / 2.0) - 5.0))
		if bad:   # something is wrong there
			entry.draw_rect(Rect2(entry.size.x - 10, 5, 4, 8), BAD)
			entry.draw_rect(Rect2(entry.size.x - 10, 15, 4, 3), BAD))
	entry.pressed.connect(go.bind(row[0]))
	_list.add_child(entry)
	_entries[row[0]] = entry
	for line: Array in row[4]:
		_line(line[0], BAD if line[1] else HINT_COLOR, 8)


## Moves the map to one of them and opens its lines.
func go(to: Variant) -> void:
	chosen = to
	if to is Vector2i:
		_view.centre = Vector2(to)
	else:
		_view.centre = Trade.where(Trade.by_id(to))
	if _view.zoom < 2:
		_view.set_zoom(2)
	_world.minimap.screen.refresh.call_deferred()   # the layer may be another; not while the pressed button is still busy
