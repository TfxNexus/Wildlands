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
	_world.carts.put_down()
	GameState.day = _world.clock.day
	GameState.time = _world.clock.time
	GameState.player_position = _world.player.standing_at()
	GameState.player_level = _world.level
	GameState.facing = _world.player.facing
	var slimes: Array = []
	var packs: Array = []
	for e in _world.spawner.enemies():
		if not e.is_dying() and not e is Raider:   # those come back by themselves (raids.gd)
			# the fourth number is flags: 1 elite, 2 spitter, and 4 for each level inside a hill
			slimes.append([e.rests_at().x, e.rests_at().y, e.hp, int(e.elite) + 2 * int(e is Spitter) + 4 * maxi(0, e.level)])
			if e is Foe or e.pack.size() > 1:   # who it is, and the number of its pack
				if e.pack.size() > 1 and not e.pack in packs:
					packs.append(e.pack)   # (one that came alone has -1)
				slimes[-1].append_array([e.look(), packs.find(e.pack)])
	GameState.enemies = slimes
	GameState.drops = _world.drops.to_rows()
	var done := GameState.save_game()
	_world.carts.pick_up()
	return done


func restore_campfires_and_slimes() -> void:
	if _world.map != null:
		_world.map.light_all()
	for cell: Vector2i in GameState.places:
		_world.lights.on_placed(cell, WorldData.top(GameState.places[cell]))
	for wall: Vector2i in GameState.hung:
		if _world.hangings.at(wall) == Hangings.TORCH:
			_world.lights.add_torch(wall)
	var packs := {}
	for row in GameState.enemies:
		var one: Enemy = _world.spawner.restore(Vector2(row[0], row[1]), int(row[2]), row.size() > 3 and int(row[3]) & 1 == 1,
			row.size() > 3 and int(row[3]) & 2 == 2, int(row[3]) >> 2 if row.size() > 3 and int(row[3]) >= 4 else mini(_world.level, 0), row[4] if row.size() > 4 else "")
		if row.size() > 5 and int(row[5]) >= 0:
			if not packs.has(int(row[5])):
				packs[int(row[5])] = []
			packs[int(row[5])].append(one)
			one.pack = packs[int(row[5])]
