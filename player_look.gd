class_name PlayerLook
extends Sprite2D
## The character's picture: how they look, what they wear and what is in their hand.
## The body, hair, clothes and armour are stacked onto one sheet (character_art.gd), so the
## world and the inventory picture change together. This node is the held item, a child of
## the character's sprite.

const TOOLS_PATH := "res://assets/art/character/tools.png"
const TOOL_CELL := 64
const HELD_PATH := "res://assets/art/character/held.png"   # one cell per icon, made for the hand
const HELD_CELL := 32
const FIST := Vector2(4, 4)
## Poses that have their own picture of an axe, a pickaxe or a sword.
const TOOL_POSES: Array[String] = ["chop", "mine", "punch"]

## The stacked sheet. Every animation frame points at this.
var sheet: ImageTexture
## The same pixels, readable without a screen (the tests run headless).
var picture: Image

var _shown := ""
var _items: Texture2D = load(HELD_PATH)
var _fist := Sprite2D.new()   # the fingers again, over what they hold
var _tools: Texture2D = load(TOOLS_PATH)


func _init() -> void:
	picture = CharacterArt.build(CharacterArt.repaired({}), {})
	sheet = ImageTexture.create_from_image(picture)
	region_enabled = true
	visible = false
	_fist.texture = sheet
	_fist.region_enabled = true
	_fist.centered = false
	add_child(_fist)


## Restacks the sheet when the look or the equipment has changed.
func dress(look: Dictionary, equipment: Dictionary) -> void:
	var now := str(look, equipment)
	if now == _shown:
		return
	_shown = now
	picture = CharacterArt.build(CharacterArt.repaired(look), equipment)
	sheet.update(picture)


## Where the right hand is in a pose, from the middle of the character's sprite.
static func hand(way: String, column: int) -> Vector2:
	var at: Array = CharacterArt.poses()["hand"][way][column]
	return Vector2(at[0], at[1])


## An item's picture on held.png. The hand closes around its middle.
static func held_region(id: String) -> Rect2:
	var icon := Icons.region(id)
	return Rect2(icon.position / Icons.SIZE * HELD_CELL, Vector2(HELD_CELL, HELD_CELL))


## The fingers of the right hand in a pose, on the character's sheet.
static func fist_region(way: String, column: int) -> Rect2:
	var middle := Vector2(column, CharacterArt.DIRS.find(way)) * CharacterArt.CELL + Vector2.ONE * CharacterArt.CELL / 2.0
	return Rect2(middle + hand(way, column) - FIST / 2.0, FIST)


## Shows the item in the hand for this frame. "" shows nothing.
func hold(id: String, pose: String, way: String, column: int, flipped: bool) -> void:
	visible = id != ""
	if not visible:
		return
	var material := CharacterArt.material_of(id)
	var swing := pose in TOOL_POSES
	var first: int = CharacterArt.poses()["poses"][pose][0]
	_fist.visible = not swing and way != "up"
	if swing and material >= 0:
		first = CharacterArt.poses()["poses"][TOOL_POSES[0]][0]
		texture = _tools
		region_rect = Rect2((column - first) * TOOL_CELL, (material * 3 + CharacterArt.DIRS.find(way)) * TOOL_CELL, TOOL_CELL, TOOL_CELL)
		position = Vector2.ZERO
		flip_h = flipped
		flip_v = false
		show_behind_parent = false
		return
	texture = _items
	region_rect = held_region(id)
	var at := hand(way, column)
	position = Vector2(-at.x if flipped else at.x, at.y)
	# always away from the body: facing you, the right hand is on the left of the picture
	flip_h = (way == "down") != flipped
	flip_v = swing and way != "up" and column > first   # comes down in the swing
	show_behind_parent = way == "up"
	_fist.region_rect = fist_region(way, column)
	_fist.flip_h = flipped
	_fist.position = -FIST / 2.0
