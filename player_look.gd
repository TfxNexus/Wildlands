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
const WEAPONS_PATH := "res://assets/art/character/weapons.png"   # a row per weapon, turned in 16 steps (tools/draw_weapons.py)
const WEAPON_CELL := 48
const TURNS := 16
const BOW_PATH := "res://assets/art/character/bow.png"     # aimed: three steps of the string
const SHOVEL_PATH := "res://assets/art/character/shovel.png"   # digging: four steps, three rows
## What you build, and the raft. Not what burns.
const BIG: Array[String] = ["leanto", "wall", "door", "floor", "bed", "storage", "furnace", "anvil", "raft"]
const SHAPES: Array[String] = ["wall", "door", "floor", "window", "halfwall", "fence", "gate", "pillar", "roof", "staircase",
	"table", "counter", "chair", "stool", "bench", "bookshelf", "cupboard", "barrel", "planter", "lamp", "shelf"]  # in any material
const HAT_HEIGHT := 5.0       # px: what you carry sits this much higher on a hat or helmet
const TORCH_CELL := 24
const TORCH_STEPS := 4        # of the flame
const TORCH_STEP_MSEC := 130
const TORCH_GRIP := Vector2(1, -4)   # outwards and up, from the fist to the middle of the picture
const FIST := Vector2(4, 4)
## Poses that have their own picture of an axe, a pickaxe or a sword.
const TOOL_POSES: Array[String] = ["chop", "mine", "punch", "dig"]

## The stacked sheet. Every animation frame points at this.
var sheet: ImageTexture
## The same pixels, readable without a screen (the tests run headless).
var picture: Image

var _shown := ""
var _hat := false
var _items: Texture2D = load(HELD_PATH)
var _fist := Sprite2D.new()   # the fingers again, over what they hold
var _tools: Texture2D = load(TOOLS_PATH)
var _bow: Texture2D = load(BOW_PATH)
var _weapons: Texture2D = load(WEAPONS_PATH)
var _shovel: Texture2D = load(SHOVEL_PATH)
var _torch: Texture2D = load(TileArt.TORCH_PATH)
var _icons: Texture2D = load(Icons.PATH)


## `ready_made`: the pixels of somebody else, already stacked.
func _init(ready_made: Image = null) -> void:
	picture = ready_made if ready_made != null else CharacterArt.build(CharacterArt.repaired({}), {})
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
	_hat = equipment.get("head", "") != ""
	picture = CharacterArt.build(CharacterArt.repaired(look), equipment)
	sheet.update(picture)


## Things too big for one hand are carried on the head.
static func is_big(id: String) -> bool:
	return id in BIG or id.get_slice("_", id.get_slice_count("_") - 1) in SHAPES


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
	rotation = 0.0
	offset = Vector2.ZERO
	_fist.rotation = 0.0
	if pose.begins_with("aim"):
		texture = _bow
		var step := (column - first) / (1 if pose == "aim" else 6)
		region_rect = Rect2(step * HELD_CELL, 0, HELD_CELL, HELD_CELL)
		var grip := hand(way, column)
		position = Vector2(-grip.x if flipped else grip.x, grip.y)
		flip_h = flipped
		flip_v = false
		# drawn aiming to the right; a quarter turn for the others keeps the pixels whole
		rotation = {"down": PI / 2.0, "side": 0.0, "up": -PI / 2.0}[way]
		show_behind_parent = way == "up"
		_place_fist(way, column, flipped)
		return
	if pose == "dig":
		texture = _shovel
		region_rect = Rect2((column - first) * TOOL_CELL, CharacterArt.DIRS.find(way) * TOOL_CELL, TOOL_CELL, TOOL_CELL)
		position = Vector2.ZERO
		flip_h = flipped
		flip_v = false
		show_behind_parent = way == "up"
		return
	if pose.begins_with("carry"):
		texture = _icons
		region_rect = Icons.region(id)
		position = hand(way, column) - Vector2(0, HAT_HEIGHT if _hat else 0.0)
		flip_h = false
		flip_v = false
		show_behind_parent = false
		_fist.visible = false
		return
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
	var back := way == "side" and pose.begins_with("guard")   # held behind you, the shield is in front
	flip_h = (way == "down" or back) != flipped
	flip_v = swing and way != "up" and column > first   # comes down in the swing
	if id == "torch":                                   # the flame moves, and always points up
		texture = _torch
		region_rect = Rect2(Time.get_ticks_msec() / TORCH_STEP_MSEC % TORCH_STEPS * TORCH_CELL, 0, TORCH_CELL, TORCH_CELL)
		offset = Vector2(-TORCH_GRIP.x if flip_h else TORCH_GRIP.x, TORCH_GRIP.y)
		flip_v = false
	show_behind_parent = way == "up" or back
	_fist.visible = _fist.visible and not back
	_place_fist(way, column, flipped)


## The weapon points at `angle`, pushed `out` px through the fist. Called right after hold().
func wield(id: String, angle: float, out: float, way: String, column: int, flipped: bool) -> void:
	var row := int(ItemDefs.value(id, "art")) - 1
	if row < 0 or not visible:
		return
	texture = _weapons
	region_rect = Rect2(posmod(roundi(angle / TAU * TURNS), TURNS) * WEAPON_CELL, row * WEAPON_CELL, WEAPON_CELL, WEAPON_CELL)
	var at := hand(way, column)
	position = Vector2(-at.x if flipped else at.x, at.y)
	rotation = 0.0
	flip_h = false
	flip_v = false
	offset = (Vector2.from_angle(angle) * out).round()
	show_behind_parent = way == "up"
	_fist.visible = way != "up"
	_place_fist(way, column, flipped)


## The fingers go over the middle of what is held, and stay upright when that is turned.
func _place_fist(way: String, column: int, flipped: bool) -> void:
	_fist.region_rect = fist_region(way, column)
	_fist.flip_h = flipped
	_fist.rotation = -rotation
	_fist.position = (-FIST / 2.0).rotated(-rotation)
