class_name Shield
extends Node
## The off-hand shield (1.8, D-044). Hold right click, with nothing else claiming it, to raise it.
## A raised shield stops part of a hit from in front, for some stamina.

const SIZE := 12.0      # pixels on screen
const FLASH := 0.15     # seconds the shield lights up after a block

## True while right click is held for the shield (set by hand_controls.gd).
var held := false

var _world: Node2D
var _sprite := Sprite2D.new()
var _flash := 0.0


func _init(world: Node2D) -> void:
	_world = world


func _ready() -> void:
	_sprite.texture = load(PlayerLook.ICONS)
	_sprite.region_enabled = true
	_sprite.scale = Vector2.ONE * (SIZE / 16.0)
	_sprite.visible = false
	_world.player.add_child(_sprite)


## The shield in the off-hand slot, or "".
func worn() -> String:
	return String(GameState.equipment.get("off", ""))


## Held up and able to stop a hit: not mid-swing, on the raft, in a menu or out of breath.
func is_raised() -> bool:
	var player: Player = _world.player
	return held and worn() != "" and not player.dead and not player.locked and not player.boating \
		and not player.is_swinging() and not player.drawing and _world.stats.stamina >= ItemDefs.value(worn(), "block_cost")


## A hit from `from` arrives. Returns the share the shield stops (0 to 1) and pays for it.
func block(from: Vector2) -> float:
	if not is_raised():
		return 0.0
	var player: Player = _world.player
	var way := (from - player.global_position).normalized()
	if way.dot(Vector2(player.facing)) < Balance.num("combat", "block_arc"):
		return 0.0  # from the side or behind
	if not _world.stats.spend_stamina(ItemDefs.value(worn(), "block_cost")):
		return 0.0
	_flash = FLASH
	_world.audio.play("mine")
	return ItemDefs.value(worn(), "block")


func _process(delta: float) -> void:
	var up := is_raised()
	var player: Player = _world.player
	player.guarding = up
	_flash = maxf(0.0, _flash - delta)
	_sprite.visible = up
	if not up:
		return
	_sprite.region_rect = Rect2(ItemDefs.icon_index(worn()) * 16, 0, 16, 16)
	_sprite.position = Vector2(player.facing) * 6.0 + Vector2(0, -4)
	_sprite.show_behind_parent = player.facing.y < 0
	_sprite.self_modulate = Color(2, 2, 2) if _flash > 0.0 else Color.WHITE
