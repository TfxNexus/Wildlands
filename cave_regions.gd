class_name CaveRegions
extends RefCounted
## The kinds of cave (2.7, D-117), and the regions of the Deeps (D-118), which follow their own
## map (deep_generator.gd). For the caves, what lies above decides (cave_kinds.gd). This is their
## look, light and colours on the map; what grows and lies there is up to the generators.
## Rock and floor of every region have the same outline. A shader picks the region for each
## pixel from a small map with one pixel per tile, and lets the line between two run ragged.

const NAMES: Array[String] = ["Granite caves", "Root caves", "Ice caves", "Sandstone halls", "Fungus bogs", "Sea caves"]
const DEEP_NAMES: Array[String] = ["Glowcap forest", "Crystal fields", "Sunless sea", "Buried city"]
const WEIGHT: Array[int] = [6, 11, 6, 6, 14, 4]   # forest and swamp lie in small pieces between sea and rock
## On the map: floor and rock.
const MAP := [["2c2438", "5a4f6a"], ["3a281c", "6e5238"], ["3c6890", "9cc8e4"], ["7a5430", "c8965a"], ["28341e", "5c7040"], ["2c4a50", "6c9494"]]
const DEEP_MAP := [["2e2446", "7a68a0"], ["464183", "a3a4da"], ["3e4c5a", "7e9aa2"], ["4e464f", "b0a496"]]
## The light that is there without any lamp, all about as strong.
const LIGHT: Array[String] = ["858099", "998274", "7690b4", "a88a72", "7c9474", "6e92a0"]
const DEEP_LIGHT: Array[String] = ["628a9c", "7872b4", "5c7c9e", "8c7a7e"]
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
	var deep := level == Levels.DEEPS
	_dress(rock_paint, load("res://assets/art/pack/deep_region_rock.png" if deep else "res://assets/art/pack/region_rock.png"), "")
	_dress(floor_paint, load("res://assets/art/deep_region_floor.png" if deep else "res://assets/art/region_floor.png"),
		"from.y = from.y * %d.0 - %d.0;" % [TileArt.TERRAINS, (TileArt.DEEP if deep else TileArt.CAVE) - 1])   # one row of ground.png
	floor_paint.set_shader_parameter("loose", true)


func _dress(paint: ShaderMaterial, kinds: Texture2D, change: String) -> void:
	paint.shader = Shader.new()
	paint.shader.code = PICK % change
	paint.set_shader_parameter("regions", _picture)
	paint.set_shader_parameter("kinds", kinds)
	paint.set_shader_parameter("count", float(names().size() - 1))


func names() -> Array[String]:
	return DEEP_NAMES if _level == Levels.DEEPS else NAMES


## Floor and rock on the map.
func map_colours(cell: Vector2i) -> Array:
	return (DEEP_MAP if _level == Levels.DEEPS else MAP)[at(cell)]


## Which row of region_decor.png lies about here, -1 for that of plain caves.
func decor_row(cell: Vector2i) -> int:
	return at(cell) + (NAMES.size() - 1 if _level == Levels.DEEPS else -1)


## The place in NAMES (or DEEP_NAMES) of a name in small letters, -1 if there is none.
static func kind_named(name: String, among: Array[String] = NAMES) -> int:
	return among.find(name.left(1).to_upper() + name.substr(1))


## The region of a cell of this level: a place in names().
func at(cell: Vector2i) -> int:
	var generator: EndlessGenerator = _world.map.generator
	return generator.deep_region(Levels.on(cell, _level)) if _level == Levels.DEEPS else generator.cave_kind(cell)


## The light down here (D-120).
func light(cell: Vector2i) -> Color:
	return Color(String((DEEP_LIGHT if _level == Levels.DEEPS else LIGHT)[at(cell)]))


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
