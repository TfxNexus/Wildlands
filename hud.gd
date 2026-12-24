class_name Hud
extends CanvasLayer
## Pixel-art HUD built entirely in code: hearts, hunger, item hotbar, hints, toasts, death screen.

const ICONS_PATH := "res://assets/art/pack/icons.png"
const PANEL_PATH := "res://assets/art/ui_panel.png"
const SLOT_PATH := "res://assets/art/ui_slot.png"
const FONT_PATH := "res://assets/fonts/PressStart2P-Regular.ttf"
const ICON := 16
const ICON_HEART_FULL := 3   # columns in icons.png (0-2 are items, see ItemDefs)
const ICON_HEART_HALF := 4
const ICON_HEART_EMPTY := 5
const ICON_HUNGER_FULL := 6
const ICON_HUNGER_HALF := 7
const ICON_HUNGER_EMPTY := 8
const ICON_THIRST_FULL := 36
const ICON_THIRST_HALF := 37
const ICON_THIRST_EMPTY := 38
const ICON_STAMINA := 39
const ICON_COLD := 40
const ICON_MILD := 41
const ICON_HOT := 42
const BAR := Vector2(104, 5)
const MINIMAP_SPACE := 66
const HOTBAR_COLUMNS := 16
const ICON_COUNT := 10       # hearts / hunger icons per row (each = 10 points)
const TEXT_COLOR := Color("f4efe6")
const SHADOW_COLOR := Color(0.07, 0.04, 0.12, 0.9)

var _inventory: Inventory
var _stats: SurvivalStats
var _icons: Texture2D = load(ICONS_PATH)
var _icon_cache := {}
var _root := Control.new()
var _hearts: Array[TextureRect] = []
var _hunger: Array[TextureRect] = []
var _thirst: Array[TextureRect] = []
var _stamina_bar: ColorRect
var _warmth_bar: ColorRect
var _warmth_icon := TextureRect.new()
var _effects := Label.new()
var _stats_box: PanelContainer
var _last_thirst_units := -1
var _slots := {}  # item id -> {"icon": TextureRect, "count": Label}
var _death := Control.new()
var _death_title := Label.new()
var _end_text := Label.new()
var _end_tint := ColorRect.new()
var _clock := Label.new()
var _clock_night := false
var _toast := Label.new()
var _toast_tween: Tween
var _piece: Label
var _last_health_units := -1
var _last_hunger_units := -1


func _ready() -> void:
	layer = 10
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = make_theme()
	add_child(_root)
	_build_vignette()
	_build_stats_panel()
	_build_clock()
	_build_hint_panel()
	_build_hotbar()
	_build_toast()
	_build_piece()
	_build_death_screen()


func setup(inventory: Inventory, stats: SurvivalStats) -> void:
	_inventory = inventory
	_stats = stats
	_inventory.changed.connect(_refresh_inventory)
	_stats.changed.connect(_refresh_stats)
	_refresh_inventory()
	_refresh_stats()


## Short floating message above the hotbar, e.g. "+3 Wood".
func toast(text: String, seconds: float = 0.9) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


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


## The piece Q would place, shown above the hotbar. "" hides it.
func set_piece(id: String, count: int) -> void:
	var text := "Q: %s x%d  (V next)" % [ItemDefs.display_name(id), count] if id != "" else ""
	if text != _piece.text:
		_piece.text = text
	_piece.offset_top = _toast.offset_top - 10
	_piece.offset_bottom = _toast.offset_bottom - 10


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


# --- Building the UI ----------------------------------------------------------

static func make_theme() -> Theme:
	var th := Theme.new()
	var font := load(FONT_PATH) as FontFile
	if font != null:
		font = font.duplicate() as FontFile
		font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		font.hinting = TextServer.HINTING_NONE
		font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		th.default_font = font
	th.default_font_size = 8
	th.set_stylebox("normal", "Button", _button_style("ui_button"))
	th.set_stylebox("disabled", "Button", _button_style("ui_button", Color(0.55, 0.55, 0.55)))
	for state in ["hover", "pressed"]:
		th.set_stylebox(state, "Button", _button_style("ui_button_focus"))
	var focus := _button_style("ui_button_focus")
	focus.draw_center = false  # drawn on top of the button, so keep its text visible
	th.set_stylebox("focus", "Button", focus)
	th.set_color("font_color", "Button", TEXT_COLOR)
	th.set_stylebox("normal", "LineEdit", _button_style("ui_button", Color(0.75, 0.75, 0.75)))
	var typing := _button_style("ui_button_focus")
	typing.draw_center = false
	th.set_stylebox("focus", "LineEdit", typing)
	th.set_color("font_color", "LineEdit", TEXT_COLOR)
	th.set_color("font_placeholder_color", "LineEdit", Color("cfc4e0", 0.6))
	for key in ["font_hover_color", "font_focus_color", "font_pressed_color"]:
		th.set_color(key, "Button", Color("fff2b0"))
	return th


static func _button_style(art: String, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load("res://assets/art/%s.png" % art)
	sb.set_texture_margin_all(6)
	sb.set_content_margin_all(6)
	sb.modulate_color = tint
	return sb


func _icon(index: int) -> AtlasTexture:
	if not _icon_cache.has(index):
		var a := AtlasTexture.new()
		a.atlas = _icons
		a.region = Rect2(index * ICON, 0, ICON, ICON)
		_icon_cache[index] = a
	return _icon_cache[index]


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


func _panel_style() -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(PANEL_PATH)
	sb.texture_margin_left = 6
	sb.texture_margin_right = 6
	sb.texture_margin_top = 6
	sb.texture_margin_bottom = 6
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _panel_style())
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
	var v := TextureRect.new()
	v.texture = gt
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.stretch_mode = TextureRect.STRETCH_SCALE
	v.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(v)


func _icon_row(into: Array[TextureRect]) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", -2)
	for i in ICON_COUNT:
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tr)
		into.append(tr)
	return row


func _build_stats_panel() -> void:
	var p := _panel()
	p.position = Vector2(4, 4)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -2)
	p.add_child(vb)
	vb.add_child(_icon_row(_hearts))
	vb.add_child(_icon_row(_hunger))
	vb.add_child(_icon_row(_thirst))
	var energy := TextureRect.new()
	energy.texture = _icon(ICON_STAMINA)
	_stamina_bar = _bar_row(vb, energy, Color("ffd23c"))
	_warmth_bar = _bar_row(vb, _warmth_icon, Color("7ad07a"))
	_root.add_child(p)
	_effects = _label("", 8, Color("ffb0a0"))
	_effects.position = Vector2(5, 0)
	_root.add_child(_effects)
	_stats_box = p


## An icon and a thin bar. Returns the coloured part, whose width shows the value.
func _bar_row(into: VBoxContainer, icon: TextureRect, color: Color) -> ColorRect:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var back := ColorRect.new()
	back.color = SHADOW_COLOR
	back.custom_minimum_size = BAR + Vector2(2, 2)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := ColorRect.new()
	fill.color = color
	fill.position = Vector2(1, 1)
	fill.size = BAR
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	_clock = _label("Day 1  00:00")
	p.add_child(_clock)
	_root.add_child(p)


func _build_hint_panel() -> void:
	var p := _panel()
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_left = -4
	p.offset_right = -4
	p.offset_top = MINIMAP_SPACE  # the minimap sits above
	p.add_child(_label("WASD Move\nShft Run\nE   Use\nF/T Eat/Sip\nH/G Heal/Wear\nC/Q Craft/Put\nV/X Pick/Take\nSpc Attack\nM   Map\nTab Stats\nEsc Menu", 8, Color("cfc4e0")))
	_root.add_child(p)


func _build_hotbar() -> void:
	var p := _panel()
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_top = -4
	p.offset_bottom = -4
	var row := GridContainer.new()
	row.columns = HOTBAR_COLUMNS
	row.add_theme_constant_override("h_separation", 2)
	row.add_theme_constant_override("v_separation", 2)
	p.add_child(row)
	for id in ItemDefs.order():
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(22, 22)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg := TextureRect.new()
		bg.texture = load(SLOT_PATH)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(bg)
		var icon := TextureRect.new()
		icon.texture = _icon(ItemDefs.icon_index(id))
		icon.position = Vector2(3, 3)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(icon)
		var count := _label("")
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.position = Vector2(-4, 14)
		count.size = Vector2(26, 8)
		slot.add_child(count)
		row.add_child(slot)
		_slots[id] = {"slot": slot, "icon": icon, "count": count}
	_root.add_child(p)


func _build_toast() -> void:
	_toast = _label("", 8, Color("ffe9a8"))
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.anchor_left = 0.0
	_toast.anchor_right = 1.0
	_toast.anchor_top = 1.0
	_toast.anchor_bottom = 1.0
	_toast.offset_top = -62
	_toast.offset_bottom = -52
	_toast.modulate.a = 0.0
	_root.add_child(_toast)


func _build_piece() -> void:
	_piece = _label("", 8, Color("cfc4e0"))
	_piece.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_piece.anchor_right = 1.0
	_piece.anchor_top = 1.0
	_piece.anchor_bottom = 1.0
	_root.add_child(_piece)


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
	for id in _slots:
		var n := _inventory.count(id)
		var slot: Dictionary = _slots[id]
		(slot["slot"] as Control).visible = n > 0 or not ItemDefs.hide_empty(id)
		(slot["icon"] as TextureRect).modulate = Color(1, 1, 1, 1.0 if n > 0 else 0.22)
		(slot["count"] as Label).text = str(n) if n > 0 else ""
	# the message line moves up when the hotbar needs a second row
	var shown := _slots.values().filter(func(s: Dictionary) -> bool: return (s["slot"] as Control).visible).size()
	var lift := 24 * floori((shown - 1) / float(HOTBAR_COLUMNS))
	_toast.offset_top = -62 - lift
	_toast.offset_bottom = -52 - lift


func _refresh_stats() -> void:
	if _stats == null:
		return
	# each icon = 10 points, each half icon = 5 points; any health above 0 shows at least a half heart
	var h_units := int(ceil(_stats.health / 5.0))
	var f_units := int(ceil(_stats.hunger / 5.0))
	if h_units != _last_health_units:
		_last_health_units = h_units
		_fill(_hearts, h_units, ICON_HEART_FULL, ICON_HEART_HALF, ICON_HEART_EMPTY)
	if f_units != _last_hunger_units:
		_last_hunger_units = f_units
		_fill(_hunger, f_units, ICON_HUNGER_FULL, ICON_HUNGER_HALF, ICON_HUNGER_EMPTY)
	var t_units := int(ceil(_stats.thirst / 5.0))
	if t_units != _last_thirst_units:
		_last_thirst_units = t_units
		_fill(_thirst, t_units, ICON_THIRST_FULL, ICON_THIRST_HALF, ICON_THIRST_EMPTY)
	_stamina_bar.size.x = roundf(BAR.x * _stats.stamina / SurvivalStats.MAX_STAMINA)
	_stamina_bar.color = Color("d0603c") if _stats.exhausted else Color("ffd23c")
	# body temperature: the bar fills from cold (left) to hot (right)
	_warmth_bar.size.x = roundf(BAR.x * _stats.warmth / SurvivalStats.MAX_WARMTH)
	var icon := ICON_MILD
	var color := Color("7ad07a")
	if _stats.is_cold():
		icon = ICON_COLD
		color = Color("6ab4ff")
	elif _stats.is_hot():
		icon = ICON_HOT
		color = Color("ff7a3c")
	_warmth_icon.texture = _icon(icon)
	_warmth_bar.color = color
	_effects.position.y = _stats_box.position.y + _stats_box.size.y + 2
	_effects.text = "\n".join(_stats.effects())


func _fill(icons: Array[TextureRect], units: int, full: int, half: int, empty: int) -> void:
	for i in icons.size():
		var idx := empty
		if units >= 2 * (i + 1):
			idx = full
		elif units == 2 * i + 1:
			idx = half
		icons[i].texture = _icon(idx)
