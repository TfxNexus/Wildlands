class_name HandControls
extends Node
## Mouse and hotbar controls: aiming, left and right click, 1-9, smart aim (Z).

const REACH := 2           # tiles the mouse can reach
const SMART_REACH := 4.0   # tiles smart aim looks for something to lock on to
const ENEMY_REACH := 34.0  # pixels smart aim turns to hit a creature
const REPEAT := 0.32       # seconds between swings while the button is held
const GUARD_RANGE := 48.0  # pixels: with a creature this close, plants and rocks give way to the shield
const MOUSE_IDLE := 3.0    # after this long without moving it, the keys aim again

var mouse_aim := false
var smart := not ItemDefs.classic_tools
var locked_on := false  # smart aim is holding a target (the marker shows it)

var _world: Node2D
var _idle := 0.0
var _wait := 0.0
var _holding := false
var _guarding := false  # right button is down for the shield


func _init(world: Node2D) -> void:
	_world = world


func held() -> String:
	return _world.inventory.held()


## The cell that E, Q and the mouse buttons act on.
func target_cell() -> Vector2i:
	var here: Vector2i = _world.world_to_cell(_world.player.global_position)
	var cell: Vector2i = here + _world.player.facing
	if mouse_aim:
		var at: Vector2i = _world.world_to_cell(_world.get_global_mouse_position())
		var away := at - here
		if maxi(absi(away.x), absi(away.y)) <= REACH and away != Vector2i.ZERO:
			cell = at
		elif away != Vector2i.ZERO:
			cell = here + Vector2i(Vector2(away).normalized().round())
	var locked: Variant = _lock_on(here, cell)
	locked_on = locked != null
	return locked if locked != null else cell


## Smart aim: the nearest thing the held tool works on. With an empty hand, anything
## that can be gathered without a tool (bushes, herbs, trees).
func _lock_on(here: Vector2i, plain: Vector2i) -> Variant:
	var kind := ItemDefs.tool_kind(held())
	var bare := held() == ""
	if not smart or not (bare or kind == "chop" or kind == "mine"):
		return null
	# never skip past something you built, or water you are pointing at
	if _world.building.piece_at(plain) != "" or _world.get_tile(plain) == _world.T.WATER:
		return null
	var aim: Vector2 = _world.get_global_mouse_position() if mouse_aim \
		else _world.player.position + Vector2(_world.player.facing) * _world.TILE
	var best: Variant = null
	var best_d := INF
	for x in range(-4, 5):
		for y in range(-4, 5):
			if Vector2(x, y).length() > SMART_REACH:
				continue
			var cell := here + Vector2i(x, y)
			var rule := TileDefs.harvest(_world.get_tile(cell))
			if rule.is_empty() or (rule.has("tool") if bare else rule.get("sound", "") != kind):
				continue
			var d: float = _world.ground.map_to_local(cell).distance_to(aim)
			if d < best_d:
				best = cell
				best_d = d
	return best


static func toward(from: Vector2, to: Vector2) -> Vector2i:
	var way := to - from
	if absf(way.x) > absf(way.y):
		return Vector2i(int(signf(way.x)), 0)
	return Vector2i(0, int(signf(way.y)) if way.y != 0.0 else 1)


## The closest creature a swing could turn to, or null.
func _near_creature() -> Node2D:
	var best: Node2D = null
	var best_d := ENEMY_REACH
	for creature: Node2D in _world.creatures():
		var d: float = creature.position.distance_to(_world.player.position) - (creature as Creature).hit_radius
		if d < best_d:
			best = creature
			best_d = d
	return best


## One swing hits every creature in its arc and also the tree, rock or plant it reaches
## (D-040), or a piece you built. With smart aim it turns to the closest creature, even one behind you.
func attack() -> void:
	if _world.is_over():
		return
	if held() == "bow":
		_world.archery.start(false)
		return
	var near: Node2D = _near_creature() if smart else null
	var cell := target_cell()
	var way: Vector2i = _world.player.facing
	if near != null:
		way = toward(_world.player.position, near.position)
		# smart aim may hold something far off or on the other side: take what is in front
		if not _in_swing(cell, way):
			cell = _world.world_to_cell(_world.player.position) + way
	elif _world.building.piece_at(cell) != "" or not TileDefs.harvest(_world.get_tile(cell)).is_empty() \
			or TileDefs.get_def(_world.get_tile(cell)).has("dig"):
		way = toward(_world.player.position, _world.ground.map_to_local(cell))
	_world.player.facing = way
	_world.effects.swing(held(), way)
	var hits: int = _world._on_player_attacked()
	# in a fight, don't nag about a rock you have no pickaxe for
	if _world.building.piece_at(cell) != "":
		_world.building.strike(cell, hits > 0)
	else:
		_world._gathering.strike(cell, hits > 0)


func _in_swing(cell: Vector2i, way: Vector2i) -> bool:
	var away: Vector2i = cell - _world.world_to_cell(_world.player.position)
	return maxi(absi(away.x), absi(away.y)) <= REACH \
		and toward(_world.player.position, _world.ground.map_to_local(cell)) == way


## Left click: swing towards the mouse.
func primary() -> void:
	if _world.is_over() or _world.player.locked:
		return
	if held() == "bow":
		_world.archery.start(true)
		return
	_wait = REPEAT
	if mouse_aim:
		_world.player.facing = toward(_world.player.position, _world.get_global_mouse_position())
	attack()


## Right click: use what you point at, otherwise what you hold. False if there was
## nothing to do, which leaves the button free for the shield (D-044).
func secondary() -> bool:
	if _world.is_over() or _world.player.locked:
		return true
	var cell := target_cell()
	if not _world.player.boating and (_world.building.interact(cell) or _world.landmarks.interact(cell) \
			or _world.caves.interact(cell)):
		return true
	var id := held()
	if id == "torch" and _world.shield.worn() != "" and _threatened():
		return false  # in a fight the shield comes before placing a light
	# drinking comes first, even with a torch or food in your hand
	if not _world.player.boating and id != "raft" and (id == "torch" or not Building.PIECES.has(id)) \
			and _world.get_tile(cell) == _world.T.WATER and _world.survival.use_water(cell):
		return true
	if _world.player.boating and ItemDefs.has_tool("fish", _world.inventory) \
			and _world.get_tile(cell) == _world.T.WATER:
		_world._gathering.interact()  # a rod in hand fishes; pointing at land still goes ashore
	elif _world.player.boating or id == "raft":
		_world._actions.place()
	elif ItemDefs.summons(id) != "":
		_world.bosses.summon(ItemDefs.summons(id))
	elif Building.PIECES.has(id):
		GameState.build_choice = id
		_world._actions.place()
	elif id == "water" or id == "waterskin":
		if _world.get_tile(cell) == _world.T.WATER:
			_world._gathering.interact()
		else:
			_world.survival.drink()
	elif ItemDefs.heal_value(id) > 0.0:
		_world._actions.heal()
	elif ItemDefs.food_value(id) > 0.0 or ItemDefs.value(id, "drink") > 0.0:
		var full: bool = _world.stats.hunger >= SurvivalStats.MAX_HUNGER \
			and _world.stats.thirst >= SurvivalStats.MAX_THIRST
		if full and not ItemDefs.cures(id):
			_world.hud.toast("You're full")
		else:
			_world._actions.consume(id)
	elif ItemDefs.slot(id) != "":
		_world.survival.wear(id)
	else:
		var water: bool = _world.get_tile(cell) == _world.T.WATER
		var plain := not water and TileDefs.harvest(_world.get_tile(cell)).is_empty()
		if _world.shield.worn() != "" and (plain or (not water and _threatened())):
			return false
		_world._gathering.interact()
	return true


func _threatened() -> bool:
	return _world.creatures().any(func(c: Node2D) -> bool:
		return c.position.distance_to(_world.player.position) <= GUARD_RANGE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_aim = true
		_idle = 0.0
		return
	if _world.is_over():
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_9:
			_world.inventory.select(key.physical_keycode - KEY_1)
		elif event.is_action_pressed("smart_aim"):
			smart = not smart
			_world.hud.toast("Smart aim %s" % ("on" if smart else "off"))
		elif event.is_action_pressed("help"):
			_world.hud.toggle_help()
		return
	var click := event as InputEventMouseButton
	if click == null or _world.player.locked or _world.minimap.full_open or _world.creative.brush != "":
		return
	if click.button_index == MOUSE_BUTTON_LEFT:
		_holding = click.pressed
		mouse_aim = true
		if click.pressed:
			primary()
	elif click.button_index == MOUSE_BUTTON_RIGHT and click.pressed:
		mouse_aim = true
		_guarding = not secondary()
		_world.shield.held = _guarding
	elif click.pressed and click.button_index == MOUSE_BUTTON_WHEEL_UP:
		_world.inventory.select(_world.inventory.selected - 1)
	elif click.pressed and click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_world.inventory.select(_world.inventory.selected + 1)


func _process(delta: float) -> void:
	if _world.hud != null:
		_world.hud.set_smart(smart)
	_wait -= delta
	_idle += delta
	if _idle > MOUSE_IDLE and not _holding \
			and Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO:
		mouse_aim = false
	# facing follows the mouse, so you can back away and keep hitting what chases you
	_world.player.aim = toward(_world.player.position, _world.get_global_mouse_position()) \
		if mouse_aim and not _world.player.locked else Vector2i.ZERO
	if _guarding and (not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or _world.player.locked):
		_guarding = false
		_world.shield.held = false
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_holding = false
	elif _holding and _wait <= 0.0 and held() != "bow":
		primary()
