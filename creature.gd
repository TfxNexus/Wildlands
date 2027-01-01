class_name Creature
extends Node2D
## What slimes, wild animals and bosses share: health, getting hit, being shoved, the
## health bar, moving along walls, elite variants, their pictures and how they attack.
## The world (parent) provides bodies, in_safe_zone() and `player`.

const SHEETS := "res://assets/art/creatures/%s.png"   # tools/draw_creatures.py: rows down, side, up
const POSES := {"idle": [0, 2], "walk": [2, 6], "windup": [8, 2], "strike": [10, 1], "hurt": [11, 1], "die": [12, 3]}
const COLUMNS := 15
const HURT_SECONDS := 0.18
const DIE_SECONDS := 0.35
const LIE_SECONDS := 0.5       # on the ground before it fades
const FADE_SECONDS := 0.3
const IDLE_SECONDS := 0.55     # per picture
const WALK_SECONDS := 0.1
const TURN_BIAS := 1.25        # a little more sideways than up or down before it turns: no flicker
const KNOCKBACK := 8.0
const CONTACT_RANGE := 11.0
const ELITE_TINT := Color(1.35, 1.1, 0.45)
const GOLD := Color("ffd23c")
const RED := Color("ff5466")

var hp := 1
var max_hp := 0
var damage := 0.0
var night := false         # silver hurts it more
var elite := false
var below := false         # under the ground: nothing can hit it
var mood := ""            # creative mode: "still" or "follow" instead of its own mind
var level := 0             # which one it is on (levels.gd): its own, as it can be in a tunnel while you aren't
var body := Vector2(10, 6)  # the box at its feet that walls and trees stop (bodies.gd)
var hit_radius := 0.0      # extra reach for hitting big creatures
var knockback := KNOCKBACK
var bar_y := -18.0         # top of the health bar; taller sprites sit it higher

var _world
var _sprite := Sprite2D.new()
var _tint := Color.WHITE
var _dying := false
var _cell := 32
var _row := 0              # 0 down, 1 side, 2 up
var _anim := 0.0
var _hurt_left := 0.0
var _attack_time := -1.0   # seconds into an attack; below 0 when not attacking
var _landed := false


func is_dying() -> bool:
	return _dying


## Puts on the sheet of a creature. The node stands at its feet.
func _dress(id: String) -> void:
	var sheet: Texture2D = load(SHEETS % id)
	_sprite.texture = sheet
	_cell = sheet.get_height() / 3
	_sprite.region_enabled = true
	_sprite.offset = Vector2(0, -_cell / 4.0)   # the feet are at three quarters of the cell
	_sprite.modulate = _tint
	bar_y = top_of(id) - 6.0
	_anim = randf() * 2.0                       # a group doesn't move in step
	_show("idle", 0.0)


## The first picture of a creature, facing you.
static func picture(id: String) -> AtlasTexture:
	var made := AtlasTexture.new()
	made.atlas = load(SHEETS % id)
	var cell := made.atlas.get_height() / 3
	made.region = Rect2(0, 0, cell, cell)
	return made


static var _tops := {}

## How far above its feet the highest pixel of a standing creature is (negative).
static func top_of(id: String) -> float:
	if not _tops.has(id):
		var sheet: Image = (load(SHEETS % id) as Texture2D).get_image()
		var cell := sheet.get_height() / 3
		var top := cell
		for row in 3:
			top = mini(top, sheet.get_region(Rect2i(0, row * cell, cell, cell)).get_used_rect().position.y)
		_tops[id] = float(top) - cell * 0.75
	return _tops[id]


## One step to a spot that is free, perhaps into a hill or out of it.
func step_to(to: Vector2) -> void:
	level = _world.bodies.level_after(level, global_position, to)
	global_position = to


## Turns the way it goes or looks.
func _face(way: Vector2) -> void:
	if way == Vector2.ZERO:
		return
	var sideways := absf(way.x) * (TURN_BIAS if _row == 1 else 1.0 / TURN_BIAS)
	_row = 1 if sideways >= absf(way.y) else (0 if way.y > 0.0 else 2)
	_sprite.flip_h = _row == 1 and way.x < 0.0


## Shows a pose, `t` (0 to 1) of the way through it.
func _show(pose: String, t: float) -> void:
	var place: Array = POSES[pose]
	var column: int = place[0] + clampi(int(t * place[1]), 0, place[1] - 1)
	_sprite.region_rect = Rect2(column * _cell, _row * _cell, _cell, _cell)


## The picture for this moment: attacking, hurt, walking or standing.
func _pose(delta: float, moving: bool) -> void:
	_anim += delta
	_hurt_left = maxf(0.0, _hurt_left - delta)
	if is_attacking():
		var windup := Balance.num("attack", "windup")
		if _attack_time < windup:
			_show("windup", _attack_time / windup)
			return
		if _attack_time < windup + Balance.num("attack", "strike"):
			_show("strike", 0.0)
			return
	if _hurt_left > 0.0:
		_show("hurt", 0.0)
	elif moving and not is_attacking():
		_show("walk", fmod(_anim / (WALK_SECONDS * 6.0), 1.0))
	else:
		_show("idle", fmod(_anim / (IDLE_SECONDS * 2.0), 1.0))


## Attacks have three parts (D-064): a wind-up you can step back from, the strike, and a pause.
func is_attacking() -> bool:
	return _attack_time >= 0.0


func _start_attack() -> void:
	_attack_time = 0.0
	_landed = false


## Carries on with an attack. True at the moment it hits something within `reach`.
func _attack_lands(delta: float, distance: float, reach: float) -> bool:
	if not is_attacking():
		return false
	_attack_time += delta
	var windup := Balance.num("attack", "windup")
	var hit := false
	if _attack_time >= windup and not _landed:
		_landed = true
		hit = distance <= reach + Balance.num("attack", "lunge") and not _world.apart(level, global_position)
	if _attack_time >= windup + Balance.num("attack", "strike") + Balance.num("attack", "recover"):
		_attack_time = -1.0
	return hit


## Nothing between it and the player that stops a glob.
func _clear_shot() -> bool:
	if _world.apart(level, global_position):
		return false
	var target: Vector2 = _world.player.global_position
	var steps := ceili(global_position.distance_to(target) / Projectile.STEP)
	var height: int = _world.heights.at(_world.cell_of(self))
	for i in range(1, steps):
		if Projectile.blocked(_world, global_position.lerp(target, float(i) / steps), height):
			return false
	return true


## Sends a glob at the player.
func _shoot(amount: float, distance: float, colour: Color = Projectile.GLOB) -> void:
	var shot := Projectile.new(_world)
	shot.level = _world.heights.at(_world.cell_of(self))
	shot.look = "glob"
	shot.colour = colour
	shot.from_player = false
	shot.damage = maxi(1, roundi(amount))
	shot.position = global_position
	shot.velocity = (_world.player.global_position - global_position).normalized() * Balance.num("spitter", "shot_speed")
	shot.lifetime = distance * 1.4 / shot.velocity.length()
	_world.add_child(shot)


## Falls over, lies there a moment and fades.
func _collapse() -> void:
	_dying = true
	set_physics_process(false)
	queue_redraw()
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void: _show("die", t), 0.0, 1.0, DIE_SECONDS)
	tw.tween_interval(LIE_SECONDS)
	tw.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	tw.tween_callback(queue_free)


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
	_hurt_left = HURT_SECONDS
	queue_redraw()
	var shove := push.normalized() * knockback
	if shove != Vector2.ZERO and _world.bodies.creature_can_go(self, global_position + shove):
		step_to(global_position + shove)
	_sprite.modulate = Color(2, 2, 2)
	create_tween().tween_property(_sprite, "modulate", _tint, 0.15)
	_on_hurt()
	if _world.impacts != null:
		_world.impacts.hit_creature(global_position, push, hp <= 0)
	if hp <= 0:
		_dying = true
		if _world.get("favors") != null:
			_world.favors.fell(self)
		_die()


## Stands still and can't hit (weapons.gd says for how long), until wake().
func daze() -> void:
	_attack_time = -1.0
	_hurt_left = 0.0
	_show("hurt", 0.0)
	set_physics_process(false)


func wake() -> void:
	set_physics_process(mood == "" and not _dying)


## True if it looks the way `push` points, which is away from whoever pushes.
func looks_away(push: Vector2, enough: float) -> bool:
	var looks := Vector2.DOWN if _row == 0 else Vector2.UP if _row == 2 else Vector2.LEFT if _sprite.flip_h else Vector2.RIGHT
	return looks.dot(push.normalized()) >= enough


## Each kind decides what being hit and dying mean.
func _on_hurt() -> void:
	pass


func _die() -> void:
	_collapse()


## Hits every creature in `list` in front of `origin`. Returns how many were hit.
static func hit_all(list: Array, origin: Vector2, center: Vector2, radius: float, amount: int) -> int:
	var hits := 0
	for creature: Creature in list:
		if not creature.is_dying() and not creature._world.apart(creature.level, creature.global_position) and creature.global_position.distance_to(center) <= radius + creature.hit_radius:
			var silver := int(ItemDefs.value(creature._world.inventory.held(), "night_damage")) if creature.night else 0
			creature.hurt(amount + silver, creature.global_position - origin)
			hits += 1
	return hits


func _shows_bar() -> bool:
	return true


## Health bar above the head, gold for elites (with a diamond over it).
func _draw() -> void:
	if _dying or not _shows_bar():
		return
	max_hp = maxi(max_hp, hp)
	draw_rect(Rect2(-8, bar_y, 16, 4), Color(0.07, 0.04, 0.12, 0.9))
	draw_rect(Rect2(-7, bar_y + 1, 14.0 * clampf(float(hp) / maxi(max_hp, 1), 0.0, 1.0), 2), GOLD if elite else RED)
	if elite:
		draw_colored_polygon(PackedVector2Array([Vector2(0, bar_y - 7), Vector2(3, bar_y - 4), Vector2(0, bar_y - 1), Vector2(-3, bar_y - 4)]), GOLD)
