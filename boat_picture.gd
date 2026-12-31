class_name BoatPicture
extends RefCounted
## The pictures of a boat (tools/draw_boats.py), cut from its sheet: foam and hull behind who
## steers, the near side in front of them, and the sail, which goes in front when the bow points
## towards you. It is thin around who stands behind it. Used on board (boat.gd) and for boats
## that lie somewhere (boats.gd).

const FOAM := 0
const HULL := 1
const FRONT := 2
const PLATED := 2               # rows further down: with copper plates
const SAIL := 5
const ROLLED := 6
const COLUMNS := {Vector2i(1, 0): 0, Vector2i(1, 1): 1, Vector2i(0, 1): 2, Vector2i(1, -1): 3, Vector2i(0, -1): 4}
const LAMP_FRAME := Color("4a3a30")
const LAMP_LIT := Color("ffd870")
const HOLE := "shader_type canvas_item;
uniform vec2 hole = vec2(0.0);
uniform float open = 0.0;
varying vec2 at;
void vertex() { at = VERTEX; }
void fragment() { COLOR.a *= 1.0 - open * 0.72 * (1.0 - smoothstep(9.0, 21.0, length((at - hole) * vec2(1.0, 0.8)))); }"

static var _shader: Shader

var def := {}
var behind := Node2D.new()
var front := Node2D.new()       # give it a place after who steers
var way := Vector2i(1, 0)
var sail_up := false
var plated := false
var lamp := false

var _kind := ""
var _foam := Sprite2D.new()
var _hull := Sprite2D.new()
var _near := Sprite2D.new()
var _sail := Sprite2D.new()
var _light := Node2D.new()


func _init() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = HOLE
	_sail.material = ShaderMaterial.new()
	(_sail.material as ShaderMaterial).shader = _shader
	behind.add_child(_foam)
	behind.add_child(_hull)
	behind.add_child(_sail)
	front.add_child(_near)
	_light.draw.connect(func() -> void:
		_light.draw_rect(Rect2(-2, -3, 4, 6), LAMP_FRAME)
		_light.draw_rect(Rect2(-1, -2, 2, 3), LAMP_LIT)
		_light.draw_rect(Rect2(-1, -4, 2, 1), LAMP_FRAME))
	front.add_child(_light)


## "" for none.
func dress(kind: String, parts: Array) -> void:
	_kind = kind
	behind.visible = kind != ""
	front.visible = kind != ""
	if kind == "":
		return
	def = BoatDefs.def(kind)
	plated = "plates" in parts
	lamp = "lamp" in parts
	var texture: Texture2D = load("res://assets/art/boat_%s.png" % kind)
	var cell := int(def["cell"])
	for one: Sprite2D in [_foam, _hull, _near, _sail]:
		one.texture = texture
		one.region_enabled = true
		one.offset = Vector2(0, int(def["seat"]) - cell / 2.0)


## From the middle of the boat, along it and up, as you see it.
func spot(along: float, up: float) -> Vector2:
	var to := Vector2(way).normalized()
	return Vector2(to.x * along, to.y * along * 0.7 - up).round()


func place(bob: float, steered: bool) -> void:
	if _kind == "":
		return
	var cell := int(def["cell"])
	var column: int = COLUMNS[Vector2i(absi(way.x), way.y)]
	var more := PLATED if plated else 0
	for pair: Array in [[_foam, FOAM], [_hull, HULL + more], [_near, FRONT + more], [_sail, SAIL if sail_up else ROLLED]]:
		var one: Sprite2D = pair[0]
		one.region_rect = Rect2(column * cell, int(pair[1]) * cell, cell, cell)
		one.flip_h = way.x < 0
		one.position = Vector2(0, 0.0 if one == _foam else bob)
	var over := way.y > 0
	if over != (_sail.get_parent() == front):
		_sail.reparent(front if over else behind, false)
	var cut := _sail.material as ShaderMaterial
	cut.set_shader_parameter("open", 1.0 if over and steered else 0.0)
	cut.set_shader_parameter("hole", spot(def["stand"][0], def["stand"][1]) + Vector2(0, -12))
	_light.visible = lamp
	_light.position = spot(def["lamp"][0], def["lamp"][1]) + Vector2(0, bob)
