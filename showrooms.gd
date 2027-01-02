class_name Showrooms
extends RefCounted
## Test rooms (2.4): one of everything, side by side, to check art and rules. They stand on
## a strip of land far north that nothing else uses, so they never touch what you built, and
## they are taken away again when you leave.

const ROOMS: Array[String] = ["Everything you carry", "Everything you build", "Ground and nature", "Creatures", "Art reference", "Houses of every kind"]
const LAND := Heights.FLAT   # landmarks.gd puts nothing here
## The set of every wood, stone and brick: what their tile names start and end with.
const SETS: Array[String] = ["", "BIRCH_", "PINE_", "PALM_", "MANGROVE_", "CHARRED_", "GRANITE_", "LIMESTONE_", "SANDSTONE_",
	"SLATE_", "BASALT_", "MARBLE_", "BRICK_", "WHITE_BRICK_", "BLUE_BRICK_", "THATCH_", "TIMBER_", "COBBLE_", "IRON_"]
const SET_PIECES := {"#": "WALL", "o": "WINDOW", "D": "DOOR", ".": "FLOOR", "I": "PILLAR", "+": "FENCE", "=": "GATE", "S": "STAIRCASE", "h": "HALFWALL"}
const HOUSE: Array[String] = ["##o##", "o..So", "#...#", "#oDo#", "+   +", "+I I+", "hh=++"]
const APART := 128                            # tiles between two rooms
const SIZE := Vector2i(60, 48)

# The reference scene (2.2). ground, tree, stump, animal
const STRIPS := [["GRASS", "FOREST", "STUMP", "boar"], ["DESERT", "CACTUS", "CACTUS_STUMP", "scorpion"], ["SNOW", "SNOW_FOREST", "SNOW_STUMP", "wolf"]]
const WIDE := 12          # tiles per ground
# tile -> places in each strip
const THINGS := {
	"ROCK": [Vector2i(4, -2)], "BUSH": [Vector2i(1, 1)],
	"STORAGE": [Vector2i(9, 2)], "FURNACE": [Vector2i(6, 2)], "BED": [Vector2i(10, -2)],
	"WALL": [Vector2i(7, -4), Vector2i(8, -4), Vector2i(9, -4), Vector2i(10, -4), Vector2i(7, -3),
		Vector2i(7, -2), Vector2i(7, -1), Vector2i(9, -1), Vector2i(10, -1)],
	"DOOR": [Vector2i(8, -1)],
	"FLOOR": [Vector2i(8, -3), Vector2i(9, -3), Vector2i(10, -3), Vector2i(8, -2), Vector2i(9, -2)],
}

var inside := false
var shown := {}        # what the open room holds: id or tile name -> true (for the test)

var _world: Node2D
var _room := 0
var _back := Vector2.ZERO
var _back_level := 0
var _exhibits: Array[Node] = []


func _init(world: Node2D) -> void:
	_world = world


static func middle_of(room: int) -> Vector2i:
	return LAND.position + Vector2i(64 + room * APART, 64)


## Builds a room and takes you there. False on an old island, which has no land to spare.
func visit(room: int) -> bool:
	if _world.map == null:
		_world.hud.toast("Test rooms need an endless world")
		return false
	if inside:
		_take_down()
	else:
		_back = _world.player.position
		_back_level = _world.level
	_room = room
	inside = true
	shown = {}
	_world.creative.apply()
	_world.creative.clear_enemies()
	var middle := middle_of(room)
	_world.change_together(func() -> void:
		for cell in _area():
			_world.set_place(cell, [_world.T.GRASS, WorldData.NOTHING, WorldData.NOTHING]))
	_world.creative.teleport(middle + Vector2i(0, SIZE.y / 2 - 4))
	_world.map.update(middle)
	_world.refresh_view()
	_world.change_together([_build_items, _build_buildings, _build_nature, _build_creatures, _build_look, _build_houses][room].bind(middle))
	_world.player.camera.reset_smoothing()
	return true


## Clears the room and brings you back to where you were.
func leave() -> void:
	if not inside:
		return
	_take_down()
	inside = false
	_world.creative.apply()
	_world.creative.away = Vector2.ZERO
	_world.level = _back_level
	_world.player.position = _back
	_world.refresh_view()
	_world.player.camera.reset_smoothing()


func _area() -> Array[Vector2i]:
	return BuildTools.filled(Rect2i(middle_of(_room) - SIZE / 2, SIZE))


func _take_down() -> void:
	for node in _exhibits:
		if is_instance_valid(node):
			node.queue_free()
	_exhibits.clear()
	_world.creative.clear_enemies()
	_world.roofs.clear(_area())
	_world.change_together(func() -> void:
		for cell in _area():
			var deck: Vector2i = _world.bridges.over(cell)
			if deck != Bridges.NONE:
				_world.set_tile(deck, _world.original_tile(deck))
			GameState.storage.erase(cell)
			GameState.laid.erase(cell)
			_world.set_place(cell, [_world.original_tile(cell), WorldData.NOTHING, WorldData.NOTHING]))


## The places of a room, row by row, `step` tiles apart.
func _spots(middle: Vector2i, step: Vector2i) -> Array[Vector2i]:
	var spots: Array[Vector2i] = []
	for y in range(-SIZE.y / 2 + 4, SIZE.y / 2 - 5, step.y):
		for x in range(-SIZE.x / 2 + 5, SIZE.x / 2 - 4, step.x):
			spots.append(middle + Vector2i(x, y))
	return spots


func _build_items(middle: Vector2i) -> void:
	var spots := _spots(middle, Vector2i(2, 2))
	for cell: Vector2i in spots.duplicate():   # and between them, once those are full
		spots.append(cell + Vector2i.ONE)
	for cell in _area():
		if Rect2i(middle - SIZE / 2 + Vector2i(3, 2), SIZE - Vector2i(6, 6)).has_point(cell):
			_world.set_tile(cell, _world.T.STONE_FLOOR)
	for i in ItemDefs.order().size():
		var id := ItemDefs.order()[i]
		var item := Sprite2D.new()
		item.texture = Icons.texture(id)
		item.offset = Vector2(0, -6)
		item.position = _world.cell_to_world(spots[i])
		item.add_child(ContactShadow.new(12, 1.0))
		_show(item)
		shown[id] = true


func _build_buildings(middle: Vector2i) -> void:
	var spots := _spots(middle, Vector2i(5, 4))
	var next := 0
	var sets := _spots(middle, Vector2i(4, 3)).slice(-72)   # a row for each wood, below the rest
	for tile in TileDefs.names():
		var type := TileDefs.id_of(tile)
		var def := TileDefs.get_def(type)
		if not def.get("built", false) or is_of_set(tile):
			continue
		if def.has("furniture"):
			var place := TileDefs.id_of(tile) - TileDefs.id_of("TABLE")
			_world.set_tile(sets[place / 10 * 12 + place % 10], type)
			shown[tile] = true
			continue
		var at := spots[next]
		next += 1
		if WorldData.slot_of(type) == WorldData.COVER:
			for x in 3:
				_world.set_tile(at + Vector2i(x, 0), type)
				_world.set_tile(at + Vector2i(x, 1), type)
		_world.set_tile(at + Vector2i(1, 0), type)
		shown[tile] = true


## True for the walls, windows, doors and so on that stand in the room of houses.
static func is_of_set(tile: String) -> bool:
	return SET_PIECES.values().any(func(piece: String) -> bool: return tile.ends_with(piece) and tile.trim_suffix(piece) in SETS)


## A small house with a yard in every wood, stone and brick. Brick has no floor: it gets paving.
func _build_houses(middle: Vector2i) -> void:
	var spots := _spots(middle, Vector2i(10, 8))
	for i in SETS.size():
		for y in HOUSE.size():
			for x in HOUSE[y].length():
				if not SET_PIECES.has(HOUSE[y][x]):
					continue
				var tile: String = SETS[i] + SET_PIECES[HOUSE[y][x]]
				if not TileDefs.names().has(tile):
					tile = SETS[i].trim_suffix("_") + "S"
				_world.set_tile(spots[i] + Vector2i(x, y), TileDefs.id_of(tile))
				shown[tile] = true
		for y in 4:   # the house, not its yard; every shape in turn
			for x in 5:
				GameState.roofs[spots[i] + Vector2i(x, y)] = [Roofs.of_row(i), i % Roofs.SHAPE_NAMES.size(), HOUSE[y][x] == "."]
	_world.roofs.changed()


func _build_nature(middle: Vector2i) -> void:
	var spots := _spots(middle, Vector2i(4, 3))
	var next := 0
	for tile in TileDefs.names():
		var type := TileDefs.id_of(tile)
		var def := TileDefs.get_def(type)
		if def.get("built", false):
			continue
		var at := spots[next]
		next += 1
		if def.has("bridge"):   # over a strip of water
			var across := Vector2i(Bridges.way_of(type).y, Bridges.way_of(type).x)
			for i in range(-1, 2):
				_world.set_tile(at + Vector2i.ONE + across * i, _world.T.WATER)
			_world.set_tile(Levels.on(at + Vector2i.ONE, 1), type)
			shown[tile] = true
			continue
		var bare := type if def["walkable"] and not def.has("overlay") and not def.has("dig") else WorldData._bare(type)
		if type == _world.T.WATER or def.get("rock", false):
			bare = type
		for x in 3:
			for y in 3:
				_world.set_tile(at + Vector2i(x, y), bare)
		_world.set_tile(at + Vector2i.ONE, type)
		shown[tile] = true


func _build_creatures(middle: Vector2i) -> void:
	var lake := Rect2i(middle + Vector2i(-24, -14), Vector2i(48, 11))
	for cell in BuildTools.filled(lake):
		_world.set_tile(cell, _world.T.WATER)
	var x := 0
	for def: Dictionary in WaterLife.defs():
		_keep(_world.water_life.spawn_at(lake.position + Vector2i(6 + x * 10, 5), def["id"]), def["id"])
		x += 1
	var spots: Array[Vector2i] = []
	for y in [0, 3, 6, 10, 13, 16, 19, 22, 25, -18]:   # the last one north of the lake
		for i in 15:
			spots.append(middle + Vector2i(-27 + i * 4 - int(i == 14), y))
	var next := 0
	for kind: String in Families.ids():
		_keep(_world.spawner.spawn_kind(spots[next], kind), kind)
		next += 1
	for kind: String in ["raider", "raid_chief"]:
		_keep(_world.spawner.add_raider(spots[next], kind == "raid_chief"), kind)
		next += 1
	for def: Dictionary in ItemDefs.load_json(AnimalSpawner.PATH):
		_keep(_world.animals.spawn_at(spots[next], def["id"]), def["id"])
		next += 1
	for one: Dictionary in Homes.people()["people"]:
		_keep(_world.people.spawn_at(spots[next], one["id"]), one["id"])
		next += 1
	for kind: String in Wayfarers.KINDS:
		var spot: Vector2i = lake.position + Vector2i(11, 2) if kind == "fishing boat" else spots[next]
		_keep(_world.wayfarers.show_at(kind, spot), kind)
		next += int(kind != "fishing boat")
	for def: Dictionary in SmallLife.kinds():
		var small := Critter.new(_world, def)
		small.position = _world.cell_to_world(spots[next])
		_show(small)
		small.live(0.0)
		shown[def["id"]] = true
		next += 1
	next += 1
	for def: Dictionary in ItemDefs.load_json(BossManager.PATH):
		var boss := Boss.new()  # only to look at: the real one comes one at a time
		boss.setup(_world, def)
		boss.position = _world.cell_to_world(spots[next])
		_show(boss)
		boss.set_physics_process(false)
		shown[def["id"]] = true
		next += 2


func _build_look(middle: Vector2i) -> void:
	build_reference(_world, middle)
	for i in STRIPS.size():
		_keep(_world.spawner.spawn_at(strip_cell(middle, i, Vector2i(2, 3))), "slime")
	for animal: Creature in _world.animals.animals():
		_world.creative.set_mood(animal, "still")


func _keep(one: Creature, id: String) -> void:
	if one != null:
		_world.creative.set_mood(one, "still")
		shown[id] = true


func _show(node: Node2D) -> void:
	_world.add_child(node)
	_exhibits.append(node)


# --- The art reference, also for tests/scenes/look.tscn -------------------------

static func strip_cell(home: Vector2i, strip: int, at: Vector2i) -> Vector2i:
	return home + Vector2i((strip - 1) * WIDE - WIDE / 2, 0) + at


static func build_reference(world: Node2D, home: Vector2i) -> void:
	for i in STRIPS.size():
		var strip: Array = STRIPS[i]
		for x in WIDE:
			for y in range(-7, 9):
				world.set_tile(strip_cell(home, i, Vector2i(x, y)), TileDefs.id_of(strip[0]))
		world.set_tile(strip_cell(home, i, Vector2i(2, -3)), TileDefs.id_of(strip[1]))
		world.set_tile(strip_cell(home, i, Vector2i(4, 1)), TileDefs.id_of(strip[2]))
		for tile: String in THINGS:
			for at: Vector2i in THINGS[tile]:
				world.set_tile(strip_cell(home, i, at), TileDefs.id_of(tile))
		var animal: Node = world.animals.spawn_at(strip_cell(home, i, Vector2i(9, 4)), strip[3])
		if animal != null:
			animal.set_physics_process(false)
