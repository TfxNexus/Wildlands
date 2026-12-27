class_name RunSaver
extends RefCounted
## Moves state between the running world and GameState, which writes the save file.

var _world: Node2D


func _init(world: Node2D) -> void:
	_world = world


## Copies the clock, player and slimes into GameState and writes the file.
func save() -> bool:
	if _world.is_over():
		return false
	GameState.day = _world.clock.day
	GameState.time = _world.clock.time
	GameState.player_position = _world.player.position
	GameState.facing = _world.player.facing
	var slimes: Array = []
	for e in _world.spawner.enemies():
		if not e.is_dying():
			# the fourth number is flags: 1 elite, 2 spitter (older builds read a plain slime)
			slimes.append([e.position.x, e.position.y, e.hp, int(e.elite) + 2 * int(e is Spitter)])
	GameState.enemies = slimes
	GameState.drops = _world.drops.to_rows()
	return GameState.save_game()


## Puts the saved tiles over the freshly generated map (before anything is drawn).
func apply_saved_tiles(grid: Dictionary) -> void:
	for cell: Vector2i in GameState.changed_tiles:
		var type: int = GameState.changed_tiles[cell]
		if grid.has(cell) and TileDefs.exists(type):
			grid[cell] = type


func restore_campfires_and_slimes() -> void:
	for cell: Vector2i in GameState.changed_tiles:
		if _world.get_tile(cell) == _world.T.CAMPFIRE:
			_world.lights.add(cell)
		elif _world.get_tile(cell) == _world.T.TORCH:
			_world.lights.add_torch(cell)
	for row in GameState.enemies:
		_world.spawner.restore(Vector2(row[0], row[1]), int(row[2]), row.size() > 3 and int(row[3]) & 1 == 1,
			row.size() > 3 and int(row[3]) & 2 == 2)
