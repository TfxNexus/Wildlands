shader_type canvas_item;
// While you are inside a hill the land around it sinks back into the dark (interior.gd), so
// the tunnel and the rock around it stand out. A big square that follows the player.

uniform sampler2D dim : filter_linear, repeat_disable;  // one texel per tile, 1 is as dim as it gets
uniform vec2 corner;                                    // its corner in the world, in px
uniform vec2 tiles = vec2(1.0);
uniform float shown = 0.0;

const vec3 NIGHT = vec3(0.045, 0.04, 0.085);
const float MOST = 0.72;
const float STEPS = 9.0;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = floor(world) + 0.5;
	float much = texture(dim, (p - corner) / 16.0 / tiles).r;
	much = clamp((much - 0.15) / 0.4, 0.0, 1.0);   // full right outside the rock
	float dots = mod(floor(p.x) + floor(p.y), 2.0) * 0.5 + 0.25;     // few steps, blended by dots
	COLOR = vec4(NIGHT, floor(much * STEPS + dots) / STEPS * MOST * shown);
}
