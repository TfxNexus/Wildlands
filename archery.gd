class_name Archery
extends Node2D
## Drawing and releasing the bow (1.8). Hold left click (or the swing key) to draw and let
## go to shoot. A longer draw flies faster, further and hits harder.

var drawing := false
var drawn := 0.0          # seconds held so far

var _world: Node2D
var _mouse := false


func _init(world: Node2D) -> void:
	_world = world
	z_index = 6


## Starts a draw. False (with a message) if there is nothing to shoot.
func start(mouse: bool) -> bool:
	if drawing or not _can_hold():
		return false
	if _world.inventory.count("arrow") == 0 and not Crafting.costless:
		_world.hud.toast("No arrows (%s to craft)" % Keybinds.name_of("craft"))
		return false
	drawing = true
	drawn = 0.0
	_mouse = mouse
	return true


func _can_hold() -> bool:
	var player: Player = _world.player
	return not _world.is_over() and not player.locked and not player.boating \
		and _world.inventory.held() == "bow"


## 0 to 1: how far the string is back.
func power() -> float:
	return clampf(drawn / Balance.num("bow", "draw_seconds"), 0.0, 1.0)


## Lets go towards `way`. Returns the arrow, or null if the draw was too short or unpaid.
func release(way: Vector2) -> Projectile:
	if not drawing:
		return null
	var strength := power()
	var long_enough := drawn >= Balance.num("bow", "min_draw")
	stop()
	if not long_enough or way == Vector2.ZERO:
		return null
	if not _world.stats.spend_stamina(Balance.num("bow", "stamina")):
		_world.hud.toast("Too tired. Rest a moment")
		return null
	var free: bool = Crafting.costless or randf() < _world.survival.worn_share("save_arrows")
	if not free and not _world.inventory.remove("arrow", 1):
		return null
	var arrow := Projectile.new(_world)
	arrow.position = _world.player.position
	arrow.velocity = way.normalized() * lerpf(Balance.num("bow", "speed_min"), Balance.num("bow", "speed_max"), strength)
	arrow.damage = roundi(lerpf(Balance.num("bow", "damage_min"), Balance.num("bow", "damage_max"), strength)) + roundi(Gear.more_damage(ItemDefs.BOW_DAMAGE, _world.inventory.held_make()) * lerpf(0.5, 1.0, strength))
	arrow.make = _world.inventory.held_make()
	arrow.lifetime = Balance.num("bow", "range") * lerpf(0.6, 1.0, strength) / arrow.velocity.length()
	arrow.level = _world.heights.at(_world.world_to_cell(_world.player.position))
	arrow.lifetime *= 1.0 + Balance.num("bow", "height_range") * arrow.level  # further from a hill
	arrow.pierce = 1 if strength >= 1.0 else 0   # a full draw goes through the first one
	arrow.item = "" if free else "arrow"
	_world.add_child(arrow)
	_world.audio.play("chop")
	return arrow


func stop() -> void:
	drawing = false
	drawn = 0.0
	_world.player.drawing = false
	_world.player.draw_power = 0.0
	queue_redraw()


## Towards the mouse, or the way you face when shooting with the keyboard.
func _aim() -> Vector2:
	if _mouse:
		return _world.get_global_mouse_position() - (_world.player.position + Projectile.LIFT)
	return Vector2(_world.player.facing)


func _process(delta: float) -> void:
	if not drawing:
		return
	if not _can_hold():
		stop()  # a menu, another item or the raft lowers the bow
		return
	drawn += delta * (1.0 + _world.survival.worn_value("draw"))
	_world.player.drawing = true
	_world.player.draw_power = power()
	var down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) if _mouse else Input.is_action_pressed("attack")
	if not down:
		release(_aim())
	queue_redraw()


## A meter over your head (gold when full) and a short line showing the way.
func _draw() -> void:
	if not drawing:
		return
	var at: Vector2 = _world.player.position
	var full := power() >= 1.0
	var over := at + Vector2(0, -8 if _world.player.facing.y < 0 else 0)   # clear of a bow held up
	draw_rect(Rect2(over + Vector2(-8, -36), Vector2(16, 3)), Color(0.07, 0.04, 0.12, 0.9))
	draw_rect(Rect2(over + Vector2(-7, -35), Vector2(14.0 * power(), 1)), Color("ffd23c") if full else Color.WHITE)
	var way := _aim().normalized()
	var clear := 28.0 if _world.player.facing.y < 0 else 20.0   # past the arrow on the bow
	draw_line(at + Projectile.LIFT + way * clear, at + Projectile.LIFT + way * (clear + 3.0 + 8.0 * power()),
		Color(1, 1, 1, 0.7), 1.0)
