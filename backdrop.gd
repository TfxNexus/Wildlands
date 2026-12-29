class_name Backdrop
extends ColorRect
## What lies between the game and a menu: the game out of focus and a bit blue, just darker, or
## as it is (GameSettings.backdrop).

const BLUR := """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float reach = 9.0;     // screen px
void fragment() {
	// points on a spiral, more in the middle
	vec3 sum = vec3(0.0);
	float all = 0.0;
	for (int i = 0; i < 40; i++) {
		float far = sqrt((float(i) + 0.5) / 40.0);
		float turn = float(i) * 2.39996;
		float weight = exp(-2.0 * far * far);
		sum += texture(screen, SCREEN_UV + vec2(cos(turn), sin(turn)) * far * reach * SCREEN_PIXEL_SIZE).rgb * weight;
		all += weight;
	}
	COLOR = vec4(mix(sum / all * vec3(0.62, 0.68, 0.86), vec3(0.05, 0.08, 0.18), 0.28), 1.0);
}
"""

static var _shader: Shader


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	add_to_group("backdrop")  # the settings menu tells them
	refresh()


func _process(_delta: float) -> void:
	if material != null:
		(material as ShaderMaterial).set_shader_parameter("reach", 3.5 * get_viewport().get_stretch_transform().get_scale().x)


func refresh() -> void:
	material = null
	color = [Color.WHITE, Color(0.0, 0.0, 0.0, 0.6), Color(0.0, 0.0, 0.0, 0.0)][GameSettings.backdrop]
	if GameSettings.backdrop == 0:
		if _shader == null:
			_shader = Shader.new()
			_shader.code = BLUR
		var made := ShaderMaterial.new()
		made.shader = _shader
		material = made
