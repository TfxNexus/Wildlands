class_name MenuParts
extends RefCounted
## Pieces that the crafting window and the creative panel share, so that both work the same way:
## pages down the left side, chips that are lit while they are on, headings and tick boxes.

const RAIL := 86          # px, how wide the list of pages is
const ROW := 18
const TITLE := Color("ffe9a8")
const QUIET := Color("cfc4e0")


## One page in the list on the left: a picture, its name and room for a number (set_badge).
static func rail_button(picture: Texture2D, named: String, action: Callable) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(RAIL, ROW)
	button.pressed.connect(action)
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
	line.offset_top = 1
	line.offset_bottom = -1
	line.add_theme_constant_override("separation", 3)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(line)
	line.add_child(small_picture(picture))
	var label := CraftMenu.text(CraftMenu.TEXT_COLOR, named)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	line.add_child(label)
	line.add_child(CraftMenu.text(CraftDetails.GOOD))
	light_rail(button, false)
	return button


static func set_badge(button: Button, words: String) -> void:
	(button.get_child(0).get_child(2) as Label).text = words


static func light_rail(button: Button, on: bool) -> void:
	if on:
		UiStyle.dress(button, "button_lit", "button_lit", "button_lit", 2, 1)
	else:
		UiStyle.dress(button, "slot", "button", "button_down", 2, 1)
	(button.get_child(0).get_child(1) as Label).add_theme_color_override("font_color", TITLE if on else CraftMenu.TEXT_COLOR)


## A picture of 16 px, made smaller if it is larger.
static func small_picture(picture: Texture2D, size: int = 16) -> TextureRect:
	var out := TextureRect.new()
	out.texture = picture
	out.custom_minimum_size = Vector2(size, size)
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	out.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


## A choice out of several. The one that is on is lit, never greyed out.
static func chip(parent: Control, words: String, on: bool, action: Callable, picture: Texture2D = null) -> Button:
	var button := Button.new()
	button.text = words
	button.icon = picture
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if words == "" else HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	light(button, on)
	parent.add_child(button)
	return button


static func light(button: Button, on: bool) -> void:
	if on:
		UiStyle.dress(button, "button_lit", "button_lit", "button_lit", 4, 1)
		button.add_theme_color_override("font_color", TITLE)
	else:
		UiStyle.dress(button, "chip", "button", "button_down", 4, 1)
		button.remove_theme_color_override("font_color")


## A name with a line behind it, above a group.
static func heading(words: String, color: Color = TITLE) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(CraftMenu.text(color, words))
	var line := ColorRect.new()
	line.color = Color(color, 0.25)
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	return row


## A box with words behind it that you switch on and off.
static func tick_box(parent: Control, words: String, on: bool, action: Callable) -> Button:
	var button := chip(parent, words, false, action, SlotTools.picture("ticked" if on else "box"))
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if on:
		button.add_theme_color_override("font_color", CraftDetails.GOOD)
	return button
