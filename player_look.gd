class_name PlayerLook
extends Sprite2D
## What the character wears and holds. The armour layers (tools/draw_player.py) are
## stacked onto one sheet, so the world and the inventory picture both change at once.
## This node is the held item, a child of the character's sprite.

const ART := "res://assets/art/"
const ORDER: Array[String] = ["body", "feet", "head", "off"]   # drawn bottom to top
const HELD_SIZE := 10.0
const ICONS := "res://assets/art/pack/icons.png"
## Right hand in the frame facing down, up and side, measured from the frame's middle.
const HANDS := {"down": Vector2(4, 4), "up": Vector2(-5, 4), "side": Vector2(1, 4)}
const BOB: Array[int] = [0, 1, 0, 0, -1, 0, 0, -1, 0, -1, 1]   # by sheet column
const SWAY: Array[int] = [0, 0, 0, 1, 1, 0, -1, -1, 0, 0, 0]   # the arm, walking

## The stacked sheet. Every animation frame points at this.
var sheet: ImageTexture
## The same pixels, readable without a screen (the tests run headless).
var picture: Image

var _base: Image
var _worn := ""


func _init() -> void:
	_base = _image("player")
	picture = _base
	sheet = ImageTexture.create_from_image(_base)
	texture = load(ICONS)
	region_enabled = true
	visible = false


static func _image(name: String) -> Image:
	var image: Image = (load(ART + name + ".png") as Texture2D).get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


## Restacks the sheet when the equipment has changed.
func dress(equipment: Dictionary) -> void:
	var worn := ",".join(ORDER.map(func(slot: String) -> String: return String(equipment.get(slot, ""))))
	if worn == _worn:
		return
	_worn = worn
	var image: Image = _base.duplicate()
	for slot in ORDER:
		var id := String(equipment.get(slot, ""))
		if id != "" and ResourceLoader.exists(ART + "player_%s.png" % id):
			image.blend_rect(_image("player_" + id), Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
	sheet.update(image)
	picture = image


## Puts the held item's icon in the hand for this frame. "" shows nothing.
func hold(id: String, way: String, column: int, flipped: bool) -> void:
	visible = id != ""
	if not visible:
		return
	region_rect = Rect2(ItemDefs.icon_index(id) * 16, 0, 16, 16)
	var hand: Vector2 = HANDS[way] + Vector2(0, BOB[column])
	if way == "side":
		hand.x += -SWAY[column]
	else:
		hand.y += maxf(0.0, -SWAY[column] if way == "up" else SWAY[column])
	# the hand grips the lower left of the icon; to the left of the body it is mirrored
	var mirror := flipped or way == "up"
	var at := hand + Vector2(5 if way == "side" else 3, -1)
	if flipped:
		at.x = -at.x
	elif way == "up":
		at.x = hand.x - 2.0
	position = at
	flip_h = mirror
	scale = Vector2.ONE * (HELD_SIZE / 16.0)
	show_behind_parent = way == "up"
