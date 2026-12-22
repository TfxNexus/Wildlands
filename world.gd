extends Node2D

signal tile_changed(cell: Vector2i, old_type: int, new_type: int)

const TITLE_SCENE := "res://title.tscn"
const TILE := 16
const MAP_W := 192
const MAP_H := 192
const TREE_REGROW_SECONDS := 480.0  # two in-game days
const RESIN_CHANCE := 0.7            # chance that a snowy tree also gives resin
const REGROW_RETRY_SECONDS := 10.0  # when something is standing where a tree wants to grow
const BUSH_REGROW_SECONDS := 45.0
const OCEAN_COLOR := Color("215590")
const CAMPFIRE_SAFE_RADIUS := 64.0   # px (4 tiles): no enemy damage, slimes keep out
const PLAYER_LIGHT_RADIUS := 44.0
const ATTACK_DAMAGE := 1
const DIRS4: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

## Tile ids used by code. Properties (walkable, art, ...) are in data/tiles.json.
## Append new ones at the END so existing ids never change.
enum T { WATER, SAND, GRASS, FOREST, ROCK, BUSH, BUSH_PICKED, STONE_FLOOR, CAMPFIRE, SNOW, SNOW_FOREST, DESERT, CACTUS }

## Items that can be placed with Q, and the tile each one becomes.
const PLACE_TILE := {"campfire": T.CAMPFIRE}


## Outline drawn on the tile the player is facing.
class TargetMarker extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(-8, -8, 16, 16), Color(0, 0, 0, 0.55), false, 3.0)
		draw_rect(Rect2(-8, -8, 16, 16), Color(1, 1, 1, 0.95), false, 1.0)


@export var world_seed: int = 0

var ground := TileMapLayer.new()
var shore := TileMapLayer.new()
var player := Player.new()
var inventory: Inventory  # owned by GameState
var stats: SurvivalStats  # owned by GameState

var _grid := {}     # Vector2i -> T
var _base := {}     # the map as generated, to work out which tiles changed
var _depth := {}    # water Vector2i -> distance to land (1 = touching land)
var _chunks: ChunkRenderer
var _regrow := {}   # Vector2i -> seconds until a picked bush regrows
var _marker := TargetMarker.new()
var _hud: Hud
var _craft_menu: CraftMenu
var _pause_menu: PauseMenu
var _audio: GameAudio
var _animals: AnimalSpawner
var _fishing: Fishing
var _clock: DayNight
var _spawner: EnemySpawner
var _lights: CampfireLights
var _dead := false
var _won := false


func _ready() -> void:
	RenderingServer.set_default_clear_color(OCEAN_COLOR)
	y_sort_enabled = true  # sprites and the player sort by their y position
	var restoring: bool = GameState.pending_load
	if restoring:
		GameState.pending_load = false
		world_seed = GameState.world_seed
	else:
		GameState.new_run()
		if world_seed == 0:
			world_seed = randi()
		GameState.world_seed = world_seed
	inventory = GameState.inventory
	stats = GameState.stats
	_regrow = GameState.regrow
	ground.tile_set = TileArt.terrain_tileset()
	ground.z_index = -2
	shore.tile_set = TileArt.shore_tileset()
	shore.z_index = -1
	add_child(ground)
	add_child(shore)
	_grid = WorldGenerator.generate(world_seed, MAP_W, MAP_H)
	_base = _grid.duplicate()
	if restoring:
		_apply_saved_tiles()
	_compute_water_depth()
	_marker.z_index = 10
	add_child(_marker)
	player.position = _find_spawn()
	if restoring:
		player.facing = GameState.facing
		if is_walkable(GameState.player_position):
			player.position = GameState.player_position
	add_child(player)
	_chunks = ChunkRenderer.new(self)
	refresh_view()
	player.interacted.connect(_on_player_interacted)
	player.ate.connect(_on_player_ate)
	player.placed.connect(_on_player_placed)
	stats.died.connect(_on_died)
	_hud = Hud.new()
	add_child(_hud)
	_hud.setup(inventory, stats)
	# added before the craft menu, so Esc closes that menu first
	_pause_menu = PauseMenu.new()
	add_child(_pause_menu)
	_pause_menu.save_requested.connect(_on_save_requested)
	_pause_menu.quit_requested.connect(_on_quit_requested)
	_craft_menu = CraftMenu.new()
	add_child(_craft_menu)
	_craft_menu.setup(inventory)
	_craft_menu.toggled.connect(_on_craft_menu_toggled)
	_craft_menu.craft_requested.connect(_on_craft_requested)
	_lights = CampfireLights.new(self)
	# a small glow so the night is dark but playable
	player.add_child(_lights.make_light(PLAYER_LIGHT_RADIUS, 0.7, Color(1.0, 0.95, 0.85)))
	_clock = DayNight.new()
	add_child(_clock)
	if restoring:
		_clock.set_clock(GameState.day, GameState.time)
	_clock.night_started.connect(_on_night_started)
	_clock.dawn_started.connect(_on_dawn_started)
	_spawner = EnemySpawner.new()
	add_child(_spawner)
	_spawner.setup(self)
	_spawner.enemy_touched_player.connect(_on_enemy_touched)
	_spawner.enemy_slain.connect(func() -> void: GameState.slimes_slain += 1)
	_spawner.active = _clock.is_night()
	player.attacked.connect(_on_player_attacked)
	_audio = GameAudio.new()
	add_child(_audio)
	_audio.play_music("night" if _clock.is_night() else "day")
	tile_changed.connect(_lights.on_tile_changed)
	_animals = AnimalSpawner.new()
	add_child(_animals)
	_animals.setup(self)
	_animals.animal_killed.connect(_on_animal_killed)
	_fishing = Fishing.new()
	add_child(_fishing)
	_fishing.finished.connect(_on_fishing_finished)
	if restoring:
		_restore_campfires_and_slimes()
	if not restoring:
		_hud.toast("Goal: build a raft and sail away", 4.0)
	# gentle "lapping waves" pulse on the shoreline foam
	var tw := create_tween().set_loops()
	tw.tween_property(shore, "modulate:a", 0.6, 1.4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(shore, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE)


func _process(delta: float) -> void:
	if _is_over():
		return
	GameState.play_seconds += delta
	RenderingServer.set_default_clear_color(OCEAN_COLOR * _clock.color)  # the sea darkens too
	_hud.set_time(_clock.day, _clock.clock_text(), _clock.is_night())
	refresh_view()
	stats.tick(delta)
	_update_regrow(delta)
	if _fishing.active and (target_cell() != _fishing.cell or player.position.distance_to(_fishing.position) > 2.0):
		_fishing.cancel()
		_hud.toast("Stopped fishing")
	var cell := target_cell()
	_marker.visible = _grid.has(cell)
	_marker.position = ground.map_to_local(cell)


func _unhandled_input(event: InputEvent) -> void:
	if _is_over() and event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
	elif _is_over() and event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file(TITLE_SCENE)


func _compute_water_depth() -> void:
	var queue: Array[Vector2i] = []
	for cell in _grid.keys():
		if _grid[cell] != T.WATER:
			continue
		for d in DIRS4:
			if get_tile(cell + d) != T.WATER:
				_depth[cell] = 1
				queue.append(cell)
				break
	var i := 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		var dist: int = _depth[c]
		if dist >= 3:
			continue
		for d in DIRS4:
			var n: Vector2i = c + d
			if get_tile(n) == T.WATER and _grid.has(n) and not _depth.has(n):
				_depth[n] = dist + 1
				queue.append(n)


# --- Tile queries and changes -------------------------------------------------

func world_to_cell(world_pos: Vector2) -> Vector2i:
	return ground.local_to_map(ground.to_local(world_pos))


## The cell the player is currently facing.
func target_cell() -> Vector2i:
	return world_to_cell(player.global_position) + player.facing


## Draws the chunks around the player.
func refresh_view() -> void:
	_chunks.update_around(world_to_cell(player.position))


## Distance from a water cell to land (1 to 3), or 99 for open sea.
func water_depth(cell: Vector2i) -> int:
	return int(_depth.get(cell, 99))


## Tile type at a cell. Cells outside the map count as WATER.
func get_tile(cell: Vector2i) -> int:
	return int(_grid.get(cell, T.WATER))


## Changes a tile (data and visuals) and announces it. Ignores cells outside the map.
func set_tile(cell: Vector2i, type: int) -> void:
	if not _grid.has(cell):
		return
	var old := get_tile(cell)
	_grid[cell] = type
	if type == int(_base[cell]):
		GameState.changed_tiles.erase(cell)
	else:
		GameState.changed_tiles[cell] = type
	_chunks.refresh(cell)
	tile_changed.emit(cell, old, type)


## Only open ground can be walked on. Water, trees, cacti, rocks and bushes block.
func is_walkable(world_pos: Vector2) -> bool:
	return TileDefs.is_walkable(get_tile(world_to_cell(world_pos)))


# --- Interaction and survival -------------------------------------------------

func _on_player_interacted() -> void:
	if _is_over():
		return
	var cell := target_cell()
	match get_tile(cell):
		T.FOREST, T.SNOW_FOREST:
			_cut(cell)
			var wood := randi_range(2, 4) + ItemDefs.tool_bonus("chop", inventory)
			if get_tile(cell) == T.SNOW and randf() < RESIN_CHANCE:
				inventory.add("resin", 1)
				_gain("wood", wood, " +1 Resin")
			else:
				_gain("wood", wood)
		T.CACTUS:
			_cut(cell)
			var fiber := randi_range(1, 2)
			inventory.add("fiber", fiber)
			_gain("berries", randi_range(1, 2), " +%d Fiber" % fiber)  # cactus fruit and fibre
		T.WATER:
			if not ItemDefs.has_tool("fish", inventory):
				_hud.toast("Need a fishing rod (C to craft)")
			elif not _fishing.active:
				_fishing.start(cell, player.position)
				_hud.toast("Fishing... stand still")
		T.ROCK:
			if not ItemDefs.has_tool("mine", inventory):
				_hud.toast("Need a pickaxe (C to craft)")
				return
			set_tile(cell, T.STONE_FLOOR)
			_audio.play("mine")
			_gain("stone", randi_range(1, 3) + ItemDefs.tool_bonus("mine", inventory))
		T.BUSH:
			set_tile(cell, T.BUSH_PICKED)
			_regrow[cell] = BUSH_REGROW_SECONDS
			_gain("berries", randi_range(2, 4))


## Chops a tree or cactus and starts its regrow timer.
func _cut(cell: Vector2i) -> void:
	_regrow[cell] = TREE_REGROW_SECONDS
	set_tile(cell, TileDefs.cleared_to(get_tile(cell)))
	_audio.play("chop")


func _on_fishing_finished(caught: bool) -> void:
	if not caught:
		_hud.toast("It got away")
		return
	_audio.play("craft")
	_gain("fish", 1)


func _gain(item_id: String, amount: int, extra: String = "") -> void:
	inventory.add(item_id, amount)
	_hud.toast("+%d %s%s" % [amount, ItemDefs.display_name(item_id), extra])


func _on_animal_killed() -> void:
	GameState.rabbits_hunted += 1
	inventory.add("hide", 1)
	_gain("meat", 1, " +1 Hide")


func _on_player_ate() -> void:
	if _is_over() or stats.hunger >= SurvivalStats.MAX_HUNGER:
		return
	for id in ItemDefs.food_ids():
		if inventory.remove(id, 1):
			stats.eat(ItemDefs.food_value(id))
			_audio.play("eat")
			_hud.toast("Ate %s" % ItemDefs.display_name(id))
			return
	_hud.toast("Nothing to eat")


## Q: places the first placeable item you carry (a campfire) on the tile you face.
func _on_player_placed() -> void:
	if _is_over():
		return
	if inventory.count("raft") > 0 and get_tile(target_cell()) == T.WATER:
		_launch_raft(target_cell())
		return
	for id in ItemDefs.order():
		if PLACE_TILE.has(id) and inventory.count(id) > 0:
			var cell := target_cell()
			if not _can_place_on(cell):
				_hud.toast("Can't place that here")
				return
			inventory.remove(id, 1)
			set_tile(cell, int(PLACE_TILE[id]))
			_hud.toast("Placed %s" % ItemDefs.display_name(id))
			return
	_hud.toast("Face the sea to launch the raft" if inventory.count("raft") > 0 else "Nothing to place")


## Items can only be placed on open ground.
func _can_place_on(cell: Vector2i) -> bool:
	return TileDefs.is_walkable(get_tile(cell))


func _on_craft_menu_toggled(open: bool) -> void:
	player.locked = open


func _on_craft_requested(recipe: Dictionary) -> void:
	if _is_over():
		return
	if Crafting.craft(recipe, inventory):
		_audio.play("craft")
		if Crafting.output_id(recipe) == "raft":
			_hud.toast("Face the sea and press Q!", 4.0)
		else:
			_hud.toast("Crafted %s" % Crafting.display_name(recipe))
	elif Crafting.is_capped(recipe, inventory):
		_hud.toast("You already have a %s" % Crafting.display_name(recipe))
	else:
		_hud.toast("Not enough materials")


func _update_regrow(delta: float) -> void:
	for cell in _regrow.keys():
		_regrow[cell] -= delta
		if _regrow[cell] > 0.0:
			continue
		var original := int(_base.get(cell, T.WATER))  # what was generated here
		if get_tile(cell) == T.BUSH_PICKED:
			set_tile(cell, T.BUSH)
		elif TileDefs.cleared_to(original) == get_tile(cell):
			if _is_occupied(cell):
				_regrow[cell] = REGROW_RETRY_SECONDS
				continue
			set_tile(cell, original)
		_regrow.erase(cell)


## True if the player or a creature is on or right next to a cell.
func _is_occupied(cell: Vector2i) -> bool:
	var pos := ground.map_to_local(cell)
	if player.position.distance_to(pos) < TILE * 2:
		return true
	for slime in _spawner.enemies():
		if slime.position.distance_to(pos) < TILE:
			return true
	for rabbit in _animals.animals():
		if rabbit.position.distance_to(pos) < TILE:
			return true
	return false


## True if a point is within a campfire's safe radius.
func in_safe_zone(pos: Vector2) -> bool:
	return _lights.covers(pos)


func _on_night_started() -> void:
	_spawner.active = true
	_audio.play_music("night")
	_hud.toast("Night falls. Stay by a campfire!")


func _on_dawn_started() -> void:
	_spawner.active = false
	_spawner.despawn_all()
	_audio.play_music("day")
	_hud.toast("Day %d begins" % _clock.day)


func _on_enemy_touched(amount: float) -> void:
	if _is_over() or in_safe_zone(player.global_position):
		return
	player.flash_hurt()
	_audio.play("hurt")
	stats.damage(amount)


func _on_player_attacked() -> void:
	if _is_over():
		return
	_spawner.attack(player.global_position, player.facing, ATTACK_DAMAGE)
	_animals.attack(player.global_position, player.facing, ATTACK_DAMAGE)


func _on_died() -> void:
	_dead = true
	_clock.running = false
	_spawner.active = false
	_craft_menu.enabled = false
	_craft_menu.set_open(false)
	_pause_menu.enabled = false
	_fishing.cancel()
	_audio.play_music("")
	player.set_dead()
	_marker.visible = false
	_hud.show_death("YOU STARVED" if stats.hunger <= 0.0 else "YOU WERE SLAIN")


# --- Winning ------------------------------------------------------------------

func _is_over() -> bool:
	return _dead or _won


## True if this water connects to the edge of the map (so not an inland pond).
func _reaches_open_sea(start: Vector2i) -> bool:
	var queue: Array[Vector2i] = [start]
	var seen := {start: true}
	var i := 0
	while i < queue.size():
		var cell := queue[i]
		i += 1
		if cell.x <= 0 or cell.y <= 0 or cell.x >= MAP_W - 1 or cell.y >= MAP_H - 1:
			return true
		for d in DIRS4:
			var next: Vector2i = cell + d
			if not seen.has(next) and get_tile(next) == T.WATER:
				seen[next] = true
				queue.append(next)
	return false


func _launch_raft(cell: Vector2i) -> void:
	if not _reaches_open_sea(cell):
		_hud.toast("This water doesn't reach the sea")
		return
	inventory.remove("raft", 1)
	_won = true
	_clock.running = false
	_spawner.active = false
	_spawner.despawn_all()
	_fishing.cancel()
	_craft_menu.enabled = false
	_craft_menu.set_open(false)
	_pause_menu.enabled = false
	player.locked = true
	_marker.visible = false
	_audio.play("craft")
	var seconds := int(GameState.play_seconds)
	_hud.show_win("Days survived: %d\nTime: %d:%02d\nSlimes slain: %d\nRabbits hunted: %d" % [
		_clock.day, floori(seconds / 60.0), seconds % 60, GameState.slimes_slain, GameState.rabbits_hunted])


# --- Save and load ------------------------------------------------------------

## Copies the clock, player and slimes into GameState and writes the file.
func save_game() -> bool:
	if _is_over():
		return false
	GameState.day = _clock.day
	GameState.time = _clock.time
	GameState.player_position = player.position
	GameState.facing = player.facing
	var slimes: Array = []
	for e in _spawner.enemies():
		if not e.is_dying():
			slimes.append([e.position.x, e.position.y, e.hp])
	GameState.enemies = slimes
	return GameState.save_game()


func _on_save_requested() -> void:
	_pause_menu.show_status("Game saved" if save_game() else "Could not save!")


func _on_quit_requested() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(TITLE_SCENE)


## Puts the saved tiles over the freshly generated map (before anything is drawn).
func _apply_saved_tiles() -> void:
	for cell: Vector2i in GameState.changed_tiles:
		var type: int = GameState.changed_tiles[cell]
		if _grid.has(cell) and TileDefs.exists(type):
			_grid[cell] = type


func _restore_campfires_and_slimes() -> void:
	for cell: Vector2i in GameState.changed_tiles:
		if get_tile(cell) == T.CAMPFIRE:
			_lights.add(cell)
	for row in GameState.enemies:
		_spawner.restore(Vector2(row[0], row[1]), int(row[2]))


func _find_spawn() -> Vector2:
	var center := Vector2i(MAP_W / 2, MAP_H / 2)
	var best := center
	var best_d := INF
	for cell in _grid.keys():
		if _grid[cell] == T.GRASS:
			var d: float = Vector2(cell - center).length()
			if d < best_d:
				best_d = d
				best = cell
	return ground.map_to_local(best)