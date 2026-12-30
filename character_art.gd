class_name CharacterArt
extends RefCounted
## Puts a character together from parts: skin, face, hair, clothes and armour.
## A look is a Dictionary of choices ({"skin": "tan", "hair": "short", ...}); every choice
## is a name in data/characters.json, so a new hair style or colour needs no code.
## The pictures come from tools/draw_character.py.

const FOLDER := "res://assets/art/character/"
const DATA_PATH := "res://data/characters.json"
const POSES_PATH := "res://data/character_poses.json"
const CELL := 48                       # one pose in the finished sheet
const DIRS: Array[String] = ["down", "side", "up"]   # rows
const HEAD_CELL := Vector2i(21, 26)
const HEAD_AT := Vector2i(14, 6)       # where a head picture goes when the head hasn't moved
const CHEST_CELL := Vector2i(8, 9)
const SHIELD_CELL := 14
const INK := Color("1d1626")
const BELT: Array[Color] = [Color("4a2e18"), Color("5a3820"), Color("8a5a2c")]
const BLUSH := Color("ee6a62")
const LIPS := Color("8c2f38")
const AREAS: Array[String] = ["line", "skin", "shirt", "legs", "boots", "belt", "skirt"]   # as in the tool script
const FRONT := 128                     # an arm in front of the face
# the letters of character_parts.py, as drawn into the part sheets
const KEYS := {"000000": "line", "404040": 0, "808080": 1, "c0c0c0": 2, "ff0000": "accent",
	"0000ff": "iris", "000080": "pupil", "ffffff": "white", "00ff00": "skin", "008000": "shade",
	"ff00ff": "blush", "800000": "mouth"}

static var _data := {}
static var _poses := {}
static var _sheets := {}
# the body sheet as numbers: where each pixel is, its area with trousers, with a skirt, on the chest
static var _at := PackedInt32Array()
static var _trousers := PackedByteArray()
static var _skirt := PackedByteArray()
static var _chest := PackedByteArray()
static var _size := Vector2i.ZERO


## The characters you can choose between: [{"id", "name", "look"}].
static func people() -> Array:
	return _info()["people"]


static func look_of(id: String) -> Dictionary:
	for person: Dictionary in people():
		if person["id"] == id:
			return person["look"].duplicate()
	return people()[0]["look"].duplicate()


## A saved look with anything missing or unknown put back to the first character's.
static func repaired(look: Dictionary) -> Dictionary:
	var out := look_of("")
	for part: String in out:
		var value: Variant = look.get(part)
		if typeof(value) != TYPE_STRING:
			continue
		var known: bool
		match part:
			"face", "hair":
				known = value in poses()["heads"]
			"shirt":
				known = value in poses()["chests"]
			"legs":
				known = value in ["trousers", "skirt"]
			_:
				known = _info()["colors"][part].has(value)
		if known:
			out[part] = value
	if _info()["hats"].has(look.get("hat")):   # only people have these (people.gd)
		out["hat"] = look["hat"]
	if look.get("beard") is bool and look["beard"]:
		out["beard"] = true
	return out


## {"poses": name -> [first column, frames], "head"/"hand": row -> [x, y] per column}
static func poses() -> Dictionary:
	if _poses.is_empty():
		_poses = JSON.parse_string(FileAccess.get_file_as_string(POSES_PATH))
	return _poses


## Which row of tools.png's materials an item swings with, or -1 if it has no picture there.
static func material_of(item: String) -> int:
	return int(_info()["tools"].get(item, -1))


## Which row of shields.png a shield has.
static func shield_row(item: String) -> int:
	return int(_info()["worn"].get(item, {}).get("shield", 0))


## True if wearing this item changes how you look.
static func shows(item: String) -> bool:
	return _info()["worn"].has(item)


## Reads every picture, so that build() can run beside the game.
static func load_all() -> void:
	_read_body()
	poses()
	for name: String in ["heads", "chests", "shields"]:
		_sheet(name)


## The names of the colours for a part: "skin", "eyes" and so on.
static func colors(part: String) -> Array:
	return _info()["colors"][part].keys()


static func size() -> Vector2i:
	_read_body()
	return _size


## The whole sheet for a look and what is worn (slot -> item id).
static func build(look: Dictionary, equipment: Dictionary) -> Image:
	_read_body()
	var info := _info()
	var ramps := {"line": [INK, INK, INK], "belt": BELT}
	ramps["skin"] = _colors(info["colors"]["skin"][look["skin"]])
	ramps["shirt"] = _colors(info["colors"]["shirt_color"][look["shirt_color"]])
	ramps["legs"] = _colors(info["colors"]["legs_color"][look["legs_color"]])
	ramps["boots"] = _colors(info["colors"]["boots_color"][look["boots_color"]])
	ramps["skirt"] = ramps["legs"]
	var eyes := _colors(info["colors"]["eyes"][look["eyes"]])
	var accent := Color(String(info["colors"]["accent"][look["accent"]][0]))
	var hair := _colors(info["colors"]["hair_color"][look["hair_color"]])
	var chest: String = look["shirt"]
	var chest_accent := accent
	var paint := {"line": INK, "accent": accent, "pupil": eyes[0], "iris": eyes[1], "white": Color.WHITE,
		"skin": ramps["skin"][1], "shade": ramps["skin"][0],
		"blush": (ramps["skin"][1] as Color).lerp(BLUSH, 0.4), "mouth": (ramps["skin"][0] as Color).lerp(LIPS, 0.55)}
	var heads: Array = [[look["face"], hair, paint], [look["hair"], hair, paint]]
	if look.has("beard"):
		heads.append(["beard", hair, paint])
	if look.has("hat"):
		var hat: Dictionary = info["hats"][look["hat"]]
		var ribbon := paint.duplicate()
		ribbon["accent"] = Color(String(hat["accent"]))
		heads.append([hat["head"], _colors(hat["colors"]), ribbon])
	var shield := -1                       # row of shields.png
	for slot: String in equipment:
		var worn: Dictionary = info["worn"].get(equipment[slot], {})
		var trim := paint.duplicate()
		if worn.has("accent"):
			trim["accent"] = Color(String(worn["accent"]))
		if worn.has("shirt"):
			ramps["shirt"] = _colors(worn["shirt"])
			chest = worn["chest"]
			chest_accent = trim["accent"]
		if worn.has("boots"):
			ramps["boots"] = _colors(worn["boots"])
		if worn.has("head"):
			heads.append([worn["head"], _colors(worn["colors"]), trim])
		if worn.has("shield"):
			shield = int(worn["shield"])
	var out := Image.create(_size.x, _size.y, false, Image.FORMAT_RGBA8)
	for part: Array in heads:
		_add_head(out, part[0], 1, part[1], part[2])
	_add_shield(out, shield, true)
	var chest_paint := paint.duplicate()
	chest_paint["accent"] = chest_accent
	var layers := _paint_body(ramps, look["legs"] == "skirt", _chest_colors(chest, ramps["shirt"], chest_paint))
	var whole := Rect2i(Vector2i.ZERO, _size)
	out.blend_rect(layers[0], whole, Vector2i.ZERO)
	for part: Array in heads:
		_add_head(out, part[0], 0, part[1], part[2])
	out.blend_rect(layers[1], whole, Vector2i.ZERO)
	_add_shield(out, shield, false)
	return out


## The body, and the arms that go in front of the face.
static func _paint_body(ramps: Dictionary, skirt: bool, chest: PackedInt32Array) -> Array[Image]:
	var colors := PackedInt32Array()       # by area code
	colors.resize(FRONT)
	for i in AREAS.size():
		for shade in 3:
			colors[i * 4 + shade + 1] = (ramps[AREAS[i]][shade] as Color).to_abgr32()
	var codes := _skirt if skirt else _trousers
	var behind := PackedInt32Array()
	behind.resize(_size.x * _size.y)
	var front := behind.duplicate()
	var row_size := _size.x * CELL
	for i in _at.size():
		var code := codes[i]
		if code == 0:
			continue
		var at := _at[i]
		var color := colors[code & 127]
		var spot := _chest[i]
		if spot > 0:
			var special := chest[(at / row_size) * 72 + spot - 1]
			if special != 0:
				color = special
		if code >= FRONT:
			front[at] = color
		else:
			behind[at] = color
	return [Image.create_from_data(_size.x, _size.y, false, Image.FORMAT_RGBA8, behind.to_byte_array()),
		Image.create_from_data(_size.x, _size.y, false, Image.FORMAT_RGBA8, front.to_byte_array())]


## The shirt's collar, buttons and belt as one colour for each place on the chest (0 = none).
static func _chest_colors(style: String, ramp: Array[Color], paint: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(72 * 3)
	var row: int = poses()["chests"].find(style)
	for way in 3:
		var picture := _painted("chests", Rect2i(Vector2i(way, row) * CHEST_CELL, CHEST_CELL), ramp, paint)
		for spot in 72:
			var color := picture.get_pixel(spot % 8, spot / 8)
			if color.a > 0.5:
				out[way * 72 + spot] = color.to_abgr32()
	return out


static func _add_head(out: Image, style: String, layer: int, ramp: Array[Color], paint: Dictionary) -> void:
	var row: int = poses()["heads"].find(style) * 2 + layer
	var falling: int = poses()["poses"]["fall"][0]
	var pictures: Array[Image] = []
	for way in 3:
		pictures.append(_painted("heads", Rect2i(Vector2i(way, row) * HEAD_CELL, HEAD_CELL), ramp, paint))
	for way in 3:
		var places: Array = poses()["head"][DIRS[way]]
		for column in places.size():
			var at := HEAD_AT + Vector2i(int(places[column][0]), int(places[column][1]))
			_blend_in_cell(out, pictures[1 if column >= falling else way], at, column, way)


## The shield where the arm is in each pose: [middle x, y, view, 1 if behind the body].
static func _add_shield(out: Image, row: int, behind: bool) -> void:
	if row < 0:
		return
	for way in 3:
		var places: Array = poses()["shield"][DIRS[way]]
		for column in places.size():
			var at: Array = places[column]
			if at.is_empty() or (int(at[3]) == 1) != behind:
				continue
			var picture := _sheet("shields").get_region(Rect2i(int(at[2]) * SHIELD_CELL, row * SHIELD_CELL, SHIELD_CELL, SHIELD_CELL))
			_blend_in_cell(out, picture, Vector2i(int(at[0]), int(at[1])) + Vector2i.ONE * (CELL - SHIELD_CELL) / 2, column, way)


## Blends a picture into one pose, cut off at the edges of its cell.
static func _blend_in_cell(out: Image, picture: Image, at: Vector2i, column: int, way: int) -> void:
	var inside := Rect2i(at, picture.get_size()).intersection(Rect2i(0, 0, CELL, CELL))
	if inside.has_area():
		out.blend_rect(picture, Rect2i(inside.position - at, inside.size), Vector2i(column, way) * CELL + inside.position)


## A piece of a part sheet with its key colours turned into real ones.
static func _painted(sheet: String, cell: Rect2i, ramp: Array[Color], paint: Dictionary) -> Image:
	var picture := _sheet(sheet).get_region(cell)
	for y in cell.size.y:
		for x in cell.size.x:
			var color := picture.get_pixel(x, y)
			if color.a < 0.5:
				continue
			var key: Variant = KEYS.get(color.to_html(false), "line")
			picture.set_pixel(x, y, paint[key] if key is String else ramp[key])
	return picture


static func _colors(codes: Array) -> Array[Color]:
	var out: Array[Color] = []
	for code: String in codes:
		out.append(Color(code))
	return out


static func _info() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	return _data


static func _sheet(name: String) -> Image:
	if not _sheets.has(name):
		var image: Image = (load(FOLDER + name + ".png") as Texture2D).get_image()
		image.convert(Image.FORMAT_RGBA8)
		_sheets[name] = image
	return _sheets[name]


static func _read_body() -> void:
	if not _at.is_empty():
		return
	var image: Image = (load(FOLDER + "body.png") as Texture2D).get_image()
	image.convert(Image.FORMAT_RGBA8)
	_size = image.get_size()
	var bytes := image.get_data()
	for i in _size.x * _size.y:
		if bytes[i * 4 + 3] > 0:
			_at.append(i)
			_trousers.append(bytes[i * 4])
			_skirt.append(bytes[i * 4 + 1])
			_chest.append(bytes[i * 4 + 2])
