shader_type canvas_item;
render_mode unshaded, blend_add;
// Northern lights (world_events.gd): their glow moves over the land in curtains. Worked out on
// blocks of two pixels of the world, so it fits everything else.

uniform float strength = 0.0;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(float n) {
	return fract(sin(mod(n, 4096.0) * 12.9898) * 43758.5453);
}

float noise(float x) {
	float i = floor(x);
	float f = x - i;
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

// One curtain after another along x, each bright at its edge and fading behind it.
float curtain(vec2 p, float wide, float speed, float salt) {
	float bend = sin(p.y * 0.021 + TIME * 0.35 + salt) * 26.0 + sin(p.y * 0.047 - TIME * 0.22 + salt * 2.0) * 12.0;
	float x = (p.x + bend) / wide + TIME * speed;
	float part = floor(x);
	float inside = x - part;
	float fold = smoothstep(0.0, 0.07, inside) * pow(1.0 - inside, 2.2);
	float rays = 0.62 + 0.38 * noise((p.x + bend) * 0.16 + TIME * 0.5 + salt * 9.0);
	return fold * rays * (0.35 + 0.65 * hash(part + salt * 13.0)) * (0.55 + 0.45 * noise(p.y * 0.012 + TIME * 0.12 + part));
}

void fragment() {
	vec2 p = floor(world / 2.0) * 2.0;
	float green = curtain(p, 210.0, 0.035, 1.0);
	float violet = curtain(p + vec2(70.0, 30.0), 290.0, -0.022, 4.0);
	vec3 colour = mix(vec3(0.10, 0.85, 0.48), vec3(0.15, 0.72, 0.85), noise(p.y * 0.01 + TIME * 0.1)) * green * 0.44
		+ vec3(0.58, 0.24, 0.92) * violet * 0.34;
	colour = floor(colour * 30.0) / 30.0;
	COLOR = vec4(colour * strength, 1.0);
}
