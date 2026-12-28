class_name CreativeMenu
extends CanvasLayer
## The creative panel (B, or from the Esc menu). Mouse driven. UI only: see creative.gd.

signal toggled(open: bool)

const BIOMES := ["grassland", "beach", "desert", "snow", "mountains"]
const SITES := ["ruin", "wreck", "cave"]
const BRUSHES := ["GRASS", "FOREST_FLOOR", "SAND", "DESERT", "SNOW", "STONE_FLOOR",
	"WATER", "FOREST", "SNOW_FOREST", "PALM", "BUSH", "ROCK", "ORE", "CACTUS", "STUMP",
	"FLOOR", "WALL", "DOOR", "BED", "STORAGE", "CAMPFIRE", "LEANTO",
	"FURNACE", "TORCH", "ANVIL", "CAVE_WALL", "CAVE_FLOOR", "COPPER_ORE", "COAL", "IRON_ORE", "GOLD_ORE"]
const TABS := ["Cheats", "Items", "Spawn", "Travel", "Build"]

var is_open := false

var _creative: Creative
var _world: Node2D
var _root := Control.new()
var _body := VBoxContainer.new()
var _tab := 0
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
			var time := _row()
			_button(time, "Morning", _creative.set_time.bind(Creative.DAWN))
			_button(time, "Noon", _creative.set_time.bind(Creative.NOON))
			_button(time, "Night", _creative.set_time.bind(Creative.NIGHT))
			_button(time, "Next day", _creative.next_day)
		"Items":
			var scroll := ScrollContainer.new()
			scroll.custom_minimum_size = Vector2(400, 150)
			scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			_body.add_child(scroll)
			var grid := GridContainer.new()
			grid.columns = 5
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			scroll.add_child(grid)
			for id in ItemDefs.order():
				_button(grid, ItemDefs.display_name(id), _creative.give.bind(id, 10)).tooltip_text = ItemStats.describe(id)
			_button(_row(), "Give everything", _creative.give_all)
		"Spawn":
			var grid := _grid(3)
			_button(grid, "Slime", _creative.spawn.bind("slime"))
			for def: Dictionary in ItemDefs.load_json(AnimalSpawner.PATH):
				var id: String = def["id"]
				_button(grid, id.capitalize(), _creative.spawn.bind(id))
			var water := _grid(4)
			for def: Dictionary in WaterLife.defs():
				var id: String = def["id"]
				_button(water, id.capitalize(), _creative.spawn.bind(id))
			var bosses := _row()
			for id: String in _world.bosses.ids():
				_button(bosses, _world.bosses.display_name(id), _travel.bind(_world.bosses.summon.bind(id)))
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
			var grid := _grid(4)
			for tile: String in BRUSHES:
				_button(grid, tile.capitalize(), _pick_brush.bind(tile))
			_note("Pick a tile, then paint with the mouse.")
	_note("%s or Esc closes" % Keybinds.name_of("creative"))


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
