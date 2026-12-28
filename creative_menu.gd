class_name CreativeMenu
extends CanvasLayer
## The creative panel (B, or from the Esc menu). Mouse driven. UI only: see creative.gd.

signal toggled(open: bool)

const BIOMES := ["grassland", "beach", "desert", "snow", "mountains"]
const SITES := ["ruin", "wreck", "cave"]
const TABS := ["Cheats", "Items", "Spawn", "Travel", "Build"]
const KINDS: Array[String] = ["All", "Tools", "Wear", "Food", "Build", "Other"]
const CARD := 40          # px, one picture you can click
const CARDS_ACROSS := 10

var is_open := false

var _creative: Creative
var _world: Node2D
var _root := Control.new()
var _body := VBoxContainer.new()
var _tab := 0
var _query := ""          # what is typed in the search box
var _kind := 0            # which of KINDS the items are narrowed to
var _cards: Array[Dictionary] = []   # {"card", "words", "kind"} on the open tab
var _under_mouse := Label.new()      # names the picture you point at
var _hint := Label.new()  # shows what the mouse brush is doing while the panel is closed


func _init(world: Node2D) -> void:
	_world = world
	_creative = world.creative


func _ready() -> void:
	layer = 11
	_hint.theme = Hud.make_theme()
	_hint.position = Vector2(6, 92)
	add_child(_hint)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Hud.make_theme()
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(8))
	center.add_child(panel)
	_body.custom_minimum_size = Vector2(270, 0)
	_body.add_theme_constant_override("separation", 4)
	panel.add_child(_body)


func set_open(value: bool) -> void:
	if value == is_open or (value and (not _creative.enabled() or _world.is_over())):
		return
	is_open = value
	_root.visible = value
	_hint.text = ""
	if value:
		_creative.brush = ""
		_build()
	elif _creative.brush != "":
		_hint.text = "Painting %s: left paint, right undo, Esc stop" % _creative.brush.capitalize()
	toggled.emit(value)


func _build() -> void:
	_cards.clear()
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var tabs := _row()
	for i in TABS.size():
		var b := _button(tabs, TABS[i], _show_tab.bind(i))
		b.disabled = i == _tab
	match TABS[_tab]:
		"Cheats":
			var grid := _grid(2)
			for entry: Array in [["god", "God mode"], ["costless", "Free craft and place"],
					["fast", "Fast walk"], ["noclip", "Walk through things"], ["frozen", "Freeze time"]]:
				var key: String = entry[0]
				_button(grid, "%s: %s" % [entry[1], "On" if _creative.get(key) else "Off"], _flip.bind(key))
			_button(grid, "Character: %s" % _person_name(), _next_person)
			var time := _row()
			_button(time, "Morning", _creative.set_time.bind(Creative.DAWN))
			_button(time, "Noon", _creative.set_time.bind(Creative.NOON))
			_button(time, "Night", _creative.set_time.bind(Creative.NIGHT))
			_button(time, "Next day", _creative.next_day)
		"Items":
			_search_box()
			var kinds := _row()
			for i in KINDS.size():
				_button(kinds, KINDS[i], _show_kind.bind(i)).disabled = i == _kind
			var grid := _card_grid(120)
			for id in ItemDefs.order():
				_card(grid, Icons.texture(id), ItemDefs.display_name(id), id, _creative.give.bind(id, 10), kind_of(id)) \
					.tooltip_text = ItemStats.describe(id)
			_button(_row(), "Give everything", _creative.give_all)
		"Spawn":
			_search_box()
			var grid := _card_grid(CARD * 2 + 4)
			_card(grid, CreativePictures.creature("slime"), "Slime", "slime", _creative.spawn.bind("slime"))
			for def: Dictionary in ItemDefs.load_json(AnimalSpawner.PATH):
				var id: String = def["id"]
				_card(grid, CreativePictures.creature(id), id.capitalize(), id, _creative.spawn.bind(id))
			for def: Dictionary in WaterLife.defs():
				var id: String = def["id"]
				_card(grid, CreativePictures.creature(id), id.capitalize(), id, _creative.spawn.bind(id))
			for id: String in _world.bosses.ids():
				_card(grid, CreativePictures.creature(id), _world.bosses.display_name(id), id, _travel.bind(_world.bosses.summon.bind(id)))
			_button(_row(), "Drop test loot", _creative.drop_loot)
			var last := _row()
			_button(last, "Elite: %s" % ("On" if _creative.elite else "Off"), _flip.bind("elite"))
			_button(last, "Remove all creatures", _creative.clear_enemies)
		"Travel":
			var biomes := _grid(3)
			for biome: String in BIOMES:
				_button(biomes, "Go to " + biome, _travel.bind(_creative.find_biome.bind(biome)))
			var sites := _grid(3)
			for site: String in SITES:
				_button(sites, "Go to " + site, _travel.bind(_creative.find_site.bind(site)))
			var more := _row()
			_button(more, "Back to start", _travel.bind(_creative.go_home))
			_button(more, "Reveal map", _creative.reveal_map)
			if _world.map != null:
				_button(more, "Underground / surface", _travel.bind(_world.caves.toggle))
			_note("Or open the map (%s) and click where you want to be." % Keybinds.name_of("map"))
		"Build":
			_search_box()
			var grid := _card_grid(150)
			for tile in TileDefs.names():
				_card(grid, CreativePictures.tile(TileDefs.id_of(tile)), tile.capitalize(), tile, _pick_brush.bind(tile))
			_note("Pick a tile, then paint with the mouse.")
	_note("%s or Esc closes" % Keybinds.name_of("creative"))


## The box you type in, kept between tabs so you can look the same word up in each.
func _search_box() -> void:
	var row := _row()
	var box := LineEdit.new()
	box.placeholder_text = "Search"
	box.text = _query
	box.clear_button_enabled = true
	box.custom_minimum_size = Vector2(150, 0)
	box.text_changed.connect(func(text: String) -> void:
		_query = text
		_filter())
	row.add_child(box)
	_under_mouse = Label.new()
	_under_mouse.custom_minimum_size = Vector2(220, 0)
	_under_mouse.clip_text = true
	row.add_child(_under_mouse)
	_filter.call_deferred()


## A scrolling field of pictures.
func _card_grid(height: float) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(CARDS_ACROSS * (CARD + 1) + 10, height)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = CARDS_ACROSS
	grid.add_theme_constant_override("h_separation", 1)
	grid.add_theme_constant_override("v_separation", 1)
	scroll.add_child(grid)
	return grid


func _card(grid: GridContainer, picture: Texture2D, title: String, id: String, action: Callable, kind := "") -> Button:
	var card := _button(grid, "", action)
	card.custom_minimum_size = Vector2(CARD, CARD)
	var image := TextureRect.new()
	image.texture = picture
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(image)
	card.mouse_entered.connect(func() -> void: _under_mouse.text = title)
	_cards.append({"card": card, "words": (title + " " + id).to_lower(), "kind": kind})
	return card


## Shows only the pictures that match the search and, for items, the chosen kind.
func _filter() -> void:
	var words := _query.to_lower().strip_edges().split(" ", false)
	var found := 0
	for entry in _cards:
		var fits: bool = entry["kind"] == "" or _kind == 0 or entry["kind"] == KINDS[_kind]
		for word in words:
			fits = fits and String(entry["words"]).contains(word)
		(entry["card"] as Button).visible = fits
		found += 1 if fits else 0
	_under_mouse.text = "Nothing called that" if found == 0 else "%d to pick from" % found


## Which of KINDS an item belongs to.
static func kind_of(id: String) -> String:
	if ItemDefs.slot(id) != "":
		return "Wear"
	if Building.PIECES.has(id) or GroundBlocks.is_block(id):
		return "Build"
	if ItemDefs.tool_kind(id) != "" or ItemDefs.value(id, "damage") > 0.0 or id == "arrow":
		return "Tools"
	if ItemDefs.food_value(id) > 0.0 or ItemDefs.value(id, "drink") > 0.0 or ItemDefs.heal_value(id) > 0.0:
		return "Food"
	return "Other"


func _show_kind(kind: int) -> void:
	_kind = kind
	_build.call_deferred()


func _person_name() -> String:
	for person: Dictionary in CharacterArt.people():
		if person["look"] == GameState.look:
			return person["name"]
	return "Own"


func _next_person() -> void:
	var people := CharacterArt.people()
	var now := people.find_custom(func(person: Dictionary) -> bool: return person["look"] == GameState.look)
	GameState.look = people[(now + 1) % people.size()]["look"].duplicate()
	_build.call_deferred()


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_child(row)
	return row


func _grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_body.add_child(grid)
	return grid


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(46, 0)
	button.focus_mode = Control.FOCUS_NONE  # game keys must not press buttons
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _note(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(label)


func _show_tab(i: int) -> void:
	_tab = i
	_build.call_deferred()


func _flip(key: String) -> void:
	_creative.set(key, not _creative.get(key))
	_creative.apply()
	_build.call_deferred()


func _travel(action: Callable) -> void:
	set_open(false)
	action.call()


func _pick_brush(tile: String) -> void:
	_creative.brush = tile
	set_open(false)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var toggle: bool = key != null and key.pressed and not key.echo and event.is_action_pressed("creative")
	if toggle and _creative.enabled():
		set_open(not is_open)
	elif event.is_action_pressed("ui_cancel") and (is_open or _creative.brush != ""):
		_creative.brush = ""
		_hint.text = ""
		set_open(false)
	else:
		return
	get_viewport().set_input_as_handled()
