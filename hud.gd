class_name Hud
extends CanvasLayer
## Pixel-art HUD built entirely in code: hearts, hunger, item hotbar, hints, toasts, death screen.

const FONT_PATH := "res://assets/fonts/PressStart2P-Regular.ttf"  # big headings
const TEXT_FONT_PATH := "res://assets/fonts/wildpixel.fnt"        # everything else
const SLOT := 20
const BAR := Vector2(54, 4)
const SKY := 13            # px, one picture in weather.png
const MINIMAP_SPACE := 80  # the minimap and coordinates
const TEXT_COLOR := Color("f4efe6")
const SHADOW_COLOR := Color(0.07, 0.04, 0.12, 0.9)
const HELP_HINT := "F1 Controls"
var _inventory: Inventory
var _stats: SurvivalStats
var _root := Control.new()
var _health_bar: ColorRect
var _hunger_bar: ColorRect
var _thirst_bar: ColorRect
var _help_panel: PanelContainer
var _help_grid := GridContainer.new()
var _worn: Label
var _smart: Label
var _edge := TextureRect.new()  # the darker edge of the screen
var _hint: Label
var _stamina_bar: ColorRect
var _warmth_bar: ColorRect
var _boat_bar: ColorRect       # only on a boat of your own
var _air_bar: ColorRect        # only while you need it
var _warmth_icon := TextureRect.new()
var _effects := Label.new()
var _stats_box: PanelContainer
var _hotbar: Array[Button] = []
var _death := Control.new()
var _death_title := Label.new()
var _end_text := Label.new()
var _end_tint := ColorRect.new()
var _clock := Label.new()
var _sky := TextureRect.new()   # the weather
var _year := TextureRect.new()  # the season
var _event := TextureRect.new() # what is going on in the world
var _boss_box := VBoxContainer.new()
var _boss_name: Label
var _boss_fill := ColorRect.new()
var _clock_night := false
var _toast: Label
var _toast_tween: Tween
var _held: Label
var _messages := VBoxContainer.new()   # what is stacked above the hotbar
## Set while a menu that has its own texts is open: hides the line about what you hold.
var quiet := false:
	set(value):
		quiet = value
		_refresh_held()


const REQUESTS := 4
var _requests := VBoxContainer.new()
var _found := PanelContainer.new()    # a place that is new on your map
var _found_tween: Tween
var _asked := PackedStringArray()


var _below_map: VBoxContainer   # what is listed under the corner map


func _ready() -> void:
	layer = 10
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = make_theme()
	add_child(_root)
	_build_vignette()
	_build_stats_panel()
	_build_clock()
	_build_boss_bar()
	_build_hint_panel()
	_build_hotbar()
	_build_messages()
	_build_death_screen()


func setup(inventory: Inventory, stats: SurvivalStats) -> void:
	_inventory = inventory
	_stats = stats
	_inventory.changed.connect(_refresh_inventory)
	_stats.changed.connect(_refresh_stats)
	_refresh_inventory()
	_refresh_stats()


func _process(_delta: float) -> void:
	_edge.visible = GameSettings.vignette
	_hint.visible = GameSettings.hint or _help_panel.visible


## Short floating message above the hotbar, e.g. "+3 Wood".
func toast(text: String, seconds: float = 0.9) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


## Below the map: a place that has just been put on it.
func discovered(icon: Texture2D, text: String) -> void:
	var line := _found.get_child(0)
	(line.get_child(0) as TextureRect).texture = icon
	(line.get_child(1) as Label).text = text
	_found.visible = true
	_found.modulate.a = 1.0
	if _found_tween:
		_found_tween.kill()
	_found_tween = create_tween()
	_found_tween.tween_interval(4.0)
	_found_tween.tween_property(_found, "modulate:a", 0.0, 0.6)
	_found_tween.tween_callback(func() -> void: _found.visible = false)


## True while it says so.
func is_telling() -> bool:
	return _found.visible


func show_death(reason: String, text: String) -> void:
	_death_title.text = reason
	_end_text.text = text
	_death.visible = true


## The same overlay as the death screen, in sea colours.
func show_sailing(island: int) -> void:
	_death_title.text = "SETTING SAIL"
	_death_title.add_theme_color_override("font_color", Color("ffe9a8"))
	_end_tint.color = Color(0.05, 0.2, 0.4, 0.85)
	_end_text.text = "Island %d lies ahead" % island
	_death.visible = true


## The boss bar under the clock. An empty name hides it; `share` is 0 to 1.
func set_boss(boss_name: String, share: float) -> void:
	_boss_box.visible = boss_name != ""
	_boss_name.text = boss_name
	_boss_fill.size.x = ceilf(120.0 * clampf(share, 0.0, 1.0))


## F1: shows or hides the list of controls.
func toggle_help() -> void:
	if not _help_panel.visible:
		_fill_help()
	_help_panel.visible = not _help_panel.visible


func set_aim_help(level: int) -> void:
	var text := "%s Aim help: %s" % [Keybinds.name_of("smart_aim"), Aim.HELP_NAMES[level]]
	if _smart.text != text:
		_smart.text = text
		_smart.add_theme_color_override("font_color", Color("ffd23c") if level > 0 else Color("8d8298"))


## Top-centre clock, e.g. "Day 2  19:30". Turns blue at night.
func set_time(day: int, clock_text: String, night: bool, island: int = 1) -> void:
	var text := "Day %d  %s" % [day, clock_text]
	if island > 1:
		text = "Isle %d  %s" % [island, text]
	if text != _clock.text:
		_clock.text = text
	if night != _clock_night:
		_clock_night = night
		_clock.add_theme_color_override("font_color", Color("9ab4ff") if night else TEXT_COLOR)


## The little picture beside the clock.
func set_weather(kind: String) -> void:
	(_sky.texture as AtlasTexture).region = Rect2(Weather.kinds().find(kind) * SKY, 0, SKY, SKY)


## The picture of the season, with a star on its special day; -1: none.
func set_season(which: int, feast: bool) -> void:
	_year.visible = which >= 0
	(_year.texture as AtlasTexture).region = Rect2(maxi(0, which) * SKY, SKY if feast else 0, SKY, SKY)


## The picture of a world event; -1: none.
func set_event(which: int) -> void:
	_event.visible = which >= 0
	(_event.texture as AtlasTexture).region = Rect2(maxi(0, which) * SKY, 0, SKY, SKY)


# --- Building the UI ----------------------------------------------------------

static func title_font() -> FontFile:
	var font := (load(FONT_PATH) as FontFile).duplicate() as FontFile
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.hinting = TextServer.HINTING_NONE
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return font


static func panel_style(margin: int = 6) -> StyleBoxTexture:
	return UiStyle.panel(margin)


static func make_theme() -> Theme:
	var font := load(TEXT_FONT_PATH) as Font
	return UiStyle.theme(font if font != null else title_font(), TEXT_COLOR)


func _label(text: String, size: int = 8, color: Color = TEXT_COLOR) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", SHADOW_COLOR)
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_style(4))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _build_vignette() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.5, 1.0])
	grad.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0.03, 0.02, 0.09, 0.5)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 96
	gt.height = 54
	var v := _edge
	v.texture = gt
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.stretch_mode = TextureRect.STRETCH_SCALE
	v.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(v)


func _build_stats_panel() -> void:
	var p := _panel()
	p.position = Vector2(3, 3)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	p.add_child(vb)
	_health_bar = _bar_row(vb, _small_icon("heart_full"), Color("ff5466"))
	_hunger_bar = _bar_row(vb, _small_icon("hunger_full"), Color("e89a4a"))
	_thirst_bar = _bar_row(vb, _small_icon("thirst_full"), Color("5ab0ff"))
	_stamina_bar = _bar_row(vb, _small_icon("stamina"), Color("ffd23c"))
	_warmth_bar = _bar_row(vb, _warmth_icon, Color("7ad07a"))
	_boat_bar = _bar_row(vb, _small_icon("sailing_boat"), Color("d8a060"))
	_air_bar = _bar_row(vb, _small_icon("air"), Color("8ce0f4"))
	_root.add_child(p)
	_effects = _label("", 8, Color("ffb0a0"))
	_effects.position = Vector2(5, 0)
	_root.add_child(_effects)
	_stats_box = p


func _small_icon(named: String) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = Icons.texture(named)
	return icon


## An icon and a thin bar. Returns the coloured part, whose width shows the value.
func _bar_row(into: VBoxContainer, icon: TextureRect, color: Color) -> ColorRect:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = Vector2(9, 9)
	row.add_child(icon)
	var back := Panel.new()
	back.add_theme_stylebox_override("panel", UiStyle.box("bar", 0, 0))
	back.custom_minimum_size = BAR + Vector2(2, 2)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := ColorRect.new()
	fill.color = color
	fill.position = Vector2(1, 1)
	fill.size = BAR
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.shine(fill)
	back.add_child(fill)
	row.add_child(back)
	into.add_child(row)
	return fill


func _build_clock() -> void:
	var p := _panel()
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.offset_top = 4
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	p.add_child(row)
	_sky.texture = AtlasTexture.new()
	(_sky.texture as AtlasTexture).atlas = load("res://assets/art/weather.png")
	_sky.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_sky.custom_minimum_size = Vector2(SKY, 10)
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_sky)
	_clock = _label("Day 1  00:00")
	row.add_child(_clock)
	_year.texture = AtlasTexture.new()
	(_year.texture as AtlasTexture).atlas = load(Seasons.SHEET)
	_year.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_year.custom_minimum_size = Vector2(SKY, 10)
	_year.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_year.hide()
	row.add_child(_year)
	_event.texture = AtlasTexture.new()
	(_event.texture as AtlasTexture).atlas = load(WorldEvents.SHEET)
	_event.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_event.custom_minimum_size = Vector2(SKY, 10)
	_event.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event.hide()
	row.add_child(_event)
	_root.add_child(p)


func _build_boss_bar() -> void:
	_boss_box.anchor_left = 0.5
	_boss_box.anchor_right = 0.5
	_boss_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_boss_box.offset_top = 22
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.visible = false
	_boss_name = _chip("", Color("ffd23c"))
	_boss_name.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_boss_box.add_child(_boss_name)
	var back := Panel.new()
	back.add_theme_stylebox_override("panel", UiStyle.box("bar", 0, 0))
	back.custom_minimum_size = Vector2(122, 6)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_fill.color = Color("ff5466")
	_boss_fill.position = Vector2(1, 1)
	_boss_fill.size = Vector2(120, 4)
	_boss_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.shine(_boss_fill)
	back.add_child(_boss_fill)
	_boss_box.add_child(back)
	_root.add_child(_boss_box)


func _build_hint_panel() -> void:
	var column := VBoxContainer.new()
	column.anchor_left = 1.0
	column.anchor_right = 1.0
	column.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	column.offset_left = -4
	column.offset_right = -4
	column.offset_top = MINIMAP_SPACE  # the minimap sits above
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint := _chip("%s Controls" % Keybinds.name_of("help"), Color("cfc4e0"))
	_hint = hint
	hint.size_flags_horizontal = Control.SIZE_SHRINK_END
	column.add_child(hint)
	_requests.add_theme_constant_override("separation", 1)
	_requests.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_requests)
	_below_map = column
	_found.add_theme_stylebox_override("panel", UiStyle.box("chip", 3, 1))
	_found.size_flags_horizontal = Control.SIZE_SHRINK_END
	_found.visible = false
	_found.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 3)
	line.add_child(TextureRect.new())
	line.add_child(_label("", 8, Color("ffe9a8")))
	_found.add_child(line)
	column.add_child(_found)
	_help_panel = _panel()
	_help_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_help_panel.visible = false
	_help_grid.columns = 2
	_help_grid.add_theme_constant_override("h_separation", 8)
	_help_grid.add_theme_constant_override("v_separation", 0)
	_help_panel.add_child(_help_grid)
	column.add_child(_help_panel)
	# keys can be rebound while playing, so the hint is refreshed with the list
	_help_panel.visibility_changed.connect(func() -> void: hint.text = "%s Controls" % Keybinds.name_of("help"))
	_root.add_child(column)


func _fill_help() -> void:
	for child in _help_grid.get_children():
		_help_grid.remove_child(child)
		child.queue_free()
	var k := func(action: String) -> String: return Keybinds.name_of(action)
	var moves: String = k.call("move_up") + k.call("move_left") + k.call("move_down") + k.call("move_right")
	var rows := [[moves, "Move"], [k.call("sprint"), "Run"], ["L-click", "Hit / break"], ["R-click", "Use / place"],
		["Drag R-click", "Build many"], ["Ctrl+Z", "Take back"],
		["%s / %s" % [k.call("build_shape"), k.call("build_kind")], "Hammer: shape / material"],
		["%s / %s" % [k.call("build_page"), k.call("restart")], "Furniture / turn it"],
		["1-9 / wheel", "Hotbar"]]
	for action: String in ["interact", "attack", "drop", "inventory", "craft", "map", "journal", "collection", "dive", "smart_aim", "stats"]:
		for entry: Array in Keybinds.ACTIONS:
			if entry[0] == action:
				rows.append([k.call(action), entry[1]])
	rows.append(["%s / %s" % [k.call("view_in"), k.call("view_out")], "Zoom"])
	rows.append(["Esc", "Menu, all keys"])
	for row: Array in rows:
		_help_grid.add_child(_label(row[0], 8, Color("ffd870")))
		_help_grid.add_child(_label(row[1]))


func add_below_map(part: Control) -> void:
	_below_map.add_child(part)
	_below_map.move_child(part, _requests.get_index() + 1)


## What you said you would do for people, below the map.
func set_requests(lines: PackedStringArray) -> void:
	if lines == _asked:
		return
	_asked = lines
	for old in _requests.get_children():
		_requests.remove_child(old)
		old.queue_free()
	for i in mini(lines.size(), REQUESTS):
		var chip := _chip(lines[i] if i < REQUESTS - 1 or lines.size() == REQUESTS else "and %d more" % (lines.size() - i), Color("ffe9a8"))
		chip.size_flags_horizontal = Control.SIZE_SHRINK_END
		_requests.add_child(chip)


## A label on its own dark box, so it can be read over any ground.
func _chip(text: String, color: Color) -> Label:
	var label := _label(text, 8, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_stylebox_override("normal", UiStyle.box("chip", 4, 1))
	return label


func _build_hotbar() -> void:
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", UiStyle.box("tray", 2, 2))
	strip.anchor_left = 0.5
	strip.anchor_right = 0.5
	strip.anchor_top = 1.0
	strip.anchor_bottom = 1.0
	strip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	strip.offset_top = -3
	strip.offset_bottom = -3
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	strip.add_child(row)
	for i in Inventory.HOTBAR:
		var slot := make_slot()
		slot.pressed.connect(func() -> void: _inventory.select(i))
		row.add_child(slot)
		_hotbar.append(slot)
	_root.add_child(strip)


## One inventory square: used by the hotbar and the inventory screen. Squares touch.
static func make_slot() -> Button:
	var slot := Button.new()
	slot.custom_minimum_size = Vector2(SLOT, SLOT)
	slot.focus_mode = Control.FOCUS_NONE
	mark_slot(slot, false)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.position = Vector2(2, 2)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon)
	var count := Label.new()
	count.name = "Count"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.position = Vector2(0, 10)
	count.size = Vector2(SLOT - 1, 10)
	count.add_theme_color_override("font_shadow_color", SHADOW_COLOR)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(count)
	return slot


## The thick white frame around the chosen slot.
static func mark_slot(slot: Button, on: bool) -> void:
	var style := UiStyle.box("slot_on" if on else "slot", 0, 0)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		slot.add_theme_stylebox_override(state, style)


## `stack` is null or [item id, amount], with the make of gear as a third (gear.gd): upgrades show as
## "+2", an enchantment as a small gem of its colour.
static func fill_slot(slot: Button, stack: Variant) -> void:
	var icon: TextureRect = slot.get_node("Icon")
	var count: Label = slot.get_node("Count")
	icon.texture = null
	count.text = ""
	var make := int(stack[2]) if stack != null and stack.size() > 2 else 0
	var gem: TextureRect = slot.get_node_or_null("Gem")
	if gem == null and Gear.enchantment(make) > 0:
		gem = TextureRect.new()
		gem.name = "Gem"
		gem.position = Vector2(0, 0)
		gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(gem)
	if gem != null:
		gem.visible = Gear.enchantment(make) > 0
		gem.texture = gem_picture(Color(Gear.spell(make)["color"])) if gem.visible else null
	if stack == null:
		return
	icon.texture = Icons.texture(stack[0])
	if ItemDefs.tool_kind(stack[0]) == "pour":   # the water left in the can
		count.text = str(GameState.can)
	elif int(stack[1]) > 1:
		count.text = str(stack[1])
	elif Gear.level(make) > 0:
		count.text = "+%d" % Gear.level(make)


static var _gems := {}


## A tiny cut gem: dark edge, light top left.
static func gem_picture(colour: Color) -> Texture2D:
	if not _gems.has(colour):
		var rows: Array[String] = ["..ooo..", ".ollmo.", "ollmmdo", "olmmmdo", "ommmddo", ".omddo.", "..ooo.."]
		var image := Image.create_empty(7, 7, false, Image.FORMAT_RGBA8)
		var inks := {"o": Color("1c1422"), "l": colour.lightened(0.55), "m": colour, "d": colour.darkened(0.25)}
		for y in 7:
			for x in 7:
				if inks.has(rows[y][x]):
					image.set_pixel(x, y, inks[rows[y][x]])
		_gems[colour] = ImageTexture.create_from_image(image)
	return _gems[colour]


## Stacked above the hotbar: messages, what you wear, what you hold. Plus the aim help, bottom left.
func _build_messages() -> void:
	var column := _messages
	column.add_theme_constant_override("separation", 2)
	column.anchor_left = 0.5
	column.anchor_right = 0.5
	column.anchor_top = 1.0
	column.anchor_bottom = 1.0
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	column.offset_top = -28
	column.offset_bottom = -28
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast = _chip("", Color("ffe9a8"))
	_toast.modulate.a = 0.0
	_worn = _chip("", Color("ffe9a8"))
	_held = _chip("", TEXT_COLOR)
	for label: Label in [_toast, _worn, _held]:
		label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(label)
	_root.add_child(column)
	_smart = _chip("", Color("ffd23c"))
	_smart.anchor_top = 1.0
	_smart.anchor_bottom = 1.0
	_smart.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_smart.offset_left = 3
	_smart.offset_top = -3
	_smart.offset_bottom = -3
	_root.add_child(_smart)


func _build_death_screen() -> void:
	_death.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.visible = false
	var tint := _end_tint
	tint.color = Color(0.28, 0.02, 0.05, 0.6)
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.add_child(tint)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_death_title = _label("YOU STARVED", 16, Color("ff6a7a"))
	_death_title.add_theme_font_override("font", title_font())
	vb.add_child(_death_title)
	_end_text = _label("", 8)
	vb.add_child(_end_text)
	for c in vb.get_children():
		(c as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(vb)
	_death.add_child(center)
	_root.add_child(_death)


# --- Refreshing ---------------------------------------------------------------

func _refresh_inventory() -> void:
	if _inventory == null:
		return
	for i in Inventory.HOTBAR:
		fill_slot(_hotbar[i], _inventory.slots[i])
		mark_slot(_hotbar[i], i == _inventory.selected)
	var id := _inventory.held()
	_held.text = ItemStats.summary(id, _inventory.held_make()) if id != "" else ""
	_refresh_held()


## The hammer has a bar of its own (hammer_bar.gd).
func _refresh_held() -> void:
	_held.visible = _held.text != "" and not quiet and (_inventory == null or _inventory.held() != Hammer.ITEM)


## Right above the hotbar, under the messages.
func add_above_hotbar(part: Control) -> void:
	_messages.add_child(part)


func _refresh_stats() -> void:
	if _stats == null:
		return
	# any health left shows at least a sliver
	_health_bar.size.x = ceilf(BAR.x * _stats.health / SurvivalStats.MAX_HEALTH)
	_hunger_bar.size.x = ceilf(BAR.x * _stats.hunger / SurvivalStats.MAX_HUNGER)
	_thirst_bar.size.x = ceilf(BAR.x * _stats.thirst / SurvivalStats.MAX_THIRST)
	_stamina_bar.size.x = roundf(BAR.x * _stats.stamina / SurvivalStats.MAX_STAMINA)
	_stamina_bar.color = Color("d0603c") if _stats.exhausted else Color("ffd23c")
	# body temperature: the bar fills from cold (left) to hot (right)
	_warmth_bar.size.x = roundf(BAR.x * _stats.warmth / SurvivalStats.MAX_WARMTH)
	var icon := "mild"
	var color := Color("7ad07a")
	if _stats.is_cold():
		icon = "cold"
		color = Color("6ab4ff")
	elif _stats.is_hot():
		icon = "hot"
		color = Color("ff7a3c")
	_warmth_icon.texture = Icons.texture(icon)
	_warmth_bar.color = color
	var air_row := _air_bar.get_parent().get_parent() as Control
	if air_row.visible != (GameState.diving or _stats.air < _stats.max_air):
		air_row.visible = not air_row.visible
		_stats_box.reset_size()
	var boat: Dictionary = get_parent().boats.mine() if get_parent().boats != null else {}
	var boat_row := _boat_bar.get_parent().get_parent() as Control
	if boat_row.visible == boat.is_empty():
		boat_row.visible = not boat.is_empty()
		_stats_box.reset_size()
	if not boat.is_empty():
		var share: float = boat["health"] / BoatDefs.most_health(boat)
		_boat_bar.size.x = ceilf(BAR.x * share)
		_boat_bar.color = Color("ff5466") if share < Boats.LOW else Color("d8a060")
	_air_bar.size.x = ceilf(BAR.x * _stats.air / _stats.max_air)
	_air_bar.color = Color("ff5466") if _stats.air < _stats.max_air * Balance.num("diving", "low") else Color("8ce0f4")
	_worn.visible = GameState.worn != ""
	if _worn.visible:
		_worn.text = "Wearing: %s" % ItemDefs.display_name(GameState.worn)
	_effects.position.y = _stats_box.position.y + _stats_box.size.y + 2
	_effects.text = "\n".join(_stats.effects())
