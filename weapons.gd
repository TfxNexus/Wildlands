class_name Weapons
extends Node2D
## What sets the weapons apart (3.3, D-156): reach, speed, stamina and a special move each, from
## data/weapons.json. A click hits at once. Keep the button down and the special gets ready;
## let go when the bar is gold. The bow has its own script (archery.gd).

const QUEUE := 0.25        # seconds: a click this early counts as soon as the weapon is ready
const BEHIND := 14.0       # px behind a creature that a shadow step lands
const AWAY := 0.35         # how much it must look away from you to be hit in the back
const FAN := 0.22          # radians between the shots of a fan
const BURN_SECONDS := 3.0
const CHILL_SECONDS := 0.8
const LEECH := 2.0
const FIRE := Color("ff8a2e")
const GOLD := Color("ffd23c")
const INK := Color(0.07, 0.04, 0.12)

var charging := false
var held_for := 0.0        # seconds since the click

var _world: Node2D
var _mouse := false
var _id := ""              # what was in your hand when it began
var _cool := 0.0
var _cool_all := 1.0
var _queued := 0.0
var _blow := {}            # a heavy one that is still coming down: {"left", "way", "id", "special"}
var _burning := {}         # creature -> [seconds left, to the next tick, damage of a tick]
var _stunned := {}         # creature -> seconds left
var _marks: Array[Dictionary] = []   # {"look", "at", "way", "size", "age", "life", "colour"}


func _init(world: Node2D) -> void:
	_world = world
	z_index = 7


func held() -> String:
	return _world.inventory.held()


func ready_to_hit() -> bool:
	return _cool <= 0.0


## A click that came too early: it counts in a moment if the weapon is nearly ready.
func queue() -> void:
	_queued = QUEUE


## How far from you a creature may be for a swing to turn to it.
func aim_reach() -> float:
	return maxf(HandControls.ENEMY_REACH, WeaponDefs.num(held(), "reach") + 6.0)


func foe_near() -> bool:
	return _world.creatures().any(func(one: Creature) -> bool: return not one.is_dying() \
		and one.position.distance_to(_world.player.position) <= float(WeaponDefs.data()["foe_near"]) and not _world.apart(one.level, one.position))


# --- Hitting ---------------------------------------------------------------------------------

## One swing towards `way`. Returns how many were hit (0 while a heavy one comes down).
func strike(way: Vector2, special: bool = false) -> int:
	var id := held()
	_rest(id)
	if WeaponDefs.num(id, "windup", special) > 0.0:
		_blow = {"left": WeaponDefs.num(id, "windup", special), "way": way, "id": id, "special": special}
		return 0
	return _land(way, id, special)


func _rest(id: String) -> void:
	_cool_all = WeaponDefs.wait(id) * (1.0 - Gear.value(_world.inventory.held_make(), "quick")) if WeaponDefs.kind(id) != "" else 0.0
	_cool = _cool_all


func _land(way: Vector2, id: String, special: bool) -> int:
	way = way.normalized()
	var from: Vector2 = _world.player.global_position
	var found := _struck(from, way, id, special)
	_show(from, way, id, special)
	if found.is_empty():
		return 0
	var amount: float = _world.attack_damage() * WeaponDefs.num(id, "damage", true, 1.0) if special else float(_world.attack_damage())
	if not special and WeaponDefs.num(id, "stamina") > 0.0 and not _world.stats.spend_stamina(WeaponDefs.num(id, "stamina")):
		amount *= float(WeaponDefs.data()["tired"])
	for one: Creature in found:
		_hurt(one, amount, one.global_position - from, id, special)
	return found.size()


func _hurt(one: Creature, amount: float, push: Vector2, id: String, special: bool) -> void:
	if one.night:
		amount += ItemDefs.value(id, "night_damage")
	var back := WeaponDefs.num(id, "back")
	if back > 0.0 and (special or _stunned.has(one) or one.looks_away(push, AWAY)):
		amount *= back
		_mark("cross", one.global_position + Vector2(0, one.bar_y * 0.5), push, 9.0, 0.3, GOLD)
	var make: int = _world.inventory.held_make()
	amount *= lucky(make, one)
	var shove := one.knockback
	one.knockback = shove * WeaponDefs.num(id, "shove", special, WeaponDefs.num(id, "shove", false, 1.0))
	stun(one, WeaponDefs.num(id, "stun", special))   # first: a dazed guard drops its shield
	one.hurt(maxi(1, roundi(amount)), push)
	one.knockback = shove
	enchanted(one, make)


## Who stands in the way of it.
func _struck(from: Vector2, way: Vector2, id: String, special: bool) -> Array[Creature]:
	var shape := WeaponDefs.word(id, "shape", special)
	var reach := WeaponDefs.num(id, "reach", special, 12.0)
	var radius := WeaponDefs.num(id, "radius", special, 14.0)
	var out: Array[Creature] = []
	for one: Creature in _world.creatures():
		if one.is_dying() or _world.apart(one.level, one.global_position):
			continue
		var at := one.global_position
		var near := at
		match shape:
			"around":
				near = from
			"line":
				near = Geometry2D.get_closest_point_to_segment(at, from, from + way * reach)
			_:   # tools too: a round spot in front of you
				near = from + way * reach
		if near.distance_to(at) <= radius + one.hit_radius and (shape == "" or shape == "arc" or _open(from, at)):
			out.append(one)
	return out


## No wall, door or tree between. Fences are low enough to reach over.
func _open(from: Vector2, to: Vector2) -> bool:
	var level: int = maxi(_world.heights.at(_world.world_to_cell(from)), _world.heights.at(_world.world_to_cell(to)))
	var steps := ceili(from.distance_to(to) / Projectile.STEP)
	for i in range(1, steps):
		var at := from.lerp(to, float(i) / steps)
		var cell: Vector2i = _world.world_to_cell(at)
		if cell != _world.world_to_cell(to) and cell != _world.world_to_cell(from) and Projectile.blocked(_world, at, level):
			return false
	return true


## It can't move or hit for a while. Bosses shake it off.
func stun(one: Creature, seconds: float) -> void:
	if seconds <= 0.0 or one.is_dying() or one is Boss or one is KrakenArm:
		return
	_stunned[one] = maxf(seconds, _stunned.get(one, 0.0))
	one.daze()


func is_stunned(one: Creature) -> bool:
	return _stunned.has(one)


# --- Shooting --------------------------------------------------------------------------------

## A bolt, spark or knife towards `way`, or a fan of them. Returns what flies.
func shoot(way: Vector2, special: bool = false) -> Array[Projectile]:
	var id := held()
	var out: Array[Projectile] = []
	if way == Vector2.ZERO or _world.player.diving:
		return out
	var ammo := WeaponDefs.word(id, "ammo").replace("self", id)
	var shots := int(WeaponDefs.num(id, "shots", special, 1.0))
	if ammo != "" and not Crafting.costless:
		shots = mini(shots, _world.inventory.count(ammo))
		if shots == 0:
			_world.hud.toast("No arrows (%s to craft)" % Keybinds.name_of("craft"))
			return out
	if not special and not _world.stats.spend_stamina(WeaponDefs.num(id, "stamina")):
		_world.hud.toast("Too tired. Rest a moment")
		return out
	_rest(id)
	var amount: float = _world.attack_damage() * WeaponDefs.num(id, "damage", special, 1.0) if special else float(_world.attack_damage())
	var paid := 0
	for i in shots:
		var shot := Projectile.new(_world)
		shot.position = _world.player.position
		shot.velocity = way.normalized().rotated((i - (shots - 1) / 2.0) * FAN) * WeaponDefs.num(id, "speed")
		shot.damage = maxi(1, roundi(amount))
		shot.level = _world.heights.at(_world.world_to_cell(_world.player.position))
		shot.lifetime = WeaponDefs.num(id, "range", special, WeaponDefs.num(id, "range")) / WeaponDefs.num(id, "speed") * (1.0 + Balance.num("bow", "height_range") * shot.level)
		shot.look = WeaponDefs.word(id, "look")
		shot.pierce = int(WeaponDefs.num(id, "pierce", special))
		shot.recover = [WeaponDefs.num(id, "recover_miss"), WeaponDefs.num(id, "recover_hit")]
		shot.burst = ItemDefs.value(id, "burst")
		shot.make = _world.inventory.held_make()
		shot.stun = ItemDefs.value(id, "stun")
		if ItemDefs.field(id, "glow") != "":
			shot.colour = Color(ItemDefs.field(id, "glow"))
		if ammo != "" and not Crafting.costless and not (ammo == "arrow" and randf() < _world.survival.worn_share("save_arrows")):
			shot.item = ammo
			paid += 1
		out.append(shot)
		_world.add_child(shot)
	if paid > 0:
		_world.inventory.remove(ammo, paid)   # last, as it may be the last one in your hand
	_world.effects.wield(id, way, WeaponDefs.word(id, "motion", special))
	_world.audio.play("chop", {"staff": 1.8, "throwing": 1.5}.get(WeaponDefs.kind(id), 0.8))
	return out


## Everyone around `at` gets half, and the flash shows it.
func burst(at: Vector2, radius: float, amount: int, but: Creature, colour: Color, from_level: int) -> void:
	_mark("ring", at + Projectile.LIFT, Vector2.ZERO, radius, 0.3, colour)
	for one: Creature in _world.creatures():
		if one != but and not one.is_dying() and not _world.apart(one.level, one.position) \
				and _world.heights.at(_world.world_to_cell(one.position)) <= from_level and one.position.distance_to(at) <= radius + one.hit_radius:
			one.hurt(maxi(1, roundi(amount * 0.5)), one.position - at)


# --- Enchantments (gear.gd) ------------------------------------------------------------------

## 2 if an enchantment makes this hit count twice, otherwise 1.
func lucky(make: int, one: Creature) -> float:
	if randf() >= Gear.value(make, "crit"):
		return 1.0
	_mark("cross", one.global_position + Vector2(0, one.bar_y * 0.5), Vector2.RIGHT, 9.0, 0.3, Color(Gear.spell(make)["color"]))
	return 2.0


## What the enchantment of the weapon does to whoever it hit, and to you.
func enchanted(one: Creature, make: int) -> void:
	if Gear.enchantment(make) == 0:
		return
	var colour := Color(Gear.spell(make)["color"])
	if Gear.value(make, "burn") > 0.0 and not one.is_dying():
		_burning[one] = [BURN_SECONDS, 1.0, int(Gear.value(make, "burn"))]
	if randf() < Gear.value(make, "chill"):
		stun(one, CHILL_SECONDS)
		_mark("ring", one.global_position + Vector2(0, one.bar_y * 0.5), Vector2.ZERO, 10.0, 0.4, colour)
	if randf() < Gear.value(make, "leech"):
		_world.stats.heal(LEECH)
		_mark("ring", _world.player.global_position + Projectile.LIFT, Vector2.ZERO, 9.0, 0.35, colour)


func _burn(delta: float) -> void:
	for one: Variant in _burning.keys():
		if not is_instance_valid(one) or one.is_dying():
			_burning.erase(one)
			continue
		var fire: Array = _burning[one]
		fire[0] -= delta
		fire[1] -= delta
		if fire[1] <= 0.001:
			fire[1] += 1.0
			_mark("ring", one.global_position + Vector2(0, one.bar_y * 0.5), Vector2.ZERO, 7.0, 0.3, FIRE)
			one.hurt(fire[2])
		if fire[0] <= 0.001:
			_burning.erase(one)


# --- The special move ------------------------------------------------------------------------

## The button went down and stays down: from now on the special gets ready.
func start(mouse: bool) -> void:
	if WeaponDefs.kind(held()) == "" or charging or _world.is_over():
		return
	charging = true
	held_for = 0.0
	_mouse = mouse
	_id = held()


func stop() -> void:
	charging = false
	held_for = 0.0
	_world.player.charging = false


## 0 to 1: how ready it is.
func power() -> float:
	if not charging:
		return 0.0
	return clampf((held_for - float(WeaponDefs.data()["charge_from"])) / WeaponDefs.num(_id, "charge", true, 1.0), 0.0, 1.0)


## Lets go. True if the special came.
func release(way: Vector2) -> bool:
	var full := power() >= 1.0
	stop()
	if not full or way == Vector2.ZERO:
		return false
	var id := held()
	if WeaponDefs.shoots(id):
		var ammo := WeaponDefs.word(id, "ammo").replace("self", id)
		if ammo != "" and not Crafting.costless and _world.inventory.count(ammo) == 0:
			return not shoot(way, true).is_empty()   # says what is missing
	if not _world.stats.spend_stamina(WeaponDefs.num(id, "stamina", true)):
		_world.hud.toast("Too tired for that. Rest a moment")
		return false
	_world.player.facing = HandControls.toward(Vector2.ZERO, way)
	if WeaponDefs.shoots(id):
		return not shoot(way, true).is_empty()
	_world.effects.wield(id, way, WeaponDefs.word(id, "motion", true))
	_world.audio.play("chop", 0.7)
	if WeaponDefs.num(id, "step", true) > 0.0:
		_shadow_step(way, id)
		return true
	strike(way, true)
	if WeaponDefs.num(id, "dash", true) > 0.0:
		_dash(way, WeaponDefs.num(id, "dash", true))
	return true


func _on_foot() -> bool:
	var player: Player = _world.player
	return not player.boating and not player.diving and player.carried == null


func _dash(way: Vector2, far: float) -> void:
	if _on_foot():
		_world.player.dash(way.normalized() * far)


## Behind the closest one on that side, and a stab in its back. With nobody there, a quick step.
func _shadow_step(way: Vector2, id: String) -> void:
	_rest(id)
	var from: Vector2 = _world.player.global_position
	var best: Creature = null
	var best_d := WeaponDefs.num(id, "step", true)
	for one: Creature in _world.creatures():
		var to := one.global_position - from
		if one.is_dying() or _world.apart(one.level, one.global_position) or to.length() > best_d \
				or to.normalized().dot(way.normalized()) < 0.5 or not _open(from, one.global_position):
			continue
		best = one
		best_d = to.length()
	if best == null:
		_dash(way, WeaponDefs.num(id, "step", true) * 0.5)
		return
	var to := (best.global_position - from).normalized()
	var spot := best.global_position + to * (BEHIND + best.hit_radius)
	if _on_foot() and _world.can_move_to(spot) and _world.heights.joined(_world.world_to_cell(from), _world.world_to_cell(spot)) and _open(from, spot):
		_mark("ghost", from + Player.CHEST, to, from.distance_to(spot), 0.3, Color("b9a4ff"))
		_world.player.step_to(spot)
		_world.player.facing = HandControls.toward(spot, best.global_position)
		_world.effects.wield(id, -to, WeaponDefs.word(id, "motion", true))
	elif best_d > WeaponDefs.num(id, "reach") + best.hit_radius + 8.0:
		_dash(way, WeaponDefs.num(id, "step", true) * 0.5)   # no room behind it, and too far to stab
		return
	_hurt(best, _world.attack_damage() * WeaponDefs.num(id, "damage", true, 1.0), best.global_position - _world.player.global_position, id, true)


## Towards the mouse, or the way you face with the keyboard.
func aim_way() -> Vector2:
	if _mouse:
		return _world.get_global_mouse_position() - (_world.player.position + Projectile.LIFT)
	return Vector2(_world.player.facing)


func _process(delta: float) -> void:
	advance(delta)
	if not charging:
		return
	if _world.is_over() or _world.player.locked or held() != _id:
		stop()
		return
	held_for += delta
	_world.player.charging = power() > 0.0
	if not (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) if _mouse else Input.is_action_pressed("attack")):
		release(aim_way())


## Everything that runs out with time (also used by the tests).
func advance(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	_queued = maxf(0.0, _queued - delta)
	if not _blow.is_empty():
		_blow["left"] -= delta
		if _blow["left"] <= 0.0:
			var blow := _blow
			_blow = {}
			if held() == blow["id"] and not _world.is_over():
				_land(blow["way"], blow["id"], blow["special"])
	_burn(delta)
	for one: Variant in _stunned.keys():
		_stunned[one] -= delta
		if not is_instance_valid(one):
			_stunned.erase(one)
		elif _stunned[one] <= 0.0 or one.is_dying():
			_stunned.erase(one)
			one.wake()
	for i in range(_marks.size() - 1, -1, -1):
		_marks[i]["age"] += delta
		if _marks[i]["age"] >= _marks[i]["life"]:
			_marks.remove_at(i)
	if _queued > 0.0 and _cool <= 0.0:
		_queued = 0.0
		_world.controls.primary()
	queue_redraw()


# --- Pictures --------------------------------------------------------------------------------

## A mark for others to leave: "ring", "cross" or "plus".
func mark(look: String, at: Vector2, size: float, colour: Color) -> void:
	_mark(look, at, Vector2.RIGHT, size, 0.35, colour)


func _mark(look: String, at: Vector2, way: Vector2, size: float, life: float, colour: Color = Color.WHITE) -> void:
	_marks.append({"look": look, "at": at, "way": way.normalized(), "size": size, "age": 0.0, "life": life, "colour": colour})


func _show(from: Vector2, way: Vector2, id: String, special: bool) -> void:
	match WeaponDefs.word(id, "shape", special):
		"line":
			_mark("streak", from + Player.CHEST, way, WeaponDefs.num(id, "reach", special), 0.14)
		"around":
			var slam := WeaponDefs.kind(id) == "warhammer"
			_mark("ring" if slam else "whirl", from + (Vector2.ZERO if slam else Player.CHEST), way, WeaponDefs.num(id, "radius", special), 0.35, Color("ead9b4") if slam else Color.WHITE)
	if WeaponDefs.kind(id) == "warhammer":
		_world.effects.puff(_world.world_to_cell(from + way * (0.0 if special else WeaponDefs.num(id, "reach"))))
		_world.impacts.shake(Impacts.BREAK_SHAKE)
		_world.audio.play("mine", 0.7)


func _bar(over: Vector2, share: float, colour: Color) -> void:
	draw_rect(Rect2(over + Vector2(-8, -36), Vector2(16, 3)), Color(INK, 0.9))
	draw_rect(Rect2(over + Vector2(-7, -35), Vector2(roundf(14.0 * share), 1)), colour)


func _draw() -> void:
	var at: Vector2 = _world.player.position.round()
	if charging and power() > 0.0:
		_bar(at, power(), GOLD if power() >= 1.0 else Color.WHITE)
	elif _cool > 0.0 and WeaponDefs.kind(held()) == "crossbow":
		_bar(at, 1.0 - _cool / _cool_all, Color("9ab8d8"))   # it is being loaded
	for one: Variant in _stunned:
		if is_instance_valid(one):
			for i in 3:
				var turn := Time.get_ticks_msec() * 0.005 + i * TAU / 3.0
				var star: Vector2 = (one.position + Vector2(cos(turn) * 7.0, one.bar_y - 3.0 + sin(turn) * 2.5)).round()
				draw_rect(Rect2(star - Vector2(1, 0), Vector2(3, 1)), GOLD)
				draw_rect(Rect2(star - Vector2(0, 1), Vector2(1, 3)), GOLD)
	for one: Variant in _burning:
		if is_instance_valid(one):
			for i in 3:   # little flames that lick up
				var t := fmod(Time.get_ticks_msec() * 0.002 + i / 3.0, 1.0)
				var flame: Vector2 = (one.position + Vector2((i - 1) * 5.0, one.bar_y * (0.2 + 0.6 * t))).round()
				draw_rect(Rect2(flame - Vector2(2, 3), Vector2(5, 6)), Color(INK, 0.7 * (1.0 - t)))
				draw_rect(Rect2(flame - Vector2(1, 2), Vector2(3, 4)), Color(FIRE, 1.0 - t * 0.5))
				draw_rect(Rect2(flame - Vector2(0, 4), Vector2(1, 2)), Color(FIRE, 1.0 - t * 0.5))
				draw_rect(Rect2(flame, Vector2(1, 2)), Color(GOLD, 1.0 - t * 0.5))
	for mark in _marks:
		var t: float = mark["age"] / mark["life"]
		var here: Vector2 = mark["at"]
		var way: Vector2 = mark["way"]
		var size: float = mark["size"]
		var colour := Color(mark["colour"], 0.8 * (1.0 - t))
		match mark["look"]:
			"streak":
				for side: float in [-3.0, 3.0]:
					var beside := here + way.orthogonal() * side
					draw_line(beside + way * size * (0.35 + 0.3 * t), beside + way * size * 0.95, Color(colour, colour.a * 0.7), 1.0)
				draw_line(here + way * size * (0.5 + 0.3 * t), here + way * size, colour, 2.0)
			"whirl":
				draw_arc(here, size - 4.0, way.angle() + TAU * t, way.angle() + TAU * minf(1.0, t + 0.4) + 0.6, 20, colour, 3.0)
			"ring":
				var ring := PackedVector2Array()
				for i in 25:
					ring.append(here + Vector2.from_angle(i * TAU / 24.0) * size * (0.35 + 0.65 * ease(t, 0.4)) * Vector2(1.0, 0.8))
				draw_polyline(ring, colour, 3.0)
			"cross":
				for spread: float in [PI / 4.0, -PI / 4.0]:
					var arm := way.rotated(spread) * size * (0.5 + 0.5 * t)
					draw_line(here - arm, here + arm, Color(INK, colour.a), 4.0)
					draw_line(here - arm, here + arm, colour, 2.0)
			"plus":
				var rise := here - Vector2(0, roundf(8.0 * t))
				for grown: float in [1.0, 0.0]:
					draw_rect(Rect2(rise - Vector2(3 + grown, 1 + grown), Vector2(7, 3) + Vector2.ONE * 2.0 * grown), colour if grown == 0.0 else Color(INK, colour.a))
					draw_rect(Rect2(rise - Vector2(1 + grown, 3 + grown), Vector2(3, 7) + Vector2.ONE * 2.0 * grown), colour if grown == 0.0 else Color(INK, colour.a))
				draw_rect(Rect2(rise - Vector2(3, 1), Vector2(7, 3)), colour)
			"ghost":
				for i in 7:
					var bit := (here + way * size * i / 6.0 + Vector2(0, (i % 3 - 1) * 4.0)).round()
					draw_rect(Rect2(bit - Vector2(2, 3), Vector2(4, 6)), Color(colour, colour.a * (0.3 + i * 0.1)))


# --- Creative mode ---------------------------------------------------------------------------

## Every kind of weapon in your bag, and slimes that stand still to try them on.
func make_targets() -> int:
	for id: String in ["iron_sword", "iron_spear", "iron_warhammer", "iron_dagger", "bow", "crossbow", "ember_staff", "frost_staff"]:
		if _world.inventory.count(id) == 0:
			_world.inventory.add(id, 1)
	_world.inventory.add("throwing_knife", 20)
	_world.inventory.add("arrow", 50)
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	var many := 0
	for step: Vector2i in [Vector2i(3, 0), Vector2i(4, 1), Vector2i(4, -1), Vector2i(-4, 0), Vector2i(-4, 1), Vector2i(0, 4)]:
		if _world.is_walkable(_world.cell_to_world(here + step)):
			var slime: Enemy = _world.spawner.spawn_at(here + step)
			if slime != null:
				slime.hp = 60
				slime.max_hp = 60
				_world.creative.set_mood(slime, "still")
				many += 1
	return many
