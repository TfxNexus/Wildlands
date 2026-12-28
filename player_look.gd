class_name PlayerLook
extends Sprite2D
## The character's picture: how they look, what they wear and what is in their hand.
## The body, hair, clothes and armour are stacked onto one sheet (character_art.gd), so the
## world and the inventory picture change together. This node is the held item, a child of
## the character's sprite.

const TOOLS_PATH := "res://assets/art/character/tools.png"
const TOOL_CELL := 64
const SMALL := 10.0 / 16.0   # food and materials in the hand; tools are full size
## Poses that have their own picture of an axe, a pickaxe or a sword.
const TOOL_POSES: Array[String] = ["chop", "mine", "punch"]

## The stacked sheet. Every animation frame points at this.
var sheet: ImageTexture
## The same pixels, readable without a screen (the tests run headless).
var picture: Image

var _shown := ""
var _icons: Texture2D = load(Icons.PATH)
var _tools: Texture2D = load(TOOLS_PATH)


func _init() -> void:
	picture = CharacterArt.build(CharacterArt.repaired({}), {})
	sheet = ImageTexture.create_from_image(picture)
	region_enabled = true
	visible = false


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


## Shows the item in the hand for this frame. "" shows nothing.
func hold(id: String, pose: String, way: String, column: int, flipped: bool) -> void:
	visible = id != ""
	if not visible:
		return
	var material := CharacterArt.material_of(id)
	if pose in TOOL_POSES:
		visible = material >= 0
		if not visible:
			return                          # hand_effects.gd swings the icon instead
		var first: int = CharacterArt.poses()["poses"][TOOL_POSES[0]][0]
		texture = _tools
		region_rect = Rect2((column - first) * TOOL_CELL, (material * 3 + CharacterArt.DIRS.find(way)) * TOOL_CELL, TOOL_CELL, TOOL_CELL)
		position = Vector2.ZERO
		scale = Vector2.ONE
		flip_h = flipped
		show_behind_parent = false
		return
	texture = _icons
	region_rect = Icons.region(id)
	var tool := ItemDefs.tool_kind(id) != "" or ItemDefs.value(id, "damage") > 0.0
	scale = Vector2.ONE * (1.0 if tool else SMALL)
	# a tool's icon has its handle at the lower left, and the hand holds it there; facing
	# you the right hand is on the left of the picture, so it is mirrored
	var mirror := way == "down"
	var from_hand := Vector2(5, -5) if tool else Vector2(2, -1)
	position = hand(way, column) + (from_hand * Vector2(-1, 1) if mirror else from_hand)
	if flipped:
		position.x = -position.x
	flip_h = mirror != flipped
	show_behind_parent = way == "up"
