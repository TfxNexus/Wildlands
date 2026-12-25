class_name Caves
extends RefCounted
## Going down and up (roadmap 1.4). A cave mouth leads to a ladder underground, and the
## ladder leads back. Both only exist on the endless map.

var _world: Node2D
var under := false  # the player is underground


func _init(world: Node2D) -> void:
	_world = world


## Call every frame: darkness and slimes follow whether the player is underground.
func update() -> void:
	var now := CaveGenerator.is_under(_world.world_to_cell(_world.player.position))
	_world.spawner.underground = now
	_world.clock.set_underground(now)
	if now != under:
		under = now
		_world.audio.play_music("night" if under or _world.clock.is_night() else "day")


## Climbs down below a surface cell. The first visit digs out a landing with a ladder.
func enter(mouth: Vector2i) -> void:
	if _world.map == null:
		_world.hud.toast("The cave has collapsed. New worlds have open ones", 2.0)
		return
	var ladder := mouth + Vector2i(0, CaveGenerator.DEPTH)
	if _world.get_tile(ladder) != _world.T.CAVE_EXIT:
		for x in range(-2, 3):
			for y in range(-1, 3):
				_world.set_tile(ladder + Vector2i(x, y), _world.T.CAVE_FLOOR)
		_world.set_tile(ladder, _world.T.CAVE_EXIT)
	_arrive(ladder + Vector2i.DOWN)
	GameState.count("caves")
	_world.hud.toast("Down into the dark. %s on the ladder to leave" % Keybinds.name_of("interact"), 3.0)


## Climbs the ladder on this cell. Returns true if there was one.
func interact(cell: Vector2i) -> bool:
	if _world.get_tile(cell) != _world.T.CAVE_EXIT:
		return false
	_arrive(cell - Vector2i(0, CaveGenerator.DEPTH) + Vector2i.DOWN)
	return true


## Creative mode: straight down from here, or straight back up.
func toggle() -> void:
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	if CaveGenerator.is_under(here):
		_arrive(here - Vector2i(0, CaveGenerator.DEPTH))
	else:
		enter(here)


func _arrive(cell: Vector2i) -> void:
	_world.spawner.despawn_all()
	_world.creative.teleport(cell)  # the nearest open spot
	_world.map.update(_world.world_to_cell(_world.player.position))
	_world.refresh_view()
	for child in _world.player.get_children():
		if child is Camera2D:
			(child as Camera2D).reset_smoothing()
	update()
