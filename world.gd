extends Node2D

signal tile_changed(cell: Vector2i, old_type: int, new_type: int)

const TILE := 16
const MAP_W := 128
const MAP_H := 128
const BUSH_CHANCE_PERCENT := 3
const BUSH_REGROW_SECONDS := 45.0
const OCEAN_COLOR := Color("215590")
const DIRS4: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

## Terrain/object types. Append new ones at the END so existing ids never change.
enum T { WATER, SAND, GRASS, FOREST, ROCK, BUSH, BUSH_PICKED, STONE_FLOOR, CAMPFIRE }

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
var inventory := Inventory.new()
var stats := SurvivalStats.new()

var _grid := {}     # Vector2i -> T
var _depth := {}    # water Vector2i -> distance to land (1 = touching land)
var _objects := {}  # Vector2i -> Sprite2D (trees, rocks, bushes)
var _regrow := {}   # Vector2i -> seconds until a picked bush regrows
var _marker := TargetMarker.new()
var _hud: Hud
var _craft_menu: CraftMenu
var _objects_tex: Texture2D
var _dead := false


func _ready() -> void:
	RenderingServer.set_default_clear_color(OCEAN_COLOR)
	y_sort_enabled = true  # sprites and the player sort by their y position
	if world_seed == 0:
		world_seed = randi()
	ground.tile_set = TileArt.terrain_tileset()
	ground.z_index = -2
	shore.tile_set = TileArt.shore_tileset()
	shore.z_index = -1
	add_child(ground)
	add_child(shore)
	_objects_tex = TileArt.objects_texture()
	_generate()
	_compute_water_depth()
	_render_all()
	_marker.z_index = 10
	add_child(_marker)
	add_child(player)
	player.position = _find_spawn()
	player.interacted.connect(_on_player_interacted)
	player.ate.connect(_on_player_ate)
	player.placed.connect(_on_player_placed)
	stats.died.connect(_on_died)
	_hud = Hud.new()
	add_child(_hud)
	_hud.setup(inventory, stats)
	_craft_menu = CraftMenu.new()
	add_child(_craft_menu)
	_craft_menu.setup(inventory)
	_craft_menu.toggled.connect(_on_craft_menu_toggled)
	_craft_menu.craft_requested.connect(_on_craft_requested)
	# gentle "lapping waves" pulse on the shoreline foam
	var tw := create_tween().set_loops()
	tw.tween_property(shore, "modulate:a", 0.6, 1.4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(shore, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE)


func _process(delta: float) -> void:
	if _dead:
		return
	stats.tick(delta)
	_update_regrow(delta)
	var cell := target_cell()
	_marker.visible = _grid.has(cell)
	_marker.position = ground.map_to_local(cell)


func _unhandled_input(event: InputEvent) -> void:
	if _dead and event.is_action_pressed("restart"):
		get_tree().reload_current_scene()


# --- Generation ---------------------------------------------------------------

func _generate() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = world_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.03
	noise.fractal_octaves = 4
	var center := Vector2(MAP_W / 2.0, MAP_H / 2.0)
	for x in MAP_W:
		for y in MAP_H:
			var d := Vector2(x, y).distance_to(center) / (MAP_W / 2.0)
			var h := noise.get_noise_2d(x, y) + 0.3 - d * d  # island falloff
			var t := T.ROCK
			if h < -0.15: t = T.WATER
			elif h < -0.05: t = T.SAND
			elif h < 0.3: t = T.GRASS
			elif h < 0.5: t = T.FOREST
			if t == T.GRASS and _cell_rand(Vector2i(x, y), 7) % 100 < BUSH_CHANCE_PERCENT:
				t = T.BUSH
			_grid[Vector2i(x, y)] = t


## Deterministic per-cell pseudo-random number (same seed + cell = same value).
func _cell_rand(cell: Vector2i, salt: int) -> int:
	var h: int = cell.x * 374761393 + cell.y * 668265263 + world_seed * 1274126177 + salt * 2246822519
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return absi(h)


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


# --- Rendering ----------------------------------------------------------------

func _render_all() -> void:
	for cell in _grid.keys():
		_render_cell(cell)
		if _grid[cell] == T.WATER:
			var mask := _shore_mask(cell)
			if mask > 0:
				shore.set_cell(cell, 0, Vector2i(mask & 15, mask >> 4))


func _render_cell(cell: Vector2i) -> void:
	var t := get_tile(cell)
	var r := _cell_rand(cell, 1)
	var coords := Vector2i.ZERO
	match t:
		T.WATER:
			coords = Vector2i(0, 0 if int(_depth.get(cell, 99)) <= 2 else 1)
		T.SAND:
			coords = Vector2i(r % 4, 2)
		T.FOREST:
			coords = Vector2i(r % 4, 4)
		T.ROCK, T.STONE_FLOOR, T.CAMPFIRE:
			coords = Vector2i(r % 4, 5)
		_:  # GRASS, BUSH, BUSH_PICKED
			var g := _cell_rand(cell, 2)
			if g % 100 < 10:
				coords = Vector2i(5 + (g >> 8) % 3, 3)  # flowers
			else:
				coords = Vector2i((g >> 8) % 5, 3)
	ground.set_cell(cell, 0, coords)
	_set_object(cell, t)


func _set_object(cell: Vector2i, t: int) -> void:
	if _objects.has(cell):
		var old: Sprite2D = _objects[cell]
		old.hide()
		old.queue_free()
		_objects.erase(cell)
	var r := _cell_rand(cell, 3)
	var col := 0
	var row := -1
	match t:
		T.FOREST:
			row = 0
			col = r % 4
		T.ROCK:
			row = 1
			col = r % 4
		T.BUSH:
			row = 2
			col = r % 2
		T.BUSH_PICKED:
			row = 2
			col = 2 + r % 2
		T.CAMPFIRE:
			row = 3
			col = r % 2
	if row < 0:
		return
	var s := Sprite2D.new()
	s.texture = _objects_tex
	s.region_enabled = true
	s.region_rect = Rect2(col * TILE, row * TILE, TILE, TILE)
	s.position = ground.map_to_local(cell) + Vector2(0, 6)  # y-sort point near the base
	s.offset = Vector2(0, -6)
	add_child(s)
	_objects[cell] = s


func _is_land(cell: Vector2i) -> bool:
	return _grid.has(cell) and _grid[cell] != T.WATER


## 8-bit mask of land around a water cell (bit layout matches tools/generate_art.py):
## bits 0-3 = land N, E, S, W; bits 4-7 = land only on the NE, SE, SW, NW diagonal.
func _shore_mask(cell: Vector2i) -> int:
	var n := _is_land(cell + Vector2i(0, -1))
	var e := _is_land(cell + Vector2i(1, 0))
	var s := _is_land(cell + Vector2i(0, 1))
	var w := _is_land(cell + Vector2i(-1, 0))
	var mask := 0
	if n: mask |= 1
	if e: mask |= 2
	if s: mask |= 4
	if w: mask |= 8
	if _is_land(cell + Vector2i(1, -1)) and not n and not e: mask |= 16
	if _is_land(cell + Vector2i(1, 1)) and not e and not s: mask |= 32
	if _is_land(cell + Vector2i(-1, 1)) and not s and not w: mask |= 64
	if _is_land(cell + Vector2i(-1, -1)) and not n and not w: mask |= 128
	return mask


# --- Tile queries and changes -------------------------------------------------

func world_to_cell(world_pos: Vector2) -> Vector2i:
	return ground.local_to_map(ground.to_local(world_pos))


## The cell the player is currently facing.
func target_cell() -> Vector2i:
	return world_to_cell(player.global_position) + player.facing


## Tile type at a cell. Cells outside the map count as WATER.
func get_tile(cell: Vector2i) -> int:
	return int(_grid.get(cell, T.WATER))


## Changes a tile (data and visuals) and announces it. Ignores cells outside the map.
func set_tile(cell: Vector2i, type: int) -> void:
	if not _grid.has(cell):
		return
	var old := get_tile(cell)
	_grid[cell] = type
	_render_cell(cell)
	tile_changed.emit(cell, old, type)


## Only sand, grass and stone floor can be walked on. Water, trees, rocks and bushes block.
func is_walkable(world_pos: Vector2) -> bool:
	match get_tile(world_to_cell(world_pos)):
		T.SAND, T.GRASS, T.STONE_FLOOR:
			return true
	return false


# --- Interaction and survival -------------------------------------------------

func _on_player_interacted() -> void:
	if _dead:
		return
	var cell := target_cell()
	match get_tile(cell):
		T.FOREST:
			set_tile(cell, T.GRASS)
			_gain("wood", randi_range(2, 4) + ItemDefs.tool_bonus("chop", inventory))
		T.ROCK:
			if not ItemDefs.has_tool("mine", inventory):
				_hud.toast("Need a pickaxe (C to craft)")
				return
			set_tile(cell, T.STONE_FLOOR)
			_gain("stone", randi_range(1, 3) + ItemDefs.tool_bonus("mine", inventory))
		T.BUSH:
			set_tile(cell, T.BUSH_PICKED)
			_regrow[cell] = BUSH_REGROW_SECONDS
			_gain("berries", randi_range(2, 4))


func _gain(item_id: String, amount: int) -> void:
	inventory.add(item_id, amount)
	_hud.toast("+%d %s" % [amount, ItemDefs.display_name(item_id)])


func _on_player_ate() -> void:
	if _dead or stats.hunger >= SurvivalStats.MAX_HUNGER:
		return
	for id in ItemDefs.food_ids():
		if inventory.remove(id, 1):
			stats.eat(ItemDefs.food_value(id))
			_hud.toast("Ate %s" % ItemDefs.display_name(id))
			return
	_hud.toast("Nothing to eat")


## Q: places the first placeable item you carry (a campfire) on the tile you face.
func _on_player_placed() -> void:
	if _dead:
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
	_hud.toast("Nothing to place")


## Items can only be placed on open ground.
func _can_place_on(cell: Vector2i) -> bool:
	match get_tile(cell):
		T.SAND, T.GRASS, T.STONE_FLOOR:
			return true
	return false


func _on_craft_menu_toggled(open: bool) -> void:
	player.locked = open


func _on_craft_requested(recipe: Dictionary) -> void:
	if _dead:
		return
	if Crafting.craft(recipe, inventory):
		_hud.toast("Crafted %s" % Crafting.display_name(recipe))
	elif Crafting.is_capped(recipe, inventory):
		_hud.toast("You already have a %s" % Crafting.display_name(recipe))
	else:
		_hud.toast("Not enough materials")


func _update_regrow(delta: float) -> void:
	for cell in _regrow.keys():
		_regrow[cell] -= delta
		if _regrow[cell] <= 0.0:
			_regrow.erase(cell)
			if get_tile(cell) == T.BUSH_PICKED:
				set_tile(cell, T.BUSH)


func _on_died() -> void:
	_dead = true
	_craft_menu.enabled = false
	_craft_menu.set_open(false)
	player.set_dead()
	_marker.visible = false
	_hud.show_death()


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
