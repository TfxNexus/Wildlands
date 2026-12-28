class_name BuildBar
extends PanelContainer
## The buttons beside the world while you build in creative mode. They only press what is in
## build_tools.gd. Pointing at one tells what it does and its key.

const ACROSS := 3
const BUTTON := Vector2(17, 16)
const ICONS := {
	"brush": [".......##", "......##.", ".....##..", "....##...", "...##....", ".###.....", "####.....", "###......", "........."],
	"line": [".......##", ".......##", "......#..", ".....#...", "....#....", "...#.....", "..#......", "##.......", "##......."],
	"box": [".........", ".#######.", ".#######.", ".#######.", ".#######.", ".#######.", ".#######.", ".#######.", "........."],
	"frame": [".........", ".#######.", ".#######.", ".##...##.", ".##...##.", ".##...##.", ".#######.", ".#######.", "........."],
	"fill": ["...#.....", "..#.#....", "..#..#...", ".######..", "#######..", ".#####.#.", "..###..#.", "...#..###", "......###"],
	"replace": [".####....", ".####.#..", ".####.##.", ".########", "......##.", "...##.#..", "...####..", "...####..", "...####.."],
	"pick": ["......##.", ".....####", "...#.###.", "....###..", "...#.##..", "..#.#..#.", ".#.#.....", "##.#.....", "##......."],
	"select": ["##.##.##.", "#.......#", "........#", "#........", "#.......#", "........#", "#........", "#.......#", ".##.##.##"],
	"paste": ["..###....", "#######..", "#.....#..", "#.######.", "#.#....#.", "#.#....#.", "###....#.", "..#....#.", "..######."],
	"copy": ["######...", "#....#...", "#....#...", "#..######", "#..#....#", "####....#", "...#....#", "...#....#", "...######"],
	"save": ["########.", "#.#..#.##", "#.#..#..#", "#.####..#", "#.......#", "#.#####.#", "#.#...#.#", "#.#####.#", "#########"],
	"delete": ["...###...", ".#######.", ".........", ".#######.", ".#.#.#.#.", ".#.#.#.#.", ".#.#.#.#.", ".#.#.#.#.", ".#######."],
	"turn": ["..####...", ".#....#.#", "#......##", "#.....###", "#........", "#.......#", "#.......#", ".#.....#.", "..#####.."],
	"mirror": ["....#....", "..#...#..", ".##.#.##.", "###...###", "###.#.###", "###...###", ".##.#.##.", "..#...#..", "....#...."],
	"undo": ["..#......", ".##......", "#######..", ".##....#.", "..#.....#", "........#", "........#", ".......#.", "...####.."],
	"redo": ["......#..", "......##.", "..#######", ".#....##.", "#.....#..", "#........", "#........", ".#.......", "..####..."],
	"layers": ["....#....", "..#####..", "#########", "..#####..", "#...#...#", ".##...##.", "#..###..#", ".##...##.", "...###..."],
	"tiles": ["####.####", "####.####", "####.####", "####.####", ".........", "####.####", "####.####", "####.####", "####.####"],
	"done": [".........", ".......#.", "......##.", ".#...##..", ".##.##...", "..###....", "...#.....", ".........", "........."],
}
const TIPS := {
	"brush": "Brush: hold and draw", "line": "Line: drag from end to end", "box": "Box: drag, filled in",
	"frame": "Frame: drag, only the edge. Good for walls", "fill": "Fill: everything joined that looks the same",
	"replace": "Replace: every tile like the one you click, around you or in the selection",
	"pick": "Pick a tile from the world (or middle click)", "select": "Select: drag a box, then copy or save it",
	"paste": "Paste what you copied (Ctrl+V)",
}

signal tiles_wanted
signal save_wanted
signal done

var _tools: BuildTools
var _world: Node2D
var _held := TextureRect.new()
var _size := Button.new()
var _buttons := {}   # name -> Button


func _init(world: Node2D) -> void:
	_world = world
	_tools = world.creative.tools


func _ready() -> void:
	add_theme_stylebox_override("panel", Hud.panel_style(3))
	mouse_filter = Control.MOUSE_FILTER_STOP
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 2)
	add_child(body)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 2)
	body.add_child(top)
	_held.custom_minimum_size = Vector2(20, 20)
	_held.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_held.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(_held)
	_size.custom_minimum_size = Vector2(31, 0)
	_size.focus_mode = Control.FOCUS_NONE
	_size.pressed.connect(_tools.next_size)
	top.add_child(_size)
	var grid := GridContainer.new()
	grid.columns = ACROSS
	grid.add_theme_constant_override("h_separation", 1)
	grid.add_theme_constant_override("v_separation", 1)
	body.add_child(grid)
	for tool_name in BuildTools.TOOLS:
		_add(grid, tool_name, _tools.choose.bind(tool_name))
	_add(grid, "copy", _tools.copy)
	_add(grid, "delete", _tools.clear_selection)
	_add(grid, "save", save_wanted.emit)
	_add(grid, "turn", _tools.turn)
	_add(grid, "mirror", _tools.mirror)
	_add(grid, "layers", _tools.next_layer)
	_add(grid, "undo", _tools.undo)
	_add(grid, "redo", _tools.redo)
	_add(grid, "tiles", tiles_wanted.emit)
	_add(grid, "done", done.emit)
	_tools.changed.connect(refresh)
	refresh()


func _add(grid: Control, named: String, action: Callable) -> void:
	var button := Button.new()
	button.icon = SlotTools.draw_icon(ICONS[named])
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.focus_mode = Control.FOCUS_NONE  # the keyboard stays with you
	button.custom_minimum_size = BUTTON
	button.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.3))
	button.pressed.connect(func() -> void: action.call())
	grid.add_child(button)
	_buttons[named] = button


func refresh() -> void:
	var brush: String = _world.creative.brush
	_held.texture = null if brush == "" else CreativePictures.tile(TileDefs.id_of(brush))
	_held.tooltip_text = brush.capitalize()
	var across: int = BuildTools.SIZES[_tools.size]
	_size.text = "%dx%d" % [across, across]
	_size.tooltip_text = "Brush size (mouse wheel)"
	for named: String in _buttons:
		var on: bool = named == _tools.tool
		var look := ["button_down", "button_down"] if on else ["button", "button_lit"]
		UiStyle.dress(_buttons[named], look[0], look[1], "button_down", 2, 2)
		_buttons[named].tooltip_text = TIPS.get(named, "")
	_buttons["layers"].tooltip_text = "Taking away and pasting: %s" % BuildTools.LAYERS[_tools.layer]
	_buttons["copy"].tooltip_text = "Copy the selection (Ctrl+C)"
	_buttons["delete"].tooltip_text = "Take away what is built in the selection (Del)"
	_buttons["save"].tooltip_text = "Save the selection as a blueprint"
	_buttons["turn"].tooltip_text = "Turn what you paste (R)"
	_buttons["mirror"].tooltip_text = "Mirror what you paste (T)"
	_buttons["undo"].tooltip_text = "Undo (Ctrl+Z)"
	_buttons["redo"].tooltip_text = "Redo (Ctrl+Y)"
	_buttons["tiles"].tooltip_text = "Other tiles and blueprints (%s)" % Keybinds.name_of("creative")
	_buttons["done"].tooltip_text = "Done building (Esc)"
	for named: String in ["copy", "delete", "save"]:
		_buttons[named].disabled = not _tools.selection.has_area()
	for named: String in ["paste", "turn", "mirror"]:
		_buttons[named].disabled = _tools.clipboard == null
	for named: String in ["brush", "line", "box", "frame", "fill", "replace"]:
		_buttons[named].disabled = brush == ""
	_buttons["undo"].disabled = not _tools.can_undo()
	_buttons["redo"].disabled = not _tools.can_redo()
