class_name Sleeping
extends RefCounted
## Sleeping in a bed (A-16): from dusk it skips to dawn, if no enemy is near. Your body
## gets as hungry and thirsty as if you had waited, and rests.

const NEAR := 128.0         # px: an enemy this close keeps you awake
const FADE_SECONDS := 0.7
const DARK_SECONDS := 0.5
const MACHINE_STEP := 5.0     # and so do machines and the power they run on
const FIELD_STEP := 60.0      # seconds: fields and what waters them take turns

var asleep := false

var _world: Node2D


func _init(world: Node2D) -> void:
	_world = world


## Why you can't sleep now, or "".
func why_not() -> String:
	if not _world.clock.is_night():
		return "You can sleep once it is dark"
	if _world.raids.is_on():
		return "You can't sleep while raiders are here"
	if enemy_near():
		return "You can't sleep with enemies near"
	return ""


## Goes to bed. Returns false (and does nothing) if you can't sleep now.
func start() -> bool:
	if asleep or why_not() != "":
		return false
	asleep = true
	_world.player.locked = true
	_world.effects.use("sleep", "")
	var layer := CanvasLayer.new()
	layer.layer = 5
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.modulate.a = 0.0
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	_world.add_child(layer)
	var tween := layer.create_tween()
	tween.tween_property(black, "modulate:a", 1.0, FADE_SECONDS)
	tween.tween_callback(pass_night)
	tween.tween_interval(DARK_SECONDS)
	tween.tween_property(black, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(func() -> void:
		asleep = false
		_world.player.locked = false
		layer.queue_free())
	return true


## Moves everything on to dawn at once.
func pass_night() -> void:
	if _world.is_over():
		return
	var left := fposmod(DayNight.NIGHT_END - _world.clock.time, 1.0) * DayNight.DAY_SECONDS + 0.1
	_world.stats.sleep(left, _world.rooms.is_in("bedroom", GameState.bed))
	_world._gathering.update_regrow(left)
	for part in ceili(left / FIELD_STEP):   # sprinklers go on all night
		_world.weather.ahead = part * FIELD_STEP
		_world.field_things.advance(minf(FIELD_STEP, left - part * FIELD_STEP))
		_world.farm.advance(minf(FIELD_STEP, left - part * FIELD_STEP))
		for i in ceili(FIELD_STEP / MACHINE_STEP):
			var seconds := minf(MACHINE_STEP, left - part * FIELD_STEP - i * MACHINE_STEP)
			if seconds > 0.0:
				_world.power.advance(seconds)
				for k in ceili(seconds):   # carts load and unload in between
					_world.machines.advance(minf(1.0, seconds - k))
					for n in 4:
						_world.carts.update(0.25)
	_world.weather.ahead = 0.0
	_world.keeping.advance(left)
	_world.seabed.advance(left)
	_world.kitchen.advance(left)
	_world.settlers.advance(left)
	_world.trade.advance(left)
	_world.boats.advance(left)
	_world.blocks.creep(left)
	_world.clock.advance(left)  # last: dawn sends the slimes away and saves the game


## Behind closed walls and doors only what is in the room with you counts.
func enemy_near() -> bool:
	if _world.bosses.alive():
		return true
	var at: Vector2 = _world.player.position
	var indoors: bool = _world.survival.is_indoors()
	var hostile: Array = []
	hostile.append_array(_world.spawner.enemies())
	hostile.append_array(_world.animals.animals().filter(func(a: Animal) -> bool: return a.hunts()))
	return hostile.any(func(one: Creature) -> bool:
		return not one.is_dying() and one.position.distance_to(at) < NEAR \
			and (not indoors or _world.building.is_enclosed(_world.cell_of(one))))
