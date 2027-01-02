class_name HandControls
extends Node
## Mouse and hotbar controls: left and right click, 1-9, aim help (Z). What they act on is
## decided in aim.gd.

const ENEMY_REACH := 34.0  # pixels: how close a creature must be to aim a swing at it
const REPEAT := WeaponDefs.REPEAT   # seconds between swings while the button is held
const LAY_REPEAT := 0.18   # seconds between ground blocks or paths while the right button is held
const GUARD_RANGE := 48.0  # pixels: with a creature this close, plants and rocks give way to the shield
const MOUSE_IDLE := 3.0    # after this long without moving it, the keys aim again

var mouse_aim := false
var aim: Aim

var _world: Node2D
var _idle := 0.0
var _wait := 0.0
var _holding := false
var _laying := false
var _pressed_at := Vector2i.ZERO   # the tile under the mouse when a drag began
var _guarding := false  # right button is down for the shield


func _init(world: Node2D) -> void:
	_world = world
	aim = Aim.new(world)


func held() -> String:
	return _world.inventory.held()


## The same, or with a hammer in hand the piece it builds: "birch_wall" or "house".
func held_piece() -> String:
	return _world.building.hammer.piece() if held() == Hammer.ITEM else held()


## With a wire or conveyor in your hand you take up that, with the hammer what lies on top.
func _take_up_line(cell: Vector2i) -> bool:
	return (held() != Power.WIRE and _world.machines.strike(cell)) or (held() != Machines.BELT and _world.power.strike(cell))


## Where the mouse points in the world, or null while the keys aim.
func pointer() -> Variant:
	return _world.get_global_mouse_position() if mouse_aim else null


## The cell that right click and the use and place keys act on.
func target_cell() -> Vector2i:
	aim.pointer = pointer()
	var cell: Vector2i = aim.use().cell
	return _world.boats.beside(cell) if GameState.boat != 0 and not mouse_aim else cell


static func toward(from: Vector2, to: Vector2) -> Vector2i:
	var way := to - from
	if absf(way.x) > absf(way.y):
		return Vector2i(int(signf(way.x)), 0)
	return Vector2i(0, int(signf(way.y)) if way.y != 0.0 else 1)


## One swing goes in one of eight directions. It hits every creature in its arc and also
## the tree, rock, plant or built piece you aim at (D-040, D-056).
func attack() -> void:
	if _world.is_over():
		return
	if held() == "bow":
		_world.archery.start(false)
		return
	aim.pointer = pointer()
	if WeaponDefs.shoots(held()):
		_world.player.facing = toward(Vector2.ZERO, aim.way())
		_world.weapons.shoot(aim.way() if mouse_aim else Vector2(_world.player.facing))
		return
	var reach: float = _world.weapons.aim_reach()
	var roof: Roofs.Group = _world.roofs.aimed()
	if roof != null and aim.creature(reach) == null:
		_world.player.facing = toward(Vector2.ZERO, aim.way())
		_world.player.point_swipe(Aim.eight(aim.way()))
		_world.effects.swing(held(), Aim.eight(aim.way()))
		_world.roofs.strike(roof)
		return
	if (Building.is_line(held()) or held() == Hammer.ITEM) and aim.creature(reach) == null and _take_up_line(aim.plain_cell()):
		_world.player.facing = toward(Vector2.ZERO, aim.way())
		_world.player.point_swipe(Aim.eight(aim.way()))
		_world.effects.swing(held(), Aim.eight(aim.way()))
		return
	var target := aim.hit()
	var cell := target.cell
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	var near := aim.creature(reach)
	var to := aim.way()
	if near != null:
		to = near.position - _world.player.position
	elif target.state != "":
		to = _world.cell_to_world(cell) - _world.player.position
	var way := Aim.eight(to)
	if near != null and not _in_swing(cell, way):
		cell = _world.heights.real(here + way)  # what stands behind the creature, but never your own walls
		if _world.building.piece_at(cell) != "":
			cell = here
	_world.player.facing = toward(Vector2.ZERO, to)
	_world.player.point_swipe(way)
	_world.effects.swing(held(), way, to)
	var hits: int = _world._on_player_attacked(way, to)
	if near != null:
		hits = maxi(hits, 1)   # a heavy one is still coming down
	# in a fight, don't nag about a rock you have no pickaxe for
	if cell == here or Diving.is_down():
		return
	if _world.building.piece_at(cell) != "":
		_world.building.strike(cell, hits > 0)
	else:
		_world._gathering.strike(cell, hits > 0)


func _in_swing(cell: Vector2i, way: Vector2i) -> bool:
	var to: Vector2 = _world.cell_to_world(cell) - _world.player.position
	return aim.in_reach(cell) and to.normalized().dot(Vector2(way).normalized()) >= 0.5


## Left click: swing towards the mouse.
func primary() -> void:
	if _world.is_over() or _world.player.locked:
		return
	if held() == "bow":
		_world.archery.start(true)
		return
	if not _world.weapons.ready_to_hit():
		_world.weapons.queue()
		return
	_wait = WeaponDefs.wait(held())
	if mouse_aim:
		_world.player.facing = toward(_world.player.position, _world.get_global_mouse_position())
	attack()
	if not _breaks():
		_world.weapons.start(true)


## Space (or its key): the same without the mouse.
func key_attack() -> void:
	if not _world.weapons.ready_to_hit():
		return
	attack()
	if not _breaks():
		_world.weapons.start(false)


## Kept down on a tree, plant or wall with no creature about, the button goes on hitting it.
func _breaks() -> bool:
	return not WeaponDefs.shoots(held()) and aim.hit().state != "" and not _world.weapons.foe_near()


## Right click: use what you point at, otherwise what you hold. False if there was
## nothing to do, which leaves the button free for the shield (D-044).
func secondary() -> bool:
	if _world.is_over() or _world.player.locked:
		return true
	if _world.carts.is_riding():
		_world.carts.get_out()
		return true
	var cell := target_cell()
	if Diving.is_down():
		_world.diving.reach(cell)
		return true
	if _world.boats.use(cell) or _world.beacons.use(cell):
		return true
	if _world.people.greet(cell) or _world.companions.use(cell) or _world.keeping.use(cell) or _world.kitchen.use(cell) or _world.field_things.use(cell) or _world.machines.use(cell) or _world.power.use(cell) or _world.defence.use(cell) or _world.trade.use(cell) or _world.works.use(cell) or _world.bosses.use(cell):
		return true
	if _lay(cell):
		return true
	if not _world.player.boating and (_world.building.interact(cell) or _world.landmarks.interact(cell) \
			or _world.caves.interact(cell) or _world.lifts.interact(cell) or _world.portals.interact(cell) or _world.farm.use(cell)):
		return true
	var id := held_piece()
	if (_world.player.boating or not (id == "raft" or Building.PIECES.has(id) or GroundBlocks.is_block(id))) and _world.seabed.use(cell):
		return true
	if id == Hammer.STOREY and not _world.player.boating:
		_world.storeys.build(cell, _world.building.hammer.kind())
		return true
	if id == Hammer.CELLAR and not _world.player.boating:
		_world.storeys.cellars.build(cell, _world.building.hammer.kind())
		return true
	if Building.is_line(id) and not _world.player.boating:
		_world.building.line(id).place(cell)
		return true
	if Roofs.is_roof(id) and not _world.player.boating:
		_world.roofs.put_on(id, cell)
		return true
	if GroundBlocks.is_block(id) and not _world.player.boating:
		_world.hud.toast(_world.blocks.why_not(id, cell))
		return true
	if id == "torch" and _world.shield.worn() != "" and _threatened():
		return false  # in a fight the shield comes before placing a light
	if Hangings.can_hang(id) and not _world.player.boating:
		var wall: Vector2i = _world.hangings.aimed()
		if wall != Hangings.NONE or id != Hangings.TORCH:
			_world.hangings.put_on(id, wall)
			return true
	if ItemDefs.summons(id) != "" and _world.player.boating:
		_world.bosses.summon(ItemDefs.summons(id))
		return true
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
	elif id in ["water", "waterskin", "jug"]:
		if _world.get_tile(cell) == _world.T.WATER:
			_world._gathering.interact()
		elif _world.get_tile(cell) == TileDefs.id_of("MAGMA"):
			_world.caves.cool(cell)
		else:
			_world.survival.drink()
	elif ItemDefs.heal_value(id) > 0.0:
		_world._actions.heal()
	elif ItemDefs.food_value(id) > 0.0 or ItemDefs.value(id, "drink") > 0.0:
		var full: bool = _world.stats.hunger >= SurvivalStats.MAX_HUNGER \
			and _world.stats.thirst >= SurvivalStats.MAX_THIRST
		if full and not ItemDefs.cures(id) and ItemDefs.field(id, "boon") == "":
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


## Puts down the ground block in your hand, if there is one and it fits.
func _lay(cell: Vector2i) -> bool:
	if not GroundBlocks.is_block(held()) or _world.player.boating or aim.beats_block(cell):
		return false
	return _world.blocks.lay(held(), cell)


## Right button down with a wall, fence or floor in hand: hold it to drag (build_drag.gd).
func begin_drag(under: Vector2i) -> bool:
	if _world.is_over() or _world.player.locked or _world.player.boating:
		return false
	var cell := target_cell()
	if aim.is_usable(cell) and not (Building.is_line(held()) and _world.building.line(held()).is_node(_world.heights.real(cell))):
		return false
	_pressed_at = under
	return _world.building.drag.start(held_piece(), cell)


## Every frame: the tile under the mouse, and whether the button is still down.
func drag_on(under: Vector2i, down: bool) -> void:
	var drag: BuildDrag = _world.building.drag
	if not drag.is_active():
		return
	if _world.is_over() or _world.player.locked or held_piece() != drag.id:
		drag.cancel()
		return
	# aim help may have picked the tile next to the mouse: a plain click stays on it
	drag.move(drag.from if under == _pressed_at else under)
	if not down:
		drag.finish()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _world != null and _world.building != null:
		_world.building.drag.cancel()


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
		elif key.ctrl_pressed and key.keycode == KEY_Z:
			if not _world.player.locked and not _world.creative.tools.active:
				_world.building.drag.undo()
		elif event.is_action_pressed("smart_aim"):
			GameSettings.aim_help = (GameSettings.aim_help + 1) % Aim.HELP_NAMES.size()
			GameSettings.save()
			_world.hud.toast("Aim help: %s" % Aim.HELP_NAMES[GameSettings.aim_help])
		elif held() == Hammer.ITEM and event.is_action_pressed("build_shape"):
			_world.building.hammer.next_shape(-1 if key.shift_pressed else 1)
		elif held() == Hammer.ITEM and event.is_action_pressed("build_kind"):
			_world.building.hammer.next_kind(-1 if key.shift_pressed else 1)
		elif held() == Hammer.ITEM and event.is_action_pressed("build_page"):
			_world.building.hammer.turn_page()
		elif event.is_action_pressed("restart") and not _world.player.locked and not _world.creative.tools.active:
			_world.furniture.turn(target_cell())
		elif event.is_action_pressed("help"):
			_world.hud.toggle_help()
		return
	var click := event as InputEventMouseButton
	if click == null or _world.player.locked or _world.minimap.full_open or _world.creative.tools.active:
		return
	if _world.fishing.active and click.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if click.pressed:
			_world.fishing.press()
		return
	if click.button_index == MOUSE_BUTTON_LEFT:
		if _world.building.drag.is_active():   # changed your mind
			_world.building.drag.cancel()
			return
		_holding = click.pressed
		mouse_aim = true
		if click.pressed:
			primary()
	elif click.button_index == MOUSE_BUTTON_RIGHT and click.pressed:
		mouse_aim = true
		if begin_drag(_world.world_to_cell(_world.get_global_mouse_position())):
			return
		_laying = GroundBlocks.is_block(held()) or Building.is_cover(held_piece()) or Farm.is_for_fields(held()) or _world.farm.is_ripe(target_cell())
		_wait = LAY_REPEAT * 1.5
		_guarding = not secondary()
		_world.shield.held = _guarding
	elif click.pressed and held() == Hammer.ITEM and click.shift_pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_world.building.hammer.next_shape(-1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	elif click.pressed and click.button_index == MOUSE_BUTTON_WHEEL_UP:
		_world.inventory.select(_world.inventory.selected - 1)
	elif click.pressed and click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_world.inventory.select(_world.inventory.selected + 1)


func _process(delta: float) -> void:
	if _world.hud != null:
		_world.hud.set_aim_help(GameSettings.aim_help)
	drag_on(_world.world_to_cell(_world.get_global_mouse_position()), Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	_world.fishing.pulling = _world.fishing.active and not _world.player.locked and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_action_pressed("attack") or Input.is_action_pressed("interact"))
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
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or _world.player.locked:
		_laying = false
	elif _laying and _wait <= 0.0:  # draw a path with the button held
		_wait = LAY_REPEAT
		if _world.farm.fits(target_cell()) and not _world.player.boating:   # work along the rows
			_world.farm.use(target_cell())
		elif Building.is_cover(held_piece()) and _world.building.can_place(held_piece(), target_cell()):
			secondary()
		else:
			_lay(target_cell())
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_holding = false
		_world.digging.let_go()
	elif _holding and _wait <= 0.0 and held() != "bow" and not _world.weapons.charging:
		primary()
