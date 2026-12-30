class_name Blueprint
extends RefCounted
## A piece of the world to put down again (2.4, D-063). In a file it is JSON with the names
## of the tiles, never their ids, one list per slot, row by row. "" means: leave what is there.
## Your own are in user://blueprints/, the ready-made ones in data/blueprints.json.

const READY := "res://data/blueprints.json"
const CAVES := "res://data/cave_blueprints.json"   # places underground (cave_places.gd)
const SLOTS: Array[String] = ["ground", "cover", "object"]  # as in world_data.gd
const LARGEST := 64   # tiles per side
const NAME_MAX := 24
const VERSION := 1

static var folder := "user://blueprints"  # a variable so the tests can use their own

var title := ""
var size := Vector2i.ONE
var cells := {}       # Vector2i from the top left -> [ground, cover, object] ids, or NOTHING
## Only in those you copy with the hammer (plans.gd). Pasting in creative mode leaves them out.
var ways := {}        # Vector2i -> which way a piece was turned
var hung := {}        # Vector2i of a wall -> [item id, look]
var roof := ""
var roof_shape := 0


## Copies part of the world.
static func copy(world: Node2D, area: Rect2i) -> Blueprint:
	var made := Blueprint.new()
	made.size = area.size.clampi(1, LARGEST)
	for x in made.size.x:
		for y in made.size.y:
			var at := Vector2i(x, y)
			world.get_tile(area.position + at)  # loads the map there
			made.cells[at] = world.data.at(world.heights.real(area.position + at))
	return made


## A quarter turn to the right.
func turn() -> void:
	var turned := {}
	for at: Vector2i in cells:
		turned[Vector2i(size.y - 1 - at.y, at.x)] = cells[at]
	cells = turned
	size = Vector2i(size.y, size.x)


## Left becomes right.
func mirror() -> void:
	var mirrored := {}
	for at: Vector2i in cells:
		mirrored[Vector2i(size.x - 1 - at.x, at.y)] = cells[at]
	cells = mirrored


# --- Files --------------------------------------------------------------------

func to_dict() -> Dictionary:
	var level := {"level": 0}
	for slot in SLOTS.size():
		var names: Array[String] = []
		for y in size.y:
			for x in size.x:
				var type := int(cells.get(Vector2i(x, y), [-1, -1, -1])[slot])
				names.append("" if type == WorldData.NOTHING else String(TileDefs.get_def(type)["name"]))
		level[SLOTS[slot]] = names
	var out := {"version": VERSION, "name": title, "size": [size.x, size.y], "levels": [level]}
	if roof != "":
		out["roof"] = [roof, roof_shape]
	if not ways.is_empty():
		out["ways"] = ways.keys().map(func(at: Vector2i) -> Array: return [at.x, at.y, ways[at]])
	if not hung.is_empty():
		out["hung"] = hung.keys().map(func(at: Vector2i) -> Array: return [at.x, at.y] + hung[at])
	return out


## Roof, turned pieces and hangings. Rows of another kind are left out; plans.gd looks at what
## the names mean.
func _read_more(data: Dictionary) -> void:
	var is_number := func(value: Variant) -> bool: return typeof(value) in [TYPE_FLOAT, TYPE_INT]
	var rows := func(named: String, length: int) -> Array:
		var all: Variant = data.get(named, [])
		return [] if typeof(all) != TYPE_ARRAY else all.filter(func(row: Variant) -> bool:
			return typeof(row) == TYPE_ARRAY and row.size() == length and is_number.call(row[0]) and is_number.call(row[1]) \
				and is_number.call(row[-1]) and cells.has(Vector2i(int(row[0]), int(row[1]))))
	for row: Array in rows.call("ways", 3):
		ways[Vector2i(int(row[0]), int(row[1]))] = int(row[2])
	for row: Array in rows.call("hung", 4):
		if typeof(row[2]) == TYPE_STRING:
			hung[Vector2i(int(row[0]), int(row[1]))] = [row[2], int(row[3])]
	var top: Variant = data.get("roof")
	if typeof(top) == TYPE_ARRAY and top.size() == 2 and typeof(top[0]) == TYPE_STRING and is_number.call(top[1]):
		roof = top[0]
		roof_shape = int(top[1])


## Returns null for anything that isn't a blueprint. Tiles this version doesn't know are
## left out, and so are levels above the first until there are floors to put them on (2.6).
static func from_dict(data: Variant) -> Blueprint:
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("size")) != TYPE_ARRAY or data["size"].size() != 2 \
			or typeof(data.get("levels")) != TYPE_ARRAY or data["levels"].is_empty() or typeof(data["levels"][0]) != TYPE_DICTIONARY:
		return null
	for side: Variant in data["size"]:
		if typeof(side) != TYPE_FLOAT and typeof(side) != TYPE_INT:
			return null
	var made := Blueprint.new()
	made.title = String(str(data.get("name", ""))).left(NAME_MAX)
	made.size = Vector2i(int(data["size"][0]), int(data["size"][1]))
	if made.size != made.size.clampi(1, LARGEST):
		return null
	for y in made.size.y:
		for x in made.size.x:
			var place: Array = [WorldData.NOTHING, WorldData.NOTHING, WorldData.NOTHING]
			for slot in SLOTS.size():
				var names: Variant = data["levels"][0].get(SLOTS[slot], [])
				var i := y * made.size.x + x
				if typeof(names) != TYPE_ARRAY or i >= names.size() or not TileDefs.has_name(str(names[i])):
					continue
				var type := TileDefs.id_of(str(names[i]))
				if WorldData.slot_of(type) == slot:
					place[slot] = type
			made.cells[Vector2i(x, y)] = place
	made._read_more(data)
	return made


static func _path(named: String) -> String:
	return folder.path_join(named.to_lower().validate_filename() + ".json")


## Saves it under a name; one with the same name is replaced. False if that didn't work.
func save(named: String) -> bool:
	title = named.strip_edges().left(NAME_MAX)
	if title == "":
		return false
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(_path(title), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(to_dict()))
	return true


static func exists(named: String) -> bool:
	return FileAccess.file_exists(_path(named.strip_edges().left(NAME_MAX)))


static func remove(named: String) -> void:
	if exists(named):
		DirAccess.remove_absolute(_path(named))


## Your own, by name.
static func own() -> Array[Blueprint]:
	var found: Array[Blueprint] = []
	if not DirAccess.dir_exists_absolute(folder):
		return found
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() != "json":
			continue
		var json := JSON.new()  # a broken file is skipped without an error
		if json.parse(FileAccess.get_file_as_string(folder.path_join(file))) != OK:
			continue
		var made := from_dict(json.data)
		if made != null:
			made.title = file.get_basename() if _path(made.title).get_file() != file else made.title
			found.append(made)
	return found


## The ones that come with the game.
static func ready_made() -> Array[Blueprint]:
	var found: Array[Blueprint] = []
	for entry: Dictionary in ItemDefs.load_json(READY) + ItemDefs.load_json(CAVES):
		found.append(from_dict(entry))
	return found


## A small picture: one pixel per tile, in the colours of the map.
func picture() -> ImageTexture:
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for at: Vector2i in cells:
		var type := WorldData.top(cells[at])
		if type != WorldData.NOTHING:
			image.set_pixelv(at, Color(String(TileDefs.get_def(type)["map"])))
	return ImageTexture.create_from_image(image)
