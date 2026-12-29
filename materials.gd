class_name Materials
extends RefCounted
## Kinds of wood and stone (2.3). Oak is the item "wood" and granite the item "stone", so
## older saves and recipes keep working; the other kinds are items in those groups.
## A tree's kind follows its picture ("kinds" in data/tiles.json), a rock's the land it is in.

const PATCH := 12          # tiles: rock keeps its kind over patches about this big
const LOOK := 8            # how far to look for land with a climate
const STONES := {"grassland": "limestone_chunk", "beach": "limestone_chunk", "desert": "sandstone_chunk",
	"snow": "slate_chunk", "swamp": "basalt_chunk", "": "basalt_chunk"}  # anywhere else: granite

## The order of the rows in stones.png.
const ROCKS: Array[String] = ["stone", "limestone_chunk", "sandstone_chunk", "slate_chunk", "basalt_chunk", "marble_chunk"]
const COARSE := 4          # the land is looked up once for this many tiles each way


static var _colours := {}    # item -> the colours of its chips
static var _lands := {}      # coarse cell -> climate
static var _known := {}      # cell -> stone
static var _known_seed := 0


## The drops of a tree or rock with the kinds filled in.
static func sort_drops(drops: Array, world: Node2D, cell: Vector2i, look: int) -> Array:
	var kind := kind_of(drops, world, cell, look)
	return drops.map(func(drop: Dictionary) -> Dictionary:
		if not drop.has("kinds") and drop["item"] != "stone":
			return drop
		var sorted := drop.duplicate()
		sorted["item"] = kind
		return sorted)


## The wood of a tree or the stone of a rock, "" for anything else. How hard it is and which
## pickaxe it needs is "hard" and "tier" of that item in data/items.json.
static func kind_of(drops: Array, world: Node2D, cell: Vector2i, look: int) -> String:
	for drop: Dictionary in drops:
		if drop.has("kinds"):
			return drop["kinds"][look % drop["kinds"].size()]
		if drop["item"] == "stone":
			return stone_at(world, cell)
	return ""


## Which stone the rock is made of here. Remembered, as aiming asks for it every frame.
static func stone_at(world: Node2D, cell: Vector2i) -> String:
	if _known_seed != world.world_seed or _known.size() > 4000:
		_known.clear()
		_lands.clear()
		_known_seed = world.world_seed
	if not _known.has(cell):
		_known[cell] = _find_stone(world, cell)
	return _known[cell]


static func _find_stone(world: Node2D, cell: Vector2i) -> String:
	var above := Levels.flat(cell)
	var under := Levels.is_cave(cell)
	var patch := Vector2i(floori(cell.x / float(PATCH)), floori(cell.y / float(PATCH)))
	var roll := WorldGenerator.cell_rand(world.world_seed, patch, 31) % 100
	if roll < (10 if under else 6):
		return "marble_chunk"   # rare, and worth looking for
	if Levels.is_deep(cell):
		return "slate_chunk" if roll < 35 else "basalt_chunk"
	if under and roll < 25:
		return "basalt_chunk"
	var coarse := Vector2i(floori(above.x / float(COARSE)), floori(above.y / float(COARSE)))
	if not _lands.has(coarse):
		_lands[coarse] = _land(world, coarse * COARSE + Vector2i.ONE * (COARSE / 2))
	return STONES.get(_lands[coarse], "stone")


## The three middle shades of a wood or stone item, for what flies off when you hit it.
static func colours(item: String) -> Array[Color]:
	if _colours.is_empty():
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/materials.json"))
		for family: Dictionary in data["families"]:
			for material: String in family["materials"]:
				var some: Array[Color] = []
				for i in [2, 3, 4]:
					some.append(Color(String(family["materials"][material][i])))
				_colours[material] = some
	var name := ItemDefs.material(item)
	return _colours[name if _colours.has(name) else "oak"]


## The climate of the nearest land that has one of its own: rocks stand on bare stone.
static func _land(world: Node2D, cell: Vector2i) -> String:
	for reach in LOOK + 1:
		for step: Vector2i in ([Vector2i.ZERO] if reach == 0 else [Vector2i(reach, 0), Vector2i(-reach, 0),
				Vector2i(0, reach), Vector2i(0, -reach)]):
			var type: int = world.map.generator.tile_at(cell + step) if world.map != null else world.original_tile(cell + step)
			var biome: String = TileDefs.get_def(type).get("biome", "")
			if biome != "mountains" and biome != "":
				return biome
	return "mountains"
