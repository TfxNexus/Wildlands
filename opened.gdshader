shader_type canvas_item;
// Shows the inside of a hill through an opening in it (interior.gd): cuts the ground and rock
// of the tunnel to a rounded, ragged shape with a dark outline.

uniform sampler2D shape : filter_nearest;   // one texel per tile, see Interior._cut_out()
uniform vec2 corner;                        // its corner in the world, in px
uniform float shown = 0.0;
uniform bool clipped = false;               // the ground: never past the tiles of the opening
uniform bool stone = false;                 // the rock takes the colours of the hill
uniform sampler2D colours : filter_nearest; // cliff_colours.png
uniform int row = 0;                        // the kind of land in it

const vec3 LINE = vec3(0.07, 0.05, 0.10);

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	return fract(sin(dot(mod(p, 512.0), vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float texel(vec2 at) {
	return texelFetch(shape, clamp(ivec2(at), ivec2(0), textureSize(shape, 0) - 1), 0).r;
}

// Above 0 inside the opening.
float room(vec2 p) {
	vec2 q = (p - corner) / 16.0 - 0.5;
	vec2 i = floor(q);
	vec2 f = q - i;
	float much = mix(mix(texel(i), texel(i + vec2(1, 0)), f.x), mix(texel(i + vec2(0, 1)), texel(i + vec2(1, 1)), f.x), f.y);
	return much < 0.999 ? much - 0.6 + 0.34 * (noise((p - corner) / 9.0) - 0.5) + 0.1 * (noise((p - corner) / 3.0) - 0.5) : 1.0;
}

// The grey steps of the cave rock, from dark to light, as the steps of the rock outside.
vec3 of_hill(vec3 grey) {
	float light = dot(grey, vec3(0.3, 0.55, 0.15));
	int step_ = light < 0.13 ? 0 : light < 0.22 ? 1 : light < 0.33 ? 2 : light < 0.45 ? 3 : light < 0.56 ? 4 : 5;
	vec3 tone = texelFetch(colours, ivec2(max(step_ - 1, 0), row), 0).rgb;
	return light < 0.09 ? mix(LINE, tone, 0.18) : step_ == 0 ? tone * 0.62 : tone;
}

void fragment() {
	vec2 p = floor(world) + 0.5;
	bool passage = clipped && texelFetch(shape, ivec2((p - corner) / 16.0), 0).b > 0.5;  // you walk here
	if (passage) {
		COLOR.a *= shown;
	} else if (room(p) < 0.0 || (clipped && texelFetch(shape, ivec2((p - corner) / 16.0), 0).g < 0.5)) {
		COLOR.a = 0.0;
	} else {
		float rim = min(min(room(p + vec2(2, 0)), room(p - vec2(2, 0))), min(room(p + vec2(0, 2)), room(p - vec2(0, 2))));
		vec3 own = stone ? of_hill(texture(TEXTURE, UV).rgb) : COLOR.rgb;
		COLOR.rgb = rim < 0.0 ? LINE : own;
		COLOR.a *= shown;
	}
}
