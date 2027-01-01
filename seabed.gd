class_name Seabed
extends Node2D
## What lies on the bottom of clear water (3.1, D-146): weed, coral, shells and sunken ships, near
## the coast and on sandbanks further out. You take it from the raft or the shore. Everything comes
## from the seed; only what you took is saved. The things are in data/seabed.json, the pictures
## from tools/draw_seabed.py.

const PATH := "res://data/seabed.json"
const CLEAR := 2                 # tiles from land where you see the bottom well; one further is dim
const BANK := 0.30               # how high the bottom must be for a sandbank in deep water
const SAND := 0.44               # and for pale sand on it
const MEADOW := 0.12             # weed grows close together above this
const WARM := 0.05               # coral grows from this temperature on
const COLD := -0.2               # and only kelp below this one
const REGION := 44               # tiles: at most one sunken ship in each
const WRECK_CHANCE := 55         # percent
const WRECK_ROOM := Rect2i(-6, -5, 13, 10)   # open water around it
const WRECK_BODY := Rect2i(-2, -1, 5, 2)     # where you can reach into it
const WRECK_BANK := 6.5          # tiles: the sandbank it lies on
const HAULS := 3
const HOLD := 2                  # more in the hold, for divers (diving.gd)
const PICTURE := 32
const SHIP := Vector2i(96, 80)
const DIM := Color(0.62, 0.8, 1.0, 0.5)
const BUDGET_USEC := 2500        # per frame, for drawing new chunks
const NOWHERE := Vector2i(2147483647, 0)
const ROCKS := 0.34              # rocks stick out of the sea where this noise is higher
const ROCK_DEPTH := 4            # tiles from land
const ROCK_BODY := Vector2(15, 8)   # px, half of one
const ROCK_CELL := Vector2i(48, 56)

static var _defs := {}

var _world: Node2D
var _bank := FastNoiseLite.new()
var _meadow := FastNoiseLite.new()
var _reef := FastNoiseLite.new()
var _is_rock := {}    # cell -> bool
var _rocks := {}      # chunk -> Array of Sprite2D
var _time := 0.0
var _sand: TileMapLayer
var _things := TileMapLayer.new()
var _ships := {}      # chunk -> Array of Sprite2D
var _wrecks := {}     # region -> cell, or NOWHERE
var _salt := {}       # water cell -> true if it is part of the sea
var _waiting: Array[Vector2i] = []
var _again: Array[Vector2i] = []   # chunks whose things look different under water
var _for_divers := {}              # cells that look different again when you come up
var _splashes: Array[Array] = []   # [where, age]


static func defs() -> Dictionary:
	if _defs.is_empty():
		_defs = ItemDefs.load_json(PATH)["things"]
	return _defs


func _init(world: Node2D) -> void:
	_world = world
	for one: FastNoiseLite in [_bank, _meadow, _reef]:
		one.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		one.fractal_octaves = 2
	_bank.seed = world.world_seed + 31
	_bank.frequency = 0.045
	_meadow.seed = world.world_seed + 32
	_meadow.frequency = 0.07
	_reef.seed = world.world_seed + 33
	_reef.frequency = 0.028
	_sand = TileMapLayer.new()
	_sand.tile_set = TileArt.water_tileset("res://assets/art/shoal.png")
	_sand.position = ChunkRenderer.CORNER_OFFSET
	add_child(_sand)
	_things.tile_set = _things_tileset()
	add_child(_things)


## Two versions of every picture: near, and dim where the water gets deep.
static func _things_tileset() -> TileSet:
	var atlas := TileSetAtlasSource.new()
	atlas.texture = load("res://assets/art/seabed.png")
	atlas.texture_region_size = Vector2i(PICTURE, PICTURE)
	for row in atlas.texture.get_height() / PICTURE:
		var at := Vector2i(0, row)
		atlas.create_tile(at)
		atlas.set_tile_animation_frames_count(at, 4)
		atlas.set_tile_animation_mode(at, TileSetAtlasSource.TILE_ANIMATION_MODE_RANDOM_START_TIMES)
		for step in 4:
			atlas.set_tile_animation_frame_duration(at, step, 0.6)
		atlas.create_alternative_tile(at, 1)
		for version in 2:
			var data := atlas.get_tile_data(at, version)
			data.texture_origin = Vector2i(0, 5)
			data.modulate = DIM if version == 1 else Color.WHITE
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(16, 16)
	tiles.add_source(atlas, 0)
	return tiles


# --- What is where -------------------------------------------------------------------------

func _is_open_water(cell: Vector2i) -> bool:
	return Levels.of(cell) == 0 and _world.get_tile(cell) == _world.T.WATER


## The bottom comes up here, far from land: the water over it is light.
func is_bank(cell: Vector2i) -> bool:
	return Levels.of(cell) == 0 and _height(cell) > BANK


## How near the bottom is to the surface, away from the coast.
func _height(cell: Vector2i) -> float:
	var high := _bank.get_noise_2d(cell.x, cell.y)
	var ship := _wreck_near(cell)
	if ship != NOWHERE:
		high = maxf(high, 1.0 - Vector2(cell - ship).length() / WRECK_BANK * (1.0 - BANK))
	return high


## 0: too deep to see the bottom, 1: dim, 2: clear.
func clearness(cell: Vector2i) -> int:
	if not _is_open_water(cell):
		return 0
	var depth: int = _world.water_depth(cell)
	if depth <= CLEAR or is_bank(cell):
		return 2
	return 1 if depth == CLEAR + 1 else 0


## The kind of thing that belongs on a cell, "" for none, whether or not you took it.
func thing_at(cell: Vector2i) -> String:
	if clearness(cell) == 0 or wreck_at(cell) != NOWHERE:
		return ""
	var roll := _rand(cell, 41) % 1000
	var thick := _meadow.get_noise_2d(cell.x, cell.y)
	var salt := is_sea(cell)
	var warmth := _warmth(cell)
	var shallow: bool = _world.water_depth(cell) == 1
	if not salt:
		if thick > MEADOW - 0.1 and _stands_out(cell, 1):
			return "pond_weed"
		return "pebbles" if roll < 60 else "jar" if roll < 63 else ""
	if thick > MEADOW:
		if warmth > WARM and _bank.get_noise_2d(cell.y + 900, cell.x) > -0.1:   # a reef
			if _stands_out(cell, 2):
				return "clam" if roll < 45 else "rock" if roll < 230 else "seaweed" if shallow else "coral"
			return "starfish" if roll < 30 else ""
		if _stands_out(cell, 1):
			return "kelp" if not shallow and (warmth < COLD or _bank.get_noise_2d(cell.x, cell.y + 700) > 0.1) else "seaweed"
		return ""
	if not _stands_out(cell, 2):
		return ""
	for one: Array in [["shell", 130], ["starfish", 190], ["pebbles", 330], ["seaweed", 390], ["rock", 450], ["clam", 454], ["jar", 458], ["ripples", 860]]:
		if roll < one[1]:
			return "" if one[0] == "rock" and shallow else one[0]
	return ""


## The same, but nothing where you took it and it hasn't grown back.
func here(cell: Vector2i) -> String:
	if GameState.seabed.has(cell):
		return ""
	return below(cell) if GameState.diving and clearness(cell) == 0 else thing_at(cell)


## What lies where the water is too deep to see it from above: only divers find it.
func below(cell: Vector2i) -> String:
	if not _is_open_water(cell) or wreck_at(cell) != NOWHERE:
		return ""
	if rock_at(cell):
		return "rock"
	var roll := _rand(cell, 51) % 1000
	if not is_sea(cell):
		return "" if not _stands_out(cell, 2) else "vent" if roll < 20 else "jar" if roll < 32 else "pebbles" if roll < 140 else "pond_weed" if roll < 420 else ""
	var warm := _warmth(cell) > WARM
	if _meadow.get_noise_2d(cell.x, cell.y) > MEADOW:
		if not _stands_out(cell, 2 if warm else 1):
			return ""
		if warm:
			return "fan" if roll < 300 else "sponge" if roll < 430 else "coral" if roll < 760 else "rock"
		return "kelp" if roll < 780 else "rock" if roll < 840 else ""
	if not _stands_out(cell, 2):
		return ""
	for one: Array in [["chest", 6], ["clam", 26], ["vent", 44], ["sponge", 110], ["shell", 180], ["jar", 194], ["starfish", 230], ["rock", 330],
			["kelp", 380], ["pebbles", 480], ["ripples", 850]]:
		if roll < one[1]:
			return one[0]
	return ""


## A diver sees everything clearly, and nothing of what is up there hides it.
func go_under(on: bool, z: int) -> void:
	z_as_relative = not on
	z_index = z if on else 0
	_sand.visible = not on   # the floor has its own (diving.gd)
	_again.clear()
	if on:   # the nearest first: the rest is still in the dark
		_again.assign(_world._chunks.drawn().filter(func(chunk: Vector2i) -> bool: return Levels.of(chunk * ChunkRenderer.CHUNK) == 0))
		var here := Vector2(_world.world_to_cell(_world.player.position)) / ChunkRenderer.CHUNK - Vector2(0.5, 0.5)
		_again.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return here.distance_squared_to(a) < here.distance_squared_to(b))
	else:
		for cell: Vector2i in _for_divers:
			if _world._chunks.is_drawn(cell):
				_draw_thing(cell)
		_for_divers.clear()


func splash(at: Vector2) -> void:
	_splashes.append([at, 0.0])


## Of cells side by side (and above each other with 2) only one has a big thing on it.
func _stands_out(cell: Vector2i, ways: int) -> bool:
	var mine := _rand(cell, 43)
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].slice(0, ways * 2):
		if _rand(cell + step, 43) < mine:
			return false
	return true


func _rand(cell: Vector2i, salt: int) -> int:
	return WorldGenerator.cell_rand(_world.world_seed, cell, salt)


func _warmth(cell: Vector2i) -> float:
	return _world.map.generator.warmth(cell) if _world.map != null else 0.0


## Like get_tile(), but for land that isn't loaded it asks the generator instead of loading it.
func _is_water(cell: Vector2i) -> bool:
	if _world.map == null or _world.map.is_loaded(WorldMap.chunk_of(cell)):
		return _world.get_tile(cell) == _world.T.WATER
	return Levels.of(cell) == 0 and _world.map.generator.is_water(cell)


## Salt water: part of a big body of water. Remembered for all the cells it looked at.
func is_sea(cell: Vector2i) -> bool:
	if _salt.has(cell):
		return _salt[cell]
	var seen := {cell: true}
	var queue: Array[Vector2i] = [cell]
	var salt := false
	var i := 0
	while i < queue.size() and not salt:
		var at := queue[i]
		i += 1
		if _world.map == null and (at.x <= 0 or at.y <= 0 or at.x >= _world.MAP_W - 1 or at.y >= _world.MAP_H - 1):
			salt = true
		for step: Vector2i in _world.DIRS4:
			var next := at + step
			if seen.has(next) or not _is_water(next):
				continue
			if _salt.get(next, false):
				salt = true
				break
			seen[next] = true
			queue.append(next)
		if _world.map != null and queue.size() >= PlayerActions.SEA_SIZE:
			salt = true
	for at: Vector2i in seen:
		_salt[at] = salt
	return salt


# --- Rocks that stick out ---------------------------------------------------------------------

func rock_at(cell: Vector2i) -> bool:
	if _world.map == null or Levels.of(cell) != 0 or not _stands_out(cell, 2) or _rand(cell, 52) % 100 >= 45 \
			or (_reef.get_noise_2d(cell.x, cell.y) < ROCKS and not _world.beacons.has_rocks(cell)) or _world.beacons.is_free(cell):
		return false
	if not _is_rock.has(cell):
		_is_rock[cell] = _world.get_tile(cell) == _world.T.WATER and _world.water_depth(cell) >= ROCK_DEPTH and is_sea(cell) \
			and _wreck_near(cell + Vector2i(0, 4)) == NOWHERE
	return _is_rock[cell]


## Would you hit a rock with a point of your boat?
func is_rock(at: Vector2) -> bool:
	if _world.map == null or _world.level != 0:
		return false
	var cell: Vector2i = _world.world_to_cell(at)
	for y in range(-1, 2):
		for x in range(-1, 2):
			if rock_at(cell + Vector2i(x, y)):
				var away: Vector2 = (at - _world.cell_to_world(cell + Vector2i(x, y))).abs()
				if away.x < ROCK_BODY.x and away.y < ROCK_BODY.y:
					return true
	return false


## Does something stick out of the water here? A lighthouse stops you, but does no harm.
func blocks(at: Vector2) -> bool:
	return is_rock(at) or (_world.map != null and _world.level == 0 and _world.beacons.is_in(at))


func _draw_rocks(chunk: Vector2i) -> void:
	for cell in _cells(chunk):
		if not rock_at(cell):
			continue
		var rock := Sprite2D.new()
		rock.texture = load("res://assets/art/sea_rocks.png")
		rock.region_enabled = true
		rock.region_rect = Rect2(_rand(cell, 53) % 4 * ROCK_CELL.x, 0, ROCK_CELL.x, ROCK_CELL.y)
		rock.flip_h = _rand(cell, 54) % 2 == 0
		rock.offset = Vector2(0, -14)
		rock.position = _world.cell_to_world(cell)
		rock.visible = _world.sees(cell)
		_world.add_child(rock)
		_rocks[chunk] = _rocks.get(chunk, []) + [rock]


## The nearest field of rocks, for creative mode.
func nearest_rocks(from: Vector2i) -> Vector2i:
	for ring in range(2, 60):
		for i in ring * 6:
			var at := from + Vector2i((Vector2.from_angle(TAU * i / (ring * 6.0)) * ring * 8.0).round())
			if _world.map != null and _reef.get_noise_2d(at.x, at.y) > ROCKS + 0.1 and _world.map.generator.is_water(at) and _is_open_sea(at):
				for step in BuildTools.filled(Rect2i(-6, -6, 13, 13)):
					if rock_at(at + step):
						return at + step
	return NOWHERE


# --- Sunken ships ---------------------------------------------------------------------------

## The middle of the sunken ship in a region, or NOWHERE.
func wreck_in(region: Vector2i) -> Vector2i:
	if not _wrecks.has(region):
		_wrecks[region] = _find_wreck(region)
	return _wrecks[region]


func _find_wreck(region: Vector2i) -> Vector2i:
	if _world.map == null or _rand(region, 45) % 100 >= WRECK_CHANCE:
		return NOWHERE
	for i in 6:
		var room := REGION - 16   # never so close to the edge that two could meet
		var at := region * REGION + Vector2i(8 + _rand(region, 46 + i) % room, 8 + _rand(region, 56 + i) % room)
		if Levels.of(at) == 0 and _is_open_sea(at):
			return at
	return NOWHERE


## Asks the generator, which makes no chunks.
func _is_open_sea(at: Vector2i) -> bool:
	var generator: EndlessGenerator = _world.map.generator
	for x in range(WRECK_ROOM.position.x, WRECK_ROOM.end.x, 3):   # a quick look first
		for y in range(WRECK_ROOM.position.y, WRECK_ROOM.end.y, 3):
			if not generator.is_water(at + Vector2i(x, y)):
				return false
	return BuildTools.filled(WRECK_ROOM).all(func(step: Vector2i) -> bool: return generator.is_water(at + step))


func _wreck_near(cell: Vector2i) -> Vector2i:
	return wreck_in(Vector2i((Vector2(cell) / REGION).floor()))


## The ship you can reach into from this cell of water, or NOWHERE.
func wreck_at(cell: Vector2i) -> Vector2i:
	var at := _wreck_near(cell) if Levels.of(cell) == 0 else NOWHERE
	return at if at != NOWHERE and WRECK_BODY.has_point(cell - at) else NOWHERE


func hauls_left(ship: Vector2i) -> int:
	return HAULS + (HOLD if GameState.diving else 0) + int(GameState.seabed.get(ship, 0.0))   # what was taken is saved as less than nothing


# --- Taking things -----------------------------------------------------------------------------

## Something you can take from here.
func has(cell: Vector2i) -> bool:
	if not _is_open_water(cell):
		return false
	var ship := wreck_at(cell)
	if ship != NOWHERE:
		return hauls_left(ship) > 0
	var def: Dictionary = defs().get(here(cell), {})
	return def.has("gives") or def.has("table")


## The cell with something to take that you mean by pointing at `cell`: tall weed reaches up
## over the water behind it.
func meant(cell: Vector2i) -> Vector2i:
	if has(cell) or not has(cell + Vector2i.DOWN) or here(cell + Vector2i.DOWN) != "kelp":
		return cell
	return cell + Vector2i.DOWN


func name_of(cell: Vector2i) -> String:
	return "Sunken ship" if wreck_at(cell) != NOWHERE else String(defs().get(here(cell), {}).get("name", ""))


## Right click: takes what lies there. On the shore of a pond, drinking comes first, and with a
## rod in your hand you fish.
func use(cell: Vector2i) -> bool:
	if not _is_open_water(cell) or ItemDefs.tool_kind(_world.inventory.held()) == "fish":
		return false
	cell = meant(cell)
	if not has(cell):
		var ship := wreck_at(cell)
		if ship != NOWHERE and _world.player.boating:
			_world.hud.toast("Nothing left in this ship" if GameState.diving or hauls_left(ship) <= -HOLD else "The rest is too deep to reach. Dive for it", 2.0)
			return true
		return false
	if not _world.player.boating and not is_sea(cell) and _world.survival.use_water(cell):
		return true
	_take(cell)
	return true


func _take(cell: Vector2i) -> void:
	var at: Vector2 = _world.cell_to_world(cell)
	var ship := wreck_at(cell)
	var drops: Array = []
	if ship != NOWHERE:
		drops = DropTables.roll("sunken_hold" if GameState.diving and hauls_left(ship) <= HOLD else "sunken_ship")
		GameState.seabed[ship] = float(GameState.seabed.get(ship, 0.0)) - 1.0
		if hauls_left(ship) == 0:
			_world.hud.toast("That was the last of it")
	else:
		var def: Dictionary = defs()[here(cell)]
		drops = DropTables.roll(def["table"]) if def.has("table") else def["gives"]
		var days := float(def["days"])
		GameState.seabed[cell] = days * DayNight.DAY_SECONDS if days > 0.0 else -1.0   # -1: for good
		_draw_thing(cell)
	GameState.count("seabed")
	_world.effects.use("pick", "", at - _world.player.position)
	_world.audio.play("eat")
	splash(at)
	_world._gathering.give(drops, at, true)


## Things grow back.
func advance(seconds: float) -> void:
	for cell: Vector2i in GameState.seabed.keys():
		var left: float = GameState.seabed[cell]
		if left <= 0.0:
			continue
		if left > seconds:
			GameState.seabed[cell] = left - seconds
		else:
			GameState.seabed.erase(cell)
			if _world._chunks.is_drawn(cell):
				_draw_thing(cell)


# --- Drawing --------------------------------------------------------------------------------------

func draw_chunk(chunk: Vector2i) -> void:
	if Levels.of(chunk * ChunkRenderer.CHUNK) == 0:
		_waiting.append(chunk)


func erase_chunk(chunk: Vector2i) -> void:
	_waiting.erase(chunk)
	_again.erase(chunk)
	for cell in _cells(chunk):
		_things.erase_cell(cell)
		_sand.erase_cell(cell)
	for ship: Sprite2D in _ships.get(chunk, []):
		ship.queue_free()
	_ships.erase(chunk)
	for rock: Sprite2D in _rocks.get(chunk, []):
		rock.queue_free()
	_rocks.erase(chunk)


static func _cells(chunk: Vector2i) -> Array[Vector2i]:
	return BuildTools.filled(Rect2i(chunk * ChunkRenderer.CHUNK, Vector2i.ONE * ChunkRenderer.CHUNK))


## Draws all that waits, for when nobody should see it appear.
func finish() -> void:
	while not _waiting.is_empty():
		_draw_now(_waiting.pop_front())
	while not _again.is_empty():
		_draw_things(_again.pop_front())


func _process(delta: float) -> void:
	_time += delta
	for chunk: Vector2i in _rocks:
		for rock: Sprite2D in _rocks[chunk]:
			rock.region_rect.position.y = ROCK_CELL.y if fmod(_time + rock.position.x * 0.03, 1.6) > 0.8 else 0.0
			rock.visible = _world.sees(_world.cell_on(rock.position, 0))
	var until := Time.get_ticks_usec() + BUDGET_USEC
	while not _waiting.is_empty() and Time.get_ticks_usec() < until:
		_draw_now(_waiting.pop_front())
	while not _again.is_empty() and Time.get_ticks_usec() < until:
		_draw_things(_again.pop_front())
	if not _splashes.is_empty():
		for one in _splashes:
			one[1] += delta * 2.2
		_splashes = _splashes.filter(func(one: Array) -> bool: return one[1] < 1.0)
		queue_redraw()


## Rings on the water where you reached in.
func _draw() -> void:
	for one in _splashes:
		var wide := 4.0 + 9.0 * float(one[1])
		draw_set_transform(one[0], 0.0, Vector2(1.0, 0.6))
		draw_arc(Vector2.ZERO, wide, 0.0, TAU, 20, Color(0.9, 0.97, 1.0, 0.9 * (1.0 - one[1])), 1.5)
	draw_set_transform(Vector2.ZERO)


func _draw_now(chunk: Vector2i) -> void:
	for cell in _cells(chunk):
		if _world.get_tile(cell) == _world.T.WATER:
			_draw_thing(cell)
		_draw_sand(cell)
	_draw_ship(chunk)
	_draw_rocks(chunk)


func _draw_things(chunk: Vector2i) -> void:
	for cell in _cells(chunk):
		if _world.get_tile(cell) == _world.T.WATER:
			_draw_thing(cell)


func _draw_thing(cell: Vector2i) -> void:
	_things.erase_cell(cell)
	var kind := here(cell)
	if kind == "":
		return
	var rows: Array = defs()[kind]["rows"]
	var roll := _rand(cell, 47)
	var clear := clearness(cell)
	if GameState.diving and clear < 2:
		_for_divers[cell] = true
	var version := 1 if clear == 1 and not GameState.diving else 0
	if roll & 64:
		version |= TileSetAtlasSource.TRANSFORM_FLIP_H
	_things.set_cell(cell, 0, Vector2i(0, int(rows[roll % rows.size()])), version)


## Pale sand, on the same grid of corners as the rest of the ground.
func _draw_sand(at: Vector2i) -> void:
	var mask := 0
	for i in 4:
		var cell: Vector2i = at + ChunkRenderer.QUAD[i]
		if _is_open_water(cell) and _height(cell) > SAND:
			mask |= 1 << i
	if mask == 0:
		_sand.erase_cell(at)
	else:
		_sand.set_cell(at, 0, Vector2i(0, 1 + mask))


func _draw_ship(chunk: Vector2i) -> void:
	var middle := chunk * ChunkRenderer.CHUNK
	var seen := {}
	for corner: Vector2i in [Vector2i.ZERO, Vector2i(15, 0), Vector2i(0, 15), Vector2i(15, 15)]:
		seen[Vector2i((Vector2(middle + corner) / REGION).floor())] = true
	for region: Vector2i in seen:
		var at := wreck_in(region)
		if at == NOWHERE or WorldMap.chunk_of(at) != chunk:
			continue
		if not BuildTools.filled(WRECK_BODY).all(func(step: Vector2i) -> bool: return _is_open_water(at + step)):
			continue   # somebody built there
		var ship := Sprite2D.new()
		ship.texture = load("res://assets/art/sunken.png")
		ship.region_enabled = true
		ship.region_rect = Rect2(_rand(at, 48) % 3 * SHIP.x, 0, SHIP.x, SHIP.y)
		ship.flip_h = _rand(at, 49) % 2 == 0
		ship.offset = Vector2(0, -14)
		ship.position = _world.cell_to_world(at)
		add_child(ship)
		_ships[chunk] = _ships.get(chunk, []) + [ship]


## Water became land or land became water: what grows there changes.
func changed(cells: Array) -> void:
	_salt.clear()
	var near := {}
	for cell: Vector2i in cells:
		for step in BuildTools.filled(Rect2i(-3, -3, 7, 7)):
			near[cell + step] = true
	for cell: Vector2i in near:
		if Levels.of(cell) == 0 and _world._chunks.is_drawn(cell):
			_draw_thing(cell)
			_draw_sand(cell)


## Open sea too deep to see the bottom, for creative mode.
func nearest_deep(from: Vector2i) -> Vector2i:
	for ring in range(0, 45):
		for i in maxi(1, ring * 6):
			var at := from + Vector2i((Vector2.from_angle(TAU * i / (ring * 6.0)) * ring * 8.0).round() if ring > 0 else Vector2.ZERO)
			if _world.map != null and _world.map.generator.is_water(at) and not is_bank(at) and _is_open_sea(at):
				return at
	return NOWHERE


## The sunken ship or reef closest to a cell, for creative mode. NOWHERE if there is none near.
func nearest(kind: String, from: Vector2i) -> Vector2i:
	var best := NOWHERE
	var least := INF
	if kind == "sunken ship":
		var middle := Vector2i((Vector2(from) / REGION).floor())
		for step in BuildTools.filled(Rect2i(-8, -8, 17, 17)):
			var at := wreck_in(middle + step)
			var away := Vector2(at - from).length()
			if at != NOWHERE and away > 8.0 and away < least:
				best = at
				least = away
		return best
	for ring in range(1, 45):   # a coral reef
		for i in ring * 8:
			var at := from + Vector2i((Vector2.from_angle(TAU * i / (ring * 8)) * ring * 8.0).round())
			if _world.map != null and _world.map.generator.is_water(at) and _meadow.get_noise_2d(at.x, at.y) > MEADOW + 0.12 and _warmth(at) > WARM \
					and _bank.get_noise_2d(at.y + 900, at.x) > 0.0 and is_bank(at) and _is_open_sea(at):
				return at
	return best


static func to_rows() -> Array:
	return GameState.seabed.keys().map(func(cell: Vector2i) -> Array: return Levels.to_row(cell) + [snappedf(GameState.seabed[cell], 0.1)])


static func from_rows(rows: Array) -> Dictionary:
	var out := {}
	for row: Array in rows:
		out[Levels.from_row(row)] = float(row[3])
	return out
