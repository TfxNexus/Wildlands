class_name ScreenFilter
extends CanvasLayer
## Lies over the whole picture, menus too: brightness, contrast, colour and help for colour
## blindness. Also shows the frame rate and goes silent when another window is in front.
## One for all scenes: it hangs on the root.

const CODE := """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform float brightness = 1.0;
uniform float contrast = 1.0;
uniform float saturation = 1.0;
uniform int mode = 0;
uniform float help = 1.0;
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	if (mode > 0) {
		// what this eye sees (Machado and others, 2009); what is lost moves to colours it does see
		mat3 eye = mode == 1 ? mat3(vec3(0.152, 0.115, -0.004), vec3(1.053, 0.786, -0.048), vec3(-0.205, 0.099, 1.052))
			: mode == 2 ? mat3(vec3(0.367, 0.280, -0.012), vec3(0.861, 0.673, 0.043), vec3(-0.228, 0.047, 0.969))
			: mat3(vec3(1.256, -0.078, 0.005), vec3(-0.077, 0.931, 0.691), vec3(-0.179, 0.148, 0.304));
		vec3 lost = c - eye * c;
		c += help * (mode == 3 ? vec3(0.7 * lost.b, 0.7 * lost.b, 0.0) : vec3(0.0, 0.7 * lost.r + lost.g, 0.7 * lost.r + lost.b));
	}
	c = mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, saturation);
	c = (c - 0.5) * contrast + 0.5;
	COLOR = vec4(clamp(c * brightness, 0.0, 1.0), 1.0);
}
"""

static var _one: ScreenFilter

var _rect := ColorRect.new()
var _look := ShaderMaterial.new()
var _rate := Label.new()


## Call from every scene that can be the first.
static func watch(root: Window) -> void:
	if not is_instance_valid(_one):
		_one = ScreenFilter.new()
		root.add_child.call_deferred(_one)


## Makes every setting count that isn't looked up while playing.
static func apply_settings() -> void:
	GameSettings.apply_audio()
	GameSettings.apply_display()
	ViewZoom.apply()
	ChunkRenderer.set_sway(GameSettings.sway)
	if is_instance_valid(_one) and _one.is_inside_tree():
		_one._refresh()


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shader := Shader.new()
	shader.code = CODE
	_look.shader = shader
	_rect.material = _look
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_rate.theme = Hud.make_theme()
	_rate.add_theme_color_override("font_outline_color", Color.BLACK)
	_rate.add_theme_constant_override("outline_size", 2)
	_rate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rate.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_rate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_rate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_rate.offset_left = -4
	_rate.offset_right = -4
	_rate.offset_top = -3
	_rate.offset_bottom = -3
	add_child(_rate)
	_refresh()


func _refresh() -> void:
	# reading the whole picture back costs time, so only when there is something to do
	_rect.visible = GameSettings.brightness != 100 or GameSettings.contrast != 100 or GameSettings.saturation != 100 \
		or (GameSettings.colour_mode > 0 and GameSettings.colour_help > 0)
	for named in ["brightness", "contrast", "saturation"]:
		_look.set_shader_parameter(named, float(GameSettings.read(named)) / 100.0)
	_look.set_shader_parameter("mode", GameSettings.colour_mode)
	_look.set_shader_parameter("help", GameSettings.colour_help / 100.0)
	_rate.visible = GameSettings.show_fps


func _process(_delta: float) -> void:
	if _rate.visible:
		_rate.text = "%d FPS" % Engine.get_frames_per_second()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and GameSettings.mute_away:
		AudioServer.set_bus_mute(0, true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		GameSettings.apply_audio()
