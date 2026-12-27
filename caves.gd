class_name Caves
extends RefCounted
## Going down and up (roadmap 1.4). A cave mouth leads to a ladder underground, and the
## ladder leads back. Both only exist on the endless map.

var _world: Node2D
var under := false  # the player is underground
var _place := ""    # the underground place you are in
var _told_water := false  # the drinking hint has been shown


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
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	if under and not _told_water and _world.DIRS4.any(func(d: Vector2i) -> bool:
			return _world.get_tile(here + d) == _world.T.WATER):
		_told_water = true
		_world.hud.toast("Fresh water. Point at it and right click to drink", 4.0)
	var found := CaveGenerator.place_at(GameState.world_seed, _world.world_to_cell(_world.player.position))
	var kind: String = "" if found.is_empty() else found[0]
	if kind != _place:
		_place = kind
		if kind != "":
			_world.hud.toast("You found %s" % CaveGenerator.PLACE_NAMES[kind], 3.0)


## Climbs down below a surface cell. The first visit digs out a landing with a ladder.
func enter(mouth: Vector2i) -> void:
	if _world.map == null:
		_world.hud.toast("The cave has collapsed. New worlds have open ones", 2.0)
		return
	var ladder := mouth + Vector2i(0, CaveGenerator.DEPTH)
	if _world.get_tile(ladder) != _world.T.CAVE_EXIT:
		for x in range(-2, 3):
			for y in range(-1, 3):
				# only clear rock, so nothing you built or could still mine is lost
				var cell := ladder + Vector2i(x, y)
				_world.map.ensure(cell)
				var landing: bool = Vector2i(x, y) == Vector2i.DOWN and not TileDefs.get_def(_world.get_tile(cell)).get("built", false)
				if landing or _world.get_tile(cell) in [_world.T.CAVE_WALL, _world.T.WATER]:
					_world.set_tile(cell, _world.T.CAVE_FLOOR)
		_world.set_tile(ladder, _world.T.CAVE_EXIT)
	_arrive(ladder + Vector2i.DOWN)
	GameState.count("caves")
	_world.hud.toast("Down into the dark. Right click the ladder to leave", 3.0)


## Climbs the ladder on this cell. Returns true if there was one.
func interact(cell: Vector2i) -> bool:
	if _world.get_tile(cell) == _world.T.DUG_HOLE:
		enter(cell)
		_fade_in()
		return true
	if _world.get_tile(cell) == _world.T.CAVE_CHEST:
		var place := CaveGenerator.place_at(GameState.world_seed, cell)
		_world.set_tile(cell, _world.T.CAVE_CHEST_OPEN)
		_world.audio.play("craft")
		_world._gathering.give(DropTables.roll("grotto_chest" if not place.is_empty() and place[0] == "grotto"
			else "mine_chest"), _world.ground.map_to_local(cell + Vector2i.DOWN))
		return true
	if _world.get_tile(cell) != _world.T.CAVE_EXIT:
		return false
	_arrive(cell - Vector2i(0, CaveGenerator.DEPTH) + Vector2i.DOWN)
	return true


## The climb down: the screen comes back from black.
func _fade_in() -> void:
	var layer := CanvasLayer.new()
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(black)
	_world.add_child(layer)
	var tween := layer.create_tween()
	tween.tween_property(black, "modulate:a", 0.0, 0.6)
	tween.tween_callback(layer.queue_free)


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
