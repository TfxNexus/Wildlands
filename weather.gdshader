shader_type canvas_item;
// The air between you and the world (weather.gd): rain, snow, sand, fog and heat, each from 0 to 1.
// Worked out on whole pixels of the world, so it fits the pixels of everything else.

uniform float rain = 0.0;
uniform float snow = 0.0;
uniform float sand = 0.0;
uniform float fog = 0.0;
uniform float heat = 0.0;
uniform float lift = 1.0;                                  // what falls stays visible at night
uniform vec2 you;
uniform sampler2D cover : filter_nearest, repeat_disable;  // white: a roof keeps it out
uniform vec2 corner;                                       // the first cell of it
uniform vec2 cover_size = vec2(80.0, 48.0);

const float SLANT = 0.3;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	vec3 q = fract(mod(p, 1024.0).xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float clouds(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 7.0) * 0.3 + noise(p * 4.3 + 19.0) * 0.15;
}

void over(inout vec4 below, vec3 colour, float a) {
	float whole = a + below.a * (1.0 - a);
	if (whole > 0.0) {
		below = vec4((colour * a + below.rgb * below.a * (1.0 - a)) / whole, whole);
	}
}

// One layer of drops: a pixel wide, falling along the slant.
float drops(vec2 p, float many, float speed, float len, float salt) {
	float column = floor(p.x - p.y * SLANT);
	float fast = speed * (0.85 + 0.3 * hash(vec2(column, salt)));
	float y = p.y - TIME * fast + hash(vec2(column, salt + 3.0)) * 400.0;
	float part = floor(y / 90.0);
	float inside = y - part * 90.0;
	return step(hash(vec2(column + salt * 31.0, part)), many) * step(inside, len) * (0.35 + 0.65 * inside / len);
}

// Where drops hit the ground: a dot, then a small crown.
float splash(vec2 p, float many) {
	vec2 cell = floor(p / 13.0);
	float t = TIME * 2.6 + hash(cell) * 9.0;
	float turn = floor(t);
	float age = t - turn;
	if (hash(cell + turn * 1.7) > many || age > 0.5) {
		return 0.0;
	}
	vec2 at = floor(vec2(hash(cell + turn), hash(cell.yx + turn + 5.0)) * 7.0) + 3.0;
	vec2 d = abs(p - cell * 13.0 - at);
	if (age < 0.16) {
		return step(d.x + d.y, 0.5);
	}
	float far = age < 0.33 ? 2.0 : 3.0;
	return (d.x == far && d.y == 0.0) || (d.x == far - 1.0 && d.y == 1.0) ? 0.7 : 0.0;
}

float flakes(vec2 p, float many, float size, vec2 way, float salt) {
	p -= way * TIME;
	p.x += sin(TIME * 0.9 + salt + floor(p.y / 24.0)) * 3.0;
	p = floor(p);
	vec2 cell = floor(p / 18.0);
	vec2 at = floor(vec2(hash(cell + salt), hash(cell.yx + salt + 2.0)) * (18.0 - size));
	vec2 d = p - cell * 18.0 - at;
	return step(hash(cell + salt + 9.0), many) * step(0.0, d.x) * step(0.0, d.y) * step(d.x, size - 1.0) * step(d.y, size - 1.0);
}

float streaks(vec2 p, float many, float speed, float salt) {
	float row = floor(p.y - p.x * 0.12);
	float x = p.x - TIME * speed * (0.8 + 0.4 * hash(vec2(row, salt))) + hash(vec2(row, salt + 1.0)) * 300.0;
	float part = floor(x / 70.0);
	float inside = x - part * 70.0;
	float len = 4.0 + 14.0 * hash(vec2(part, row + salt));
	return step(hash(vec2(row + salt * 17.0, part)), many) * step(inside, len) * inside / len;
}

void fragment() {
	vec2 p = floor(world);
	vec4 air = vec4(0.0);
	if (texture(cover, (floor(p / 16.0) - corner + 0.5) / cover_size).r > 0.5) {
		discard;
	}
	if (fog > 0.0) {
		vec2 at = floor(p / 2.0) * 2.0;
		float thick = clouds(at / vec2(120.0, 70.0) - vec2(TIME * 0.10, TIME * 0.02)) * 0.65 + clouds(at / vec2(60.0, 34.0) + vec2(TIME * 0.05, 0.0)) * 0.35;
		thick = smoothstep(0.22, 0.75, thick);
		float near = smoothstep(18.0, 120.0, length((at - you) * vec2(1.0, 1.25)));
		thick = floor((thick * 0.55 + 0.25) * mix(0.35, 1.0, near) * 14.0) / 14.0;
		over(air, vec3(0.86, 0.90, 0.94), thick * fog);
	}
	if (sand > 0.0) {
		vec2 at = floor(p / 2.0) * 2.0;
		float thick = smoothstep(0.25, 0.8, clouds(at / vec2(150.0, 46.0) - vec2(TIME * 1.1, TIME * 0.1)));
		float near = smoothstep(18.0, 130.0, length((at - you) * vec2(1.0, 1.25)));
		thick = floor((thick * 0.45 + 0.2) * mix(0.45, 1.0, near) * 14.0) / 14.0;
		over(air, vec3(0.86, 0.66, 0.40), thick * sand);
		over(air, vec3(1.0, 0.88, 0.62), streaks(p, 0.30 * sand, 260.0, 1.0) * 0.75);
		over(air, vec3(0.66, 0.44, 0.26), streaks(p + 40.0, 0.18 * sand, 190.0, 5.0) * 0.6);
	}
	if (heat > 0.0) {
		float wave = sin((p.y + TIME * 9.0) * 0.16 + sin(p.x * 0.045 + TIME * 0.7) * 2.6) * clouds(p / 90.0 + TIME * 0.06);
		over(air, vec3(1.0, 0.90, 0.62), (0.06 + 0.13 * step(0.38, wave)) * heat);
	}
	if (rain > 0.0) {
		over(air, lift * vec3(0.62, 0.76, 0.96), drops(p, 0.20 * rain, 300.0, 11.0, 1.0) * 0.45);
		over(air, lift * vec3(0.80, 0.90, 1.0), drops(p, 0.13 * rain, 390.0, 17.0, 4.0) * 0.65);
		over(air, lift * vec3(0.86, 0.94, 1.0), splash(p, 0.55 * rain) * 0.75);
	}
	if (snow > 0.0) {
		float wild = smoothstep(0.6, 1.0, snow);
		over(air, lift * vec3(0.80, 0.87, 0.97), flakes(p, 0.55 * snow, 1.0, mix(vec2(9.0, 20.0), vec2(95.0, 42.0), wild), 1.0) * 0.8);
		over(air, lift * vec3(0.93, 0.96, 1.0), flakes(p, 0.42 * snow, 2.0, mix(vec2(13.0, 30.0), vec2(130.0, 58.0), wild), 4.0) * 0.9);
		over(air, lift * vec3(1.0), flakes(p, 0.30 * snow, 2.0, mix(vec2(17.0, 40.0), vec2(165.0, 70.0), wild), 8.0) * 0.95);
		over(air, lift * vec3(0.96, 0.98, 1.0), flakes(p, 0.45 * wild, 3.0, vec2(210.0, 84.0), 12.0) * 0.9);
		over(air, lift * vec3(0.92, 0.96, 1.0), streaks(p, 0.16 * wild, 300.0, 9.0) * 0.6);
	}
	COLOR = air;
}
