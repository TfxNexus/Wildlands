class_name SlotTools
extends RefCounted
## Shared by the inventory and chest screens: icon buttons, search, category filter and
## the floating tooltip. Nothing here changes the size of a window.

const WAIT := 0.4  # seconds on a button before its name shows
const FILTERS: Array[String] = ["all", "tools", "armour", "food", "materials"]
const ROW := 16
## 9x9 pictures, one string per row.
const ICONS := {
	"search": [".........", "..###....", ".#...#...", ".#...#...", ".#...#...", "..###....", ".....#...", "......#..", "........."],
	"all": [".........", ".###.###.", ".###.###.", ".###.###.", ".........", ".###.###.", ".###.###.", ".###.###.", "........."],
	"tools": [".......##", "......###", ".....###.", "....###..", ".#.###...", "..###....", "..##.....", ".#..#....", "#........"],
	"armour": [".........", ".#######.", ".#######.", ".#######.", ".#######.", "..#####..", "...###...", "....#....", "........."],
	"food": ["....#....", "...#.....", "..##.##..", ".#######.", ".#######.", ".#######.", "..#####..", "..##.##..", "........."],
	"materials": [".........", "...###...", ".##...##.", ".#.###.#.", ".#..#..#.", ".#..#..#.", ".##.#.##.", "...###...", "........."],
	"sort": [".........", ".#######.", ".........", ".#####...", ".........", ".###.....", ".........", ".#.......", "........."],
	"take_all": [".#.....#.", ".##...##.", "..##.##..", "...###...", ".#..#..#.", ".##...##.", "..##.##..", "...###...", "....#...."],
	"deposit": ["....#....", "...###...", "..##.##..", ".##...##.", ".#..#..#.", "...###...", "..##.##..", ".##...##.", ".#.....#."],
	"restock": [".........", "...###...", "...###...", ".#######.", "..#####..", "...###...", "....#....", ".........", ".#######."],
	"close": [".........", ".##...##.", ".###.###.", "..#####..", "...###...", "..#####..", ".###.###.", ".##...##.", "........."],
	"left": [".........", ".....##..", "....##...", "...##....", "..##.....", "...##....", "....##...", ".....##..", "........."],
	"right": [".........", "..##.....", "...##....", "....##...", ".....##..", "....##...", "...##....", "..##.....", "........."],
	"pin": [".........", "..#####..", "...###...", "...###...", "..#####..", ".#######.", "....#....", "....#....", "........."],
	"less": [".........", ".........", ".........", ".#######.", ".#######.", ".........", ".........", ".........", "........."],
	"more": [".........", "...##....", "...##....", ".######..", ".######..", "...##....", "...##....", ".........", "........."],
	"box": [".........", ".#######.", ".#.....#.", ".#.....#.", ".#.....#.", ".#.....#.", ".#.....#.", ".#######.", "........."],
	"ticked": [".......##", ".####.##.", ".#...##..", ".##.##.#.", ".#####.#.", ".#.#...#.", ".#.....#.", ".#######.", "........."],
	"tick": [".........", ".......#.", "......##.", ".#...##..", ".##.##...", "..###....", "...#.....", ".........", "........."],
	"stack": [".#######.", ".........", "....#....", "...###...", "..#####..", ".#######.", "...###...", "...###...", "........."],
}

var search := LineEdit.new()
var tip := PanelContainer.new()
var category := 0

var _tip_text := Label.new()
var _pointed: Button    # the button under the mouse
var _waited := 0.0
var _title: Control     # hidden while the search box takes its place
var _search_button: Button
var _filter_button: Button
var _changed := Callable()


func _init() -> void:
	tip.add_theme_stylebox_override("panel", UiStyle.box("tip", 4, 2))
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.visible = false
	_tip_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.add_child(_tip_text)


static func picture(name: String) -> ImageTexture:
	return draw_icon(ICONS[name])


## Nine rows of nine: a # is a pixel.
static func draw_icon(rows: Array) -> ImageTexture:
	var image := Image.create_empty(9, 9, false, Image.FORMAT_RGBA8)
	for y in 9:
		for x in 9:
			if rows[y][x] == "#":
				image.set_pixel(x, y, Color("fff2b0"))
	return ImageTexture.create_from_image(image)


## A heading row of fixed height; buttons go on its right.
static func bar(into: Control, title: Label) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	row.custom_minimum_size = Vector2(0, ROW)
	title.add_theme_color_override("font_color", Color("ffe9a8"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	into.add_child(row)
	return row


## `about` returns the tooltip text, so it can name what the next press does.
func button(row: HBoxContainer, icon: String, about: Callable, action: Callable) -> Button:
	var made := Button.new()
	made.icon = picture(icon)
	made.focus_mode = Control.FOCUS_NONE  # the keyboard stays with the slots
	made.custom_minimum_size = Vector2(15, ROW - 1)
	made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.dress(made, "button", "button_lit", "button_down", 2, 2)
	made.set_meta("about", about)
	made.pressed.connect(action)
	made.mouse_entered.connect(func() -> void:
		_pointed = made
		_waited = 0.0)
	made.mouse_exited.connect(func() -> void:
		if _pointed == made:
			_pointed = null)
	row.add_child(made)
	return made


## A search button and a filter button. The search box covers the heading when open.
func add_finders(row: HBoxContainer, title: Control, changed: Callable) -> void:
	_title = title
	_changed = changed
	search.placeholder_text = "Search"
	search.visible = false
	search.context_menu_enabled = false
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.add_theme_stylebox_override("normal", UiStyle.box("field", 3, 0))
	search.text_changed.connect(func(_text: String) -> void: _changed.call())
	search.text_submitted.connect(func(_text: String) -> void: search.release_focus())
	search.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):  # Esc leaves the box, not the screen
			close_search()
			search.accept_event())
	row.add_child(search)
	_search_button = button(row, "search", func() -> String: return "Search", toggle_search)
	_filter_button = button(row, FILTERS[0], func() -> String: return "Show: " + FILTERS[category], next_filter)


func toggle_search() -> void:
	if search.visible:
		close_search()
		return
	_title.visible = false
	search.visible = true
	search.grab_focus()
	search.edit()


func close_search() -> void:
	if search.is_inside_tree():   # talking has none
		search.release_focus()
	search.text = ""
	search.visible = false
	if _title != null:
		_title.visible = true
	if _changed.is_valid():
		_changed.call()


func next_filter() -> void:
	category = (category + 1) % FILTERS.size()
	_filter_button.icon = picture(FILTERS[category])
	_changed.call()


## Back to showing everything, as a screen opens.
func reset() -> void:
	category = 0
	_pointed = null
	tip.visible = false
	if _filter_button != null:
		_filter_button.icon = picture(FILTERS[0])
	close_search()


func matches(id: String) -> bool:
	var wanted := search.text.strip_edges()
	# "wood" and "stone" find every kind, also oak and granite, which are the items of that name
	if wanted != "" and not (ItemDefs.display_name(id) + " " + ItemDefs.group(id) + " " + id).containsn(wanted):
		return false
	return category == 0 or ChestSlots.group(id) == category - 1


## Shows the item's text at once, or a button's name after a short wait.
## Call every frame; `item` is "" when the mouse is on no item.
func update_tip(item: String, at: Vector2, area: Vector2, delta: float) -> void:
	var text := item
	if text == "" and _pointed != null:
		_waited += delta
		if _waited >= WAIT:
			text = (_pointed.get_meta("about") as Callable).call()
	tip.visible = text != ""
	if not tip.visible:
		return
	_tip_text.text = text
	tip.reset_size()
	tip.position = (at + Vector2(8, -14)).clamp(Vector2.ZERO, (area - tip.size).max(Vector2.ZERO)).round()
