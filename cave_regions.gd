class_name CaveRegions
extends RefCounted
## The kinds of cave (2.7, D-117), and the regions of the Deeps (D-118), which follow their own
## map (deep_generator.gd), like those of the Core (D-165, core_generator.gd). For the caves, what lies above decides (cave_kinds.gd). This is their
## look, light and colours on the map; what grows and lies there is up to the generators.
## Rock and floor of every region have the same outline. A shader picks the region for each
## pixel from a small map with one pixel per tile, and lets the line between two run ragged.

const NAMES: Array[String] = ["Granite caves", "Root caves", "Ice caves", "Sandstone halls", "Fungus bogs", "Sea caves"]
const DEEP_NAMES: Array[String] = ["Glowcap forest", "Crystal fields", "Sunless sea", "Buried city"]
const CORE_NAMES: Array[String] = ["Magma fields", "Obsidian halls", "Silent foundry"]
const DUNGEON_NAMES: Array[String] = ["Forgotten crypt", "Drowned temple", "Clockwork vault"]
const LEVELS := [NAMES, DEEP_NAMES, CORE_NAMES, DUNGEON_NAMES]   # of level -1, -2, -3 and -4
const WEIGHT: Array[int] = [6, 11, 6, 6, 14, 4]   # forest and swamp lie in small pieces between sea and rock
## On the map: floor and rock.
const MAP := [["2c2438", "5a4f6a"], ["3a281c", "6e5238"], ["3c6890", "9cc8e4"], ["7a5430", "c8965a"], ["28341e", "5c7040"], ["2c4a50", "6c9494"]]
const DEEP_MAP := [["2e2446", "7a68a0"], ["464183", "a3a4da"], ["3e4c5a", "7e9aa2"], ["4e464f", "b0a496"]]
const CORE_MAP := [["4a3436", "a06e5c"], ["2e264a", "5a4d8c"], ["3e3e46", "8a8688"]]
const DUNGEON_MAP := [["3a3644", "857c84"], ["1e4650", "5a9a90"], ["4a4038", "a8845c"]]
const MAPS := [MAP, DEEP_MAP, CORE_MAP, DUNGEON_MAP]
## The light that is there without any lamp, all about as strong.
const LIGHT: Array[String] = ["858099", "998274", "7690b4", "a88a72", "7c9474", "6e92a0"]
const DEEP_LIGHT: Array[String] = ["628a9c", "7872b4", "5c7c9e", "8c7a7e"]
const CORE_LIGHT: Array[String] = ["9c6e62", "7468a6", "8c7c72"]
const DUNGEON_LIGHT: Array[String] = ["6c6a8e", "5a8496", "8c7868"]
const LIGHTS := [LIGHT, DEEP_LIGHT, CORE_LIGHT, DUNGEON_LIGHT]
## Rock and floor, and the row of ground.png that the floor belongs to.
const SHEETS := [["pack/region_rock", "region_floor", TileArt.CAVE], ["pack/deep_region_rock", "deep_region_floor", TileArt.DEEP], ["pack/core_region_rock", "core_region_floor", TileArt.CORE],
	["pack/dungeon_region_rock", "dungeon_region_floor", TileArt.DUNGEON]]
const SIZE := 256      # tiles across before the map starts again: more than is ever drawn

const PICK := """shader_type canvas_item;
uniform sampler2D regions : filter_nearest, repeat_enable;
uniform sampler2D kinds : filter_nearest;
uniform float count = 5.0;
uniform bool on = true;
uniform bool loose = false;      // floor: the two kinds mix where they meet
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	COLOR = texture(TEXTURE, UV);
	vec2 at = floor(world) + 0.5;
	vec2 stray = vec2(sin(at.y * 0.41 + 2.0 * sin(at.x * 0.17)), sin(at.x * 0.37 + 2.0 * sin(at.y * 0.23))) * 5.0;
	if (loose) {
		vec2 grain = fract(sin(vec2(dot(mod(floor(at * 0.5), 512.0), vec2(12.9898, 78.233)), dot(mod(floor(at * 0.5), 512.0), vec2(39.346, 11.135)))) * 4375.85);
		stray += (grain - 0.5) * 14.0;
	}
	int kind = int(texture(regions, (at + stray) / 4096.0).r * 255.0 + 0.5);
	if (on && kind > 0) {
		vec2 from = UV;
		%s
		COLOR = texture(kinds, vec2(from.x, (from.y + float(kind - 1)) / count));
	}
}
"""

var rock_paint := ShaderMaterial.new()
var floor_paint := ShaderMaterial.new()

var _world: Node2D
var _image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_R8)
var _picture: ImageTexture
var _changed := false
var _on := true
var _level: int


func _init(world: Node2D, level: int = Levels.CAVES) -> void:
	_world = world
	_level = level
	_picture = ImageTexture.create_from_image(_image)
	var sheets: Array = SHEETS[-level - 1]
	_dress(rock_paint, load("res://assets/art/%s.png" % sheets[0]), "")
	_dress(floor_paint, load("res://assets/art/%s.png" % sheets[1]), "from.y = from.y * %d.0 - %d.0;" % [TileArt.TERRAINS, int(sheets[2]) - 1])   # one row of ground.png
	floor_paint.set_shader_parameter("loose", true)


func _dress(paint: ShaderMaterial, kinds: Texture2D, change: String) -> void:
	paint.shader = Shader.new()
	paint.shader.code = PICK % change
	paint.set_shader_parameter("regions", _picture)
	paint.set_shader_parameter("kinds", kinds)
	paint.set_shader_parameter("count", float(names().size() - 1))


func names() -> Array[String]:
	return LEVELS[-_level - 1]


## Floor and rock on the map.
func map_colours(cell: Vector2i) -> Array:
	return MAPS[-_level - 1][at(cell)]


## Which row of region_decor.png lies about here, -1 for that of plain caves.
func decor_row(cell: Vector2i) -> int:
	return at(cell) - 1 + first_row(_level)


## How many regions there are on the levels above one.
static func first_row(level: int) -> int:
	var rows := 0
	for i in -level - 1:
		rows += (LEVELS[i] as Array).size()
	return rows


## The level that a region of this name is on ("Glowcap forest"), or 0.
static func level_of(name: String) -> int:
	for i in LEVELS.size():
		if name in LEVELS[i]:
			return -i - 1
	return 0


## The place in NAMES (or DEEP_NAMES) of a name in small letters, -1 if there is none.
static func kind_named(name: String, among: Array[String] = NAMES) -> int:
	return among.find(name.left(1).to_upper() + name.substr(1))


## The region of a cell of this level: a place in names().
func at(cell: Vector2i) -> int:
	var generator: EndlessGenerator = _world.map.generator
	match _level:
		Levels.DEEPS: return generator.deep_region(Levels.on(cell, _level))
		Levels.CORE: return generator.core_region(Levels.on(cell, _level))
		Levels.DUNGEONS: return generator.dungeons().region_at(cell)
	return generator.cave_kind(cell)


## The light down here (D-120).
func light(cell: Vector2i) -> Color:
	return Color(String(LIGHTS[-_level - 1][at(cell)]))


## A cell of the caves is drawn: puts its region on the map of the shader.
func note(cell: Vector2i) -> void:
	_image.set_pixel(cell.x & (SIZE - 1), Levels.flat(cell).y & (SIZE - 1), Color8(at(cell), 0, 0))
	_changed = true


## Call once a frame: sends the map on if something changed.
func update() -> void:
	if (_world.level == _level) != _on:   # cave floor laid anywhere else is plain
		_on = not _on
		floor_paint.set_shader_parameter("on", _on)
	if _changed:
		_changed = false
		_picture.update(_image)
