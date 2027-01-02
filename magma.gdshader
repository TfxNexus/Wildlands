shader_type canvas_item;
render_mode unshaded;
// Magma (D-165). magma.png holds only the shape of a pool: alpha where it is, red for the
// distance to its shore, green where the shore stands above it. What you see is worked out from
// the place in the world, so it runs on from tile to tile: plates of crust that drift and crack.

const vec3 INK = vec3(0.13, 0.055, 0.07);
const vec3 CRUST = vec3(0.235, 0.085, 0.085);
const vec3 WARM = vec3(0.42, 0.11, 0.07);
const vec3 RED = vec3(0.72, 0.2, 0.05);
const vec3 ORANGE = vec3(0.95, 0.45, 0.08);
const vec3 YELLOW = vec3(1.0, 0.74, 0.25);

varying vec2 world;

vec2 rnd(vec2 p) {
	p = mod(p, 512.0);
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 shape = texture(TEXTURE, UV);
	vec2 at = floor(world) + 0.5;
	float time = floor(TIME * 6.0) / 6.0;
	at += 1.6 * sin(at.yx * 0.11 + time * 0.25);
	vec2 cell = at / vec2(13.0, 10.0);
	float first = 9.0;
	float second = 9.0;
	vec2 own = vec2(0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 k = floor(cell) + vec2(float(x), float(y));
			vec2 r = rnd(k);
			vec2 middle = k + 0.5 + 0.34 * sin(time * (0.16 + 0.2 * r.x) + 6.28 * r);
			float d = length(cell - middle);
			if (d < first) {
				second = first;
				first = d;
				own = r;
			} else if (d < second) {
				second = d;
			}
		}
	}
	float gap = second - first;                       // 0 in the crack between two plates
	float shore = shape.r * 255.0 / 16.0 - 2.0;       // px
	float beat = 0.03 * sin(time * 0.9 + own.y * 6.28);
	// in some parts the crust is thick, in others nearly gone
	float thick = 0.5 + 0.28 * sin(world.x * 0.031 + 1.7 * sin(world.y * 0.023) + time * 0.11) + 0.22 * sin(world.y * 0.047 - world.x * 0.019);
	float heat = gap * (0.55 + 1.5 * thick) + 0.07 * thick + beat + 0.10 * step(own.x, 0.35) - 0.05 * own.y;
	if (shore < 3.5) {
		heat -= 0.10 * (3.5 - shore) / 3.5;           // it shines along the shore
	}
	vec3 tone = CRUST;
	if (heat < 0.05) { tone = YELLOW; }
	else if (heat < 0.13) { tone = ORANGE; }
	else if (heat < 0.22) { tone = RED; }
	else if (heat < 0.34) { tone = WARM; }
	if (shore < -0.4) { tone = INK; }
	else if (shore < 1.0 && shape.g > 0.5) { tone = CRUST; }
	COLOR = vec4(tone, step(0.5, shape.a));
}
