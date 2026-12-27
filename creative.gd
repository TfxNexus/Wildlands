class_name Creative
extends Node
## Creative mode: the cheats behind the B panel (creative_menu.gd), for testing and building.
## Does nothing unless GameState.creative is on.

const FAST := 4.0              # times walking speed
const DAWN := 0.30
const NOON := 0.50
const NIGHT := 0.80
const SEARCH_STEP := 6         # tiles between samples when looking for a biome
const SEARCH_REACH := 2400     # tiles
const SITE_RINGS := 8          # areas searched around you for a landmark

var god := true
var costless := true           # crafting and placing cost nothing
var fast := false
var noclip := false
var frozen := false            # the clock stands still
var elite := false             # the Spawn tab makes elites
var brush := ""                # tile name painted with the mouse, "" = off

var _world: Node2D
var _painting := 0             # 1 paints, -1 restores


func _init(world: Node2D) -> void:
	_world = world


func _ready() -> void:
	apply()


func enabled() -> bool:
	return GameState.creative


func set_enabled(on: bool) -> void:
	if on and GameState.hardcore:
		return
	GameState.creative = on
	if not on:
		brush = ""
		_painting = 0
		if not _world.can_move_to(_world.player.position):
			_move_near(_world.world_to_cell(_world.player.position))
	apply()


## Pushes the switches into the game. Everything is off outside creative mode.
func apply() -> void:
	var on := enabled()
	_world.stats.invincible = on and god
	Crafting.costless = on and costless
	_world.player.noclip = on and noclip
	_world.player.cheat_speed = FAST if on and fast else 1.0
	_world.clock.running = not (on and frozen)


# --- Items and creatures ------------------------------------------------------

## Puts a few things on the ground just ahead, to try out picking up.
func drop_loot() -> void:
	var at: Vector2 = _world.player.position + Vector2(_world.player.facing) * 40.0
	for id: String in ["wood", "stone", "berries"]:
		_world.drops.spawn(id, 5, 0, at, false, _world.player.position)
		at += Vector2(0, 10)


func give(id: String, amount: int = 1) -> void:
	var cap := ItemDefs.max_stack(id)
	if cap > 0:
		amount = mini(amount, cap - _world.inventory.count(id))
	_world.inventory.add(id, amount)


func give_all() -> void:
	for id in ItemDefs.order():
		give(id, 99)


## "slime" or an id from data/creatures.json, a few tiles from the player, or one from
## data/water_creatures.json on the nearest water deep enough for it.
func spawn(kind: String) -> bool:
	if _world.water_life.has_kind(kind):
		if _world.water_life.spawn_near(kind) != null:
			return true
		_world.hud.toast("No water deep enough nearby")
		return false
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	for reach in range(3, 9):
		for x in range(-reach, reach + 1):
			for y in [-reach, reach]:
				var cell := here + Vector2i(x, y)
				var made: Node = _world.spawner.spawn_at(cell, elite) if kind == "slime" \
					else _world.animals.spawn_at(cell, kind, elite)
				if made != null:
					return true
	_world.hud.toast("No open ground here")
	return false


func clear_enemies() -> void:
	_world.spawner.despawn_all()
	_world.bosses.dismiss()
	for animal: Node in _world.animals.animals():
		animal.queue_free()
	_world.water_life.clear()


# --- Time ---------------------------------------------------------------------

func set_time(time: float) -> void:
	var clock: DayNight = _world.clock
	clock.set_clock(clock.day, time)
	_world.spawner.active = clock.is_night()
	if not clock.is_night():
		_world.spawner.despawn_all()
	_world.audio.play_music("night" if clock.is_night() else "day")


func next_day() -> void:
	_world.clock.set_clock(_world.clock.day + 1, _world.clock.time)


# --- Travel -------------------------------------------------------------------

## Moves to the nearest open spot at or around a cell.
func teleport(cell: Vector2i) -> void:
	_world.fishing.cancel()
	GameState.boating = false
	_world.player.set_boating(false)
	_move_near(cell)


func _move_near(cell: Vector2i) -> void:
	for reach in range(0, 60):
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				if maxi(absi(x), absi(y)) != reach:
					continue
				var at := cell + Vector2i(x, y)
				if _world.in_bounds(at) and _world.is_walkable(_world.ground.map_to_local(at)):
					_world.player.position = _world.ground.map_to_local(at)
					return
	_world.hud.toast("Nowhere to stand there")


func go_home() -> void:
	teleport(_world.world_to_cell(_world._find_spawn()))


## The nearest walkable tile of a biome. Returns false if none was found.
func find_biome(biome: String) -> bool:
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	# start a little way out, so pressing again from inside a biome still moves you
	for ring in range(8, SEARCH_REACH / SEARCH_STEP):
		var points := ring * 6
		for i in points:
			var cell := here + Vector2i((Vector2.from_angle(TAU * i / points) * ring * SEARCH_STEP).round())
			if not _world.in_bounds(cell):
				continue
			var type: int = _world.map.generator.tile_at(cell) if _world.map != null else _world.get_tile(cell)
			var def := TileDefs.get_def(type)
			if def.get("biome", "") == biome and def["walkable"]:
				teleport(cell)
				return true
	_world.hud.toast("No %s found" % biome)
	return false


## The nearest ruin, wreck or cave.
func find_site(type: String) -> bool:
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	for ring in range(0, SITE_RINGS + 1):
		if _world.map != null:  # decide the areas of this ring so their sites exist
			var center := WorldMap.chunk_of(here)
			for x in range(-ring, ring + 1):
				for y in range(-ring, ring + 1):
					if maxi(absi(x), absi(y)) == ring:
						_world.landmarks.plan_region(center + Vector2i(x, y) * Landmarks.REGION)
		var best := Vector2i.ZERO
		var best_d := INF
		for site: Dictionary in _world.landmarks.sites:
			var d := Vector2(site["cell"] - here).length()
			if site["type"] == type and d > 6.0 and d < best_d:
				best = site["cell"]
				best_d = d
		var far_enough := _world.map != null and ring < SITE_RINGS \
			and best_d > ring * Landmarks.REGION * WorldMap.CHUNK
		if best_d < INF and not far_enough:
			teleport(best + Vector2i(0, 2))
			return true
	_world.hud.toast("No %s found" % type)
	return false


func reveal_map(radius: int = 90) -> void:
	_world.minimap.reveal_area(_world.world_to_cell(_world.player.position), radius)


# --- Painting tiles -----------------------------------------------------------

## Puts the brush tile on a cell.
func paint(cell: Vector2i) -> void:
	if brush == "" or not _world.in_bounds(cell):
		return
	var type := TileDefs.id_of(brush)
	var under_player: bool = cell == _world.world_to_cell(_world.player.position)
	if _world.get_tile(cell) == type or (under_player and not TileDefs.is_walkable(type)):
		return
	GameState.storage.erase(cell)
	GameState.under.erase(cell)
	if brush in ["WALL", "DOOR", "FLOOR", "BED", "STORAGE", "CAMPFIRE", "LEANTO", "FURNACE", "TORCH", "ANVIL"]:
		GameState.under[cell] = [_world.get_tile(cell)]  # so breaking it leaves this
	_change(cell, type)


## Puts back whatever the world had there to begin with.
func restore(cell: Vector2i) -> void:
	if not _world.in_bounds(cell):
		return
	var type: int = _world.original_tile(cell)
	if _world.get_tile(cell) == type:
		return
	GameState.storage.erase(cell)
	GameState.under.erase(cell)
	_change(cell, type)


func _change(cell: Vector2i, type: int) -> void:
	if _world.map != null:  # water shading around the cell has to be measured again
		for x in range(-3, 4):
			for y in range(-3, 4):
				_world._depth.erase(cell + Vector2i(x, y))
	_world.set_tile(cell, type)


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not enabled() or brush == "" or _world.is_over() or _world.minimap.full_open:
		return
	if click.button_index == MOUSE_BUTTON_LEFT:
		_painting = 1 if click.pressed else 0
	elif click.button_index == MOUSE_BUTTON_RIGHT:
		_painting = -1 if click.pressed else 0


func _process(_delta: float) -> void:
	var held := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if not held:
		_painting = 0
	if _painting == 0 or brush == "":
		return
	var cell: Vector2i = _world.world_to_cell(_world.get_global_mouse_position())
	if _painting == 1:
		paint(cell)
	else:
		restore(cell)
