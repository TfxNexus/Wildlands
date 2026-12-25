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
const BAR := Vector2(54, 3)
const MINIMAP_SPACE := 66
const TEXT_COLOR := Color("f4efe6")
const SHADOW_COLOR := Color(0.07, 0.04, 0.12, 0.9)
const HELP_HINT := "F1 Controls"
const HELP := """WASD Move   Shift Run
L-click Hit R-click Use
1-9/Wheel Hotbar
I Inventory C Craft
Z Smart aim M Map
E Use       Q Place
X Take back V Pick
F/T Eat/Sip
H/G Heal/Wear
Space Swing
Tab Stats   Esc Menu
F1 Hide"""

var _inventory: Inventory
var _stats: SurvivalStats
var _icons: Texture2D = load(ICONS_PATH)
var _icon_cache := {}
var _root := Control.new()
var _health_bar: ColorRect
var _hunger_bar: ColorRect
var _thirst_bar: ColorRect
var _help: Label
var _stamina_bar: ColorRect
var _warmth_bar: ColorRect
var _warmth_icon := TextureRect.new()
var _effects := Label.new()
var _stats_box: PanelContainer
var _hotbar: Array[Button] = []
var _death := Control.new()
var _death_title := Label.new()
var _end_text := Label.new()
var _end_tint := ColorRect.new()
var _clock := Label.new()
var _clock_night := false
var _toast := Label.new()
var _toast_tween: Tween
var _held: Label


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
	_build_held()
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


## F1: shows or hides the list of controls.
func toggle_help() -> void:
	_help.text = HELP if _help.text == HELP_HINT else HELP_HINT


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


func _build_stats_panel() -> void:
	var p := _panel()
	p.position = Vector2(3, 3)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	p.add_child(vb)
	_health_bar = _bar_row(vb, _small_icon(ICON_HEART_FULL), Color("ff5466"))
	_hunger_bar = _bar_row(vb, _small_icon(ICON_HUNGER_FULL), Color("e89a4a"))
	_thirst_bar = _bar_row(vb, _small_icon(ICON_THIRST_FULL), Color("5ab0ff"))
	_stamina_bar = _bar_row(vb, _small_icon(ICON_STAMINA), Color("ffd23c"))
	_warmth_bar = _bar_row(vb, _warmth_icon, Color("7ad07a"))
	_root.add_child(p)
	_effects = _label("", 8, Color("ffb0a0"))
	_effects.position = Vector2(5, 0)
	_root.add_child(_effects)
	_stats_box = p


func _small_icon(index: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = _icon(index)
	return icon


## An icon and a thin bar. Returns the coloured part, whose width shows the value.
func _bar_row(into: VBoxContainer, icon: TextureRect, color: Color) -> ColorRect:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = Vector2(9, 9)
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
	_help = _label(HELP_HINT, 8, Color("cfc4e0"))
	p.add_child(_help)
	# shrink back when the list is hidden
	_help.minimum_size_changed.connect(func() -> void: p.reset_size.call_deferred())
	_root.add_child(p)


func _build_hotbar() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	row.anchor_left = 0.5
	row.anchor_right = 0.5
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_top = -3
	row.offset_bottom = -3
	for i in Inventory.HOTBAR:
		var slot := make_slot()
		slot.pressed.connect(func() -> void: _inventory.select(i))
		row.add_child(slot)
		_hotbar.append(slot)
	_root.add_child(row)


## One inventory square: used by the hotbar and the inventory screen.
static func make_slot() -> Button:
	var slot := Button.new()
	slot.custom_minimum_size = Vector2(22, 22)
	slot.focus_mode = Control.FOCUS_NONE
	var back := StyleBoxTexture.new()
	back.texture = load(SLOT_PATH)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		slot.add_theme_stylebox_override(state, back)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.position = Vector2(3, 3)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon)
	var count := Label.new()
	count.name = "Count"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.position = Vector2(-4, 14)
	count.size = Vector2(26, 8)
	count.add_theme_color_override("font_shadow_color", SHADOW_COLOR)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(count)
	return slot


## `stack` is null or [item id, amount].
static func fill_slot(slot: Button, stack: Variant) -> void:
	var icon: TextureRect = slot.get_node("Icon")
	var count: Label = slot.get_node("Count")
	icon.texture = null
	count.text = ""
	slot.tooltip_text = ""
	if stack == null:
		return
	var atlas := AtlasTexture.new()
	atlas.atlas = load(ICONS_PATH)
	atlas.region = Rect2(ItemDefs.icon_index(stack[0]) * ICON, 0, ICON, ICON)
	icon.texture = atlas
	slot.tooltip_text = ItemDefs.display_name(stack[0])
	if int(stack[1]) > 1:
		count.text = str(stack[1])


func _build_toast() -> void:
	_toast = _label("", 8, Color("ffe9a8"))
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.anchor_left = 0.0
	_toast.anchor_right = 1.0
	_toast.anchor_top = 1.0
	_toast.anchor_bottom = 1.0
	_toast.offset_top = -52
	_toast.offset_bottom = -42
	_toast.modulate.a = 0.0
	_root.add_child(_toast)


## The name of the item in your hand, above the hotbar.
func _build_held() -> void:
	_held = _label("", 8, Color("cfc4e0"))
	_held.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_held.anchor_right = 1.0
	_held.anchor_top = 1.0
	_held.anchor_bottom = 1.0
	_held.offset_top = -38
	_held.offset_bottom = -28
	_root.add_child(_held)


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
	for i in Inventory.HOTBAR:
		fill_slot(_hotbar[i], _inventory.slots[i])
		_hotbar[i].modulate = Color(1.45, 1.35, 0.6) if i == _inventory.selected else Color.WHITE
	var id := _inventory.held()
	_held.text = ItemDefs.display_name(id) if id != "" else ""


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
