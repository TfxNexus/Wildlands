class_name Projectile
extends Node2D
## Anything that flies (1.8): arrows now, creature shots and turrets later. It hits creatures
## when a player fired it, otherwise the player. Stops at walls, rocks, trees and doors.

const STEP := 4.0          # px checked at a time, so fast shots can't skip over things
const HIT_RADIUS := 7.0
const LENGTH := 9.0
const GLOB := Color("f0862a")
const LIFT := Vector2(0, -6)  # drawn at chest height; `position` is over the ground

var velocity := Vector2.ZERO
var damage := 1
var from_player := true
var lifetime := 1.0
var item := ""             # what can be picked up again, or ""
var level := Heights.TOP    # how high it was shot from: higher ground stops it
var look := "arrow"        # "arrow", "glob", or from weapons.gd "bolt", "knife" and "spark"
var colour := GLOB         # of a glob or spark
var pierce := 0            # how many more it goes through
var burst := 0.0           # px: everyone this close to where it ends gets half
var stun := 0.0            # seconds whoever it hits stands still
var size := 1.0            # of a glob
var venom := 0.0           # seconds of poison for you, if the hit hurt
var sticky := 0.0          # seconds you walk slowly, the same way
var make := 0              # of what shot it: its enchantment works on whoever it hits
var recover: Array = []    # chance to find it again after [a miss, a hit]; empty: as an arrow
var only: Creature         # shot from a tower at this one: over walls, and it can't miss while that one lives
var homing := false       # it has one
var rise := 0.0            # px: how much higher than chest height it began

var _world: Node2D
var _spent := false
var _struck: Array[Creature] = []   # went through these
var _age := 0.0


func _init(world: Node2D) -> void:
	_world = world
	z_index = 4


func _physics_process(delta: float) -> void:
	advance(delta)


## One frame of flight (also used by the tests).
func advance(delta: float) -> void:
	if _spent:
		return
	var time := minf(delta, lifetime)
	lifetime -= time
	_age += time
	if is_instance_valid(only) and not only.is_dying():
		var to := only.position - position
		rise = move_toward(rise, 0.0, rise * minf(1.0, velocity.length() * time / maxf(1.0, to.length())))
		velocity = to.normalized() * velocity.length()
	var way := velocity * time
	var steps := maxi(1, ceili(way.length() / STEP))
	for i in steps:
		var next := position + way / steps
		if not homing and blocked(_world, next, level):
			_end(_chance(0))
			return
		position = next
		if _hit():
			return
	if lifetime <= 0.0:
		_end(_chance(0))
	queue_redraw()


## Water, low plants and fences can be shot over; walls, doors, rocks and trees can't, nor can
## ground higher than `from_level`.
static func blocked(world: Node2D, pos: Vector2, from_level: int = Heights.TOP) -> bool:
	var type: int = world.get_tile(world.world_to_cell(pos))
	if world.heights.at(world.world_to_cell(pos)) > from_level:
		return true
	if TileDefs.get_def(type).get("fence", false):  # and gates: low enough
		return false
	if TileDefs.is_door(type) or TileDefs.get_def(type).has("lock"):
		return true
	if TileDefs.is_walkable(type) or type == world.T.CAMPFIRE or type == TileDefs.id_of("TORCH"):
		return false
	return TileDefs.get_def(type).get("built", false) \
		or TileDefs.harvest(type).get("sound", "") in ["chop", "mine"]


func _hit() -> bool:
	if homing:
		if is_instance_valid(only) and not only.is_dying() and only.position.distance_to(position) <= HIT_RADIUS:
			only.hurt(damage, velocity)
			_end(0.0)
			return true
	elif from_player:
		for creature: Creature in _world.creatures():
			if not creature.is_dying() and not creature in _struck and not _world.apart(creature.level, creature.position) and creature.position.distance_to(position) <= HIT_RADIUS + creature.hit_radius:
				creature.hurt(roundi(damage * _world.weapons.lucky(make, creature)), velocity)
				_world.weapons.stun(creature, stun)
				_world.weapons.enchanted(creature, make)
				_struck.append(creature)
				if pierce > 0:
					pierce -= 1
					continue
				_end(_chance(1))
				return true
	elif not _world.player.dead and _world.player.position.distance_to(position) <= HIT_RADIUS:
		# "from" lies back along the flight, so a shield facing the shot blocks it
		var had: float = _world.stats.health
		_world._take_hit(float(damage), position - velocity.normalized() * 16.0)
		if _world.stats.health < had:   # a shield keeps it off
			_world.stats.add_poison(venom)
			_world.hazards.tangle(sticky)
		_end(0.0)
		return true
	return false


func _chance(hit: int) -> float:
	return float(recover[hit]) if not recover.is_empty() else Balance.num("bow", ["recover_miss", "recover_hit"][hit])


func _end(recover_chance: float) -> void:
	_spent = true
	if burst > 0.0:
		_world.weapons.burst(position, burst, damage, _struck.back() if not _struck.is_empty() else null, colour, level)
	if item != "" and randf() < recover_chance:
		_world.drops.spawn(item, 1, 0, position)
	queue_free()


func _draw() -> void:
	if look == "glob":
		draw_circle(LIFT, 2.5 * size + 1.0, Color(0.1, 0.06, 0.04))
		draw_circle(LIFT, 2.5 * size, colour)
		draw_circle(LIFT + Vector2(-1, -1) * size, size, colour.lightened(0.6))
		return
	var way := velocity.normalized()
	if look == "spark":
		for i in range(4, 0, -1):   # the trail
			draw_circle(LIFT - way * i * 4.0, 2.6 - i * 0.5, Color(colour, 0.7 - i * 0.14))
		draw_circle(LIFT, 4.5, Color(0.1, 0.06, 0.1))
		draw_circle(LIFT, 3.5, colour)
		draw_circle(LIFT + Vector2(-0.5, -0.5), 1.8, colour.lightened(0.7))
		return
	if look == "knife":   # turns over and over
		var turn := way.rotated(_age * 22.0)
		draw_line(LIFT - turn * 5.0, LIFT + turn * 5.0, Color(0.1, 0.06, 0.04), 4.0)
		draw_line(LIFT, LIFT + turn * 4.0, Color("d8e6ee"), 2.0)
		draw_line(LIFT - turn * 4.0, LIFT, Color("a06a3a"), 2.0)
		return
	var lift := LIFT - Vector2(0, rise)
	var tip := lift + way * LENGTH * 0.5
	var tail := lift - way * LENGTH * 0.5
	draw_line(tail, tip, Color(0.1, 0.06, 0.04), 3.0)
	draw_line(tail, tip, Color("b8803f") if look == "arrow" else Color("8a96b0"), 1.0 if look == "arrow" else 2.0)
	draw_line(tip - way * 2.0, tip, Color("ecffff"), 2.0)
	for side in [-1.0, 1.0]:
		draw_line(tail + way * 2.0, tail + way.orthogonal() * side * 2.5, Color("fff6e2"), 1.0)
