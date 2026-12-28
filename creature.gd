class_name Creature
extends Node2D
## What slimes, wild animals and bosses share: health, getting hit, being shoved, the
## health bar, moving along walls and elite variants.
## The world (parent) provides bodies, in_safe_zone() and `player`.

const FRAME := 16
const KNOCKBACK := 8.0
const CONTACT_RANGE := 11.0
const ELITE_TINT := Color(1.35, 1.1, 0.45)
const GOLD := Color("ffd23c")
const RED := Color("ff5466")

var hp := 1
var max_hp := 0
var damage := 0.0
var elite := false
var body := Vector2(10, 6)  # the box at its feet that walls and trees stop (bodies.gd)
var hit_radius := 0.0      # extra reach for hitting big creatures
var knockback := KNOCKBACK
var bar_y := -18.0         # top of the health bar; taller sprites sit it higher

var _world
var _sprite := Sprite2D.new()
var _tint := Color.WHITE
var _dying := false


func is_dying() -> bool:
	return _dying


## Tougher, harder hitting and golden. Call after hp and damage are set.
func make_elite() -> void:
	elite = true
	hp = roundi(hp * Balance.num("elite", "hp"))
	max_hp = hp
	damage *= Balance.num("elite", "damage")
	_tint = ELITE_TINT


## Rolls whether a naturally spawned creature is an elite.
static func roll_elite(level: int) -> bool:
	if level < int(Balance.num("elite", "from_level")):
		return false
	var chance := Balance.num("elite", "chance") + Balance.num("elite", "chance_per_level") * level
	return randf() < minf(chance, Balance.num("elite", "chance_max"))


## Takes damage and is pushed away from `push` (a direction). Dies at 0 hp.
func hurt(amount: int, push: Vector2 = Vector2.ZERO) -> void:
	if _dying or hp <= 0:
		return
	max_hp = maxi(max_hp, hp)
	hp -= amount
	queue_redraw()
	var shove := push.normalized() * knockback
	if shove != Vector2.ZERO and _world.bodies.creature_can_go(self, global_position + shove):
		global_position += shove
	_sprite.modulate = Color(2, 2, 2)
	create_tween().tween_property(_sprite, "modulate", _tint, 0.15)
	_on_hurt()
	if _world.impacts != null:
		_world.impacts.hit_creature(global_position, push, hp <= 0)
	if hp <= 0:
		_dying = true
		_die()


## Each kind decides what being hit and dying mean.
func _on_hurt() -> void:
	pass


func _die() -> void:
	queue_free()


## Hits every creature in `list` in front of `origin`. Returns how many were hit.
static func hit_all(list: Array, origin: Vector2, center: Vector2, radius: float, amount: int) -> int:
	var hits := 0
	for creature: Creature in list:
		if not creature.is_dying() and creature.global_position.distance_to(center) <= radius + creature.hit_radius:
			creature.hurt(amount, creature.global_position - origin)
			hits += 1
	return hits


func _shows_bar() -> bool:
	return true


## Health bar above the head, gold for elites (with a diamond over it).
func _draw() -> void:
	if not _shows_bar():
		return
	max_hp = maxi(max_hp, hp)
	draw_rect(Rect2(-8, bar_y, 16, 4), Color(0.07, 0.04, 0.12, 0.9))
	draw_rect(Rect2(-7, bar_y + 1, 14.0 * clampf(float(hp) / maxi(max_hp, 1), 0.0, 1.0), 2), GOLD if elite else RED)
	if elite:
		draw_colored_polygon(PackedVector2Array([Vector2(0, bar_y - 7), Vector2(3, bar_y - 4), Vector2(0, bar_y - 1), Vector2(-3, bar_y - 4)]), GOLD)
