class_name GroundBlend
extends RefCounted
## Lets the colours of two kinds of ground run into each other where they meet (D-092). It
## keeps a small picture with one colour per tile, the average of the ground there. The shader
## moves every pixel of the ground by the difference between that colour and the average of
## the land around it, so grass keeps its blades and sand its grains, but the line goes.

const SIZE := 256          # tiles across before the picture starts again: more than is ever drawn
const LAST_WILD := 8       # terrains that blend; soils you lay, clay or ice keep their edge
const PLAIN := Rect2i(16 * 16, 0, 64, 16)  # the plain pictures in ground.png, for terrain 1

const CODE := """shader_type canvas_item;
#include "res://season.gdshaderinc"
uniform sampler2D land : filter_linear, repeat_enable;
uniform vec3 own;
uniform bool lowest = false;     // sand: its edges are coasts and stay as drawn
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	COLOR = texture(TEXTURE, UV);
	vec2 at = (floor(world) + 0.5) / 16.0;
	vec4 sum = vec4(0.0);
	for (int i = 0; i < 16; i++) {   // a disc of about three tiles, denser in the middle
		float far = sqrt((float(i) + 0.5) / 16.0);
		float turn = float(i) * 2.399963;
		sum += texture(land, (at + vec2(cos(turn), sin(turn)) * far * 3.1) / 256.0) * (1.15 - far);
	}
	if (sum.a > 0.01) {              // the colours are stored times their alpha
		vec3 grain = COLOR.rgb - own;
		if (!lowest) {               // the dark rim drawn along the edge goes
			float open = 1.0;
			for (int i = 0; i < 4; i++) {
				vec2 way = i == 0 ? vec2(1, 0) : i == 1 ? vec2(-1, 0) : i == 2 ? vec2(0, 1) : vec2(0, -1);
				open = min(open, min(texture(TEXTURE, UV + way * TEXTURE_PIXEL_SIZE).a, texture(TEXTURE, UV + way * 2.0 * TEXTURE_PIXEL_SIZE).a));
			}
			if (open < 0.5) {
				grain *= 0.12;
			}
		}
		COLOR.rgb = clamp(sum.rgb / sum.a + grain, 0.0, 1.0);
	}
	COLOR.rgb = season_ground(COLOR.rgb, world);
}
"""

var _image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
var picture: ImageTexture
var _means: Array[Color] = []   # of each terrain, 0 for water
var _shader := Shader.new()
var _changed := false


func _init() -> void:
	_shader.code = CODE
	picture = ImageTexture.create_from_image(_image)
	var art: Image = (load("res://assets/art/ground.png") as Texture2D).get_image()
	_means.append(Color(0, 0, 0, 0))
	for terrain in range(1, TileArt.TERRAINS + 1):
		_means.append(_mean(art, Rect2i(PLAIN.position + Vector2i(0, (terrain - 1) * 16), PLAIN.size)))


static func _mean(art: Image, part: Rect2i) -> Color:
	var sum := Vector3.ZERO
	for x in range(part.position.x, part.end.x):
		for y in range(part.position.y, part.end.y):
			var one := art.get_pixel(x, y)
			sum += Vector3(one.r, one.g, one.b)
	sum /= part.get_area()
	return Color(sum.x, sum.y, sum.z)


static func _blends(terrain: int) -> bool:
	return terrain > 0 and terrain <= LAST_WILD or terrain == TileArt.BLACK


## The material for the layer of one terrain, or null if it doesn't blend.
func material_for(terrain: int) -> ShaderMaterial:
	if not _blends(terrain):
		return null
	var paint := ShaderMaterial.new()
	paint.shader = _shader
	paint.set_shader_parameter("land", picture)
	paint.set_shader_parameter("own", Vector3(_means[terrain].r, _means[terrain].g, _means[terrain].b))
	paint.set_shader_parameter("lowest", terrain in [TileArt.ORDER[0], TileArt.BLACK])
	return paint


func note(cell: Vector2i, terrain: int) -> void:
	var colour := _means[terrain] if _blends(terrain) else Color(0, 0, 0, 0)
	_image.set_pixel(cell.x & (SIZE - 1), cell.y & (SIZE - 1), colour)
	_changed = true


## Call once a frame: sends the picture on if something changed.
func update() -> void:
	if _changed:
		_changed = false
		picture.update(_image)
