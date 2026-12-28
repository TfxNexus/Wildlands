class_name UiStyle
extends RefCounted
## The look of every menu: frames, buttons, slots and bars, cut from one picture that
## tools/draw_ui.py draws. A piece keeps its edges and stretches its middle.

const PATH := "res://assets/art/ui.png"
const CELL := 24
const ACROSS := 6
## In the order of PIECES in tools/draw_ui.py, with how wide the edges are.
const PIECES := {"panel": 5, "small": 3, "chip": 2, "tip": 2, "button": 3, "button_lit": 3, "button_down": 3,
	"button_off": 2, "focus": 2, "slot": 2, "slot_on": 3, "tray": 2, "tray_gold": 2, "field": 2, "row": 1,
	"bar": 1, "track": 2, "grabber": 2, "grabber_lit": 2, "knob": 0, "frame": 3}
const KNOB := Vector2(7, 8)

static var _made := {}


static func _region(piece: String) -> Rect2:
	var i := PIECES.keys().find(piece)
	return Rect2(Vector2(i % ACROSS, i / ACROSS) * CELL, Vector2.ONE * CELL)


## `mx` and `my` are the room between the outside and what is in it. Shared: never change one.
static func box(piece: String, mx: int = 4, my: int = 2) -> StyleBoxTexture:
	var key := "%s %d %d" % [piece, mx, my]
	if not _made.has(key):
		var style := StyleBoxTexture.new()
		style.texture = load(PATH)
		style.region_rect = _region(piece)
		style.set_texture_margin_all(PIECES[piece])
		style.content_margin_left = mx
		style.content_margin_right = mx
		style.content_margin_top = my
		style.content_margin_bottom = my
		_made[key] = style
	return _made[key]


## The wooden frame with brass corners, or a thin one when there is little room.
static func panel(margin: int = 6) -> StyleBoxTexture:
	return box("panel" if margin >= 6 else "small", margin, margin)


## Sets all states of a button.
static func dress(button: Button, normal: String, lit: String, down: String, mx: int, my: int) -> void:
	for state: Array in [["normal", normal], ["hover", lit], ["pressed", down], ["hover_pressed", down]]:
		button.add_theme_stylebox_override(state[0], box(state[1], mx, my))


static func theme(font: Font, text: Color) -> Theme:
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 8
	for state: Array in [["normal", "button"], ["hover", "button_lit"], ["pressed", "button_down"],
			["hover_pressed", "button_down"], ["disabled", "button_off"], ["focus", "focus"]]:
		th.set_stylebox(state[0], "Button", box(state[1], 6, 2))
	th.set_color("font_color", "Button", text)
	th.set_color("font_disabled_color", "Button", Color("7d6f78"))
	for key in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		th.set_color(key, "Button", Color("fff2b0"))
	th.set_stylebox("normal", "LineEdit", box("field", 6, 2))
	th.set_stylebox("focus", "LineEdit", box("focus", 6, 2))
	th.set_color("font_color", "LineEdit", text)
	th.set_color("font_placeholder_color", "LineEdit", Color("cfc4e0", 0.6))
	th.set_stylebox("panel", "TooltipPanel", box("tip", 4, 2))
	th.set_stylebox("scroll", "VScrollBar", box("track", 3, 2))
	th.set_stylebox("scroll_focus", "VScrollBar", box("track", 3, 2))
	th.set_stylebox("grabber", "VScrollBar", box("grabber", 3, 4))
	for state in ["grabber_highlight", "grabber_pressed"]:
		th.set_stylebox(state, "VScrollBar", box("grabber_lit", 3, 4))
	th.set_stylebox("slider", "HSlider", box("track", 2, 2))
	th.set_stylebox("grabber_area", "HSlider", box("grabber", 2, 2))
	th.set_stylebox("grabber_area_highlight", "HSlider", box("grabber_lit", 2, 2))
	var knob := AtlasTexture.new()
	knob.atlas = load(PATH)
	knob.region = Rect2(_region("knob").position, KNOB)
	for state in ["grabber", "grabber_highlight", "grabber_disabled"]:
		th.set_icon(state, "HSlider", knob)
	for way in ["HSeparator", "VSeparator"]:
		var line := StyleBoxLine.new()
		line.color = Color("7a4a26")
		line.vertical = way == "VSeparator"
		th.set_stylebox("separator", way, line)
	return th


## A light line along the top of a bar and a dark one below, so it looks round.
static func shine(fill: ColorRect) -> void:
	for low: bool in [false, true]:
		var line := ColorRect.new()
		line.color = Color(0, 0, 0, 0.28) if low else Color(1, 1, 1, 0.38)
		line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE if low else Control.PRESET_TOP_WIDE)
		line.offset_top = -1.0 if low else 0.0
		line.offset_bottom = 0.0 if low else 1.0
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.add_child(line)
