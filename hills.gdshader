shader_type canvas_item;
#include "res://season.gdshaderinc"
// Paints the hills of one chunk over the ground (cliffs.gd, D-090). The hill is one smooth
// shape, worked out for each pixel of the art, not a row of tiles:
//   - rock on every side: tall towards you, a band to the east and west, a thin one behind
//   - the light comes from the north-west, so western rock is bright and eastern rock dark,
//     and the hill throws its shadow on the low ground to the south-east
//   - the ground of the hill hangs over the rock with a lit edge
//   - slopes are ridges of ground that run down from the edge (D-091); in worlds from before
//     world_gen 9 they are gaps in the rock
//   - flat ground rolls a little: soft light on its north-western sides, shade on the others
// The level you stand on keeps its colours; higher is lighter, lower is darker.

uniform sampler2D cells : filter_nearest;     // one texel per tile, see Cliffs._cells_of()
uniform sampler2D rock : filter_nearest, repeat_enable;
uniform sampler2D colours : filter_nearest;
uniform sampler2D marks : filter_nearest;
uniform vec2 origin;          // the chunk in the world, in px, kept small
uniform float look = 0.0;     // the level the player is on
uniform sampler2D wild : filter_linear, repeat_enable;  // see ground_blend.gd: nothing where water is
uniform bool ridges = false;
uniform vec2 ramp = vec2(3.0, 2.0);  // tiles across a slope, tiles from its crest to its foot (1 to the north)

const float PAD = 3.0;        // tiles around the chunk in `cells`
const float SIDE = 11.0;      // px of rock on an eastern or western side
const float WIDE = 48.0;      // px across a ridge
const float CLIFF = 32.0;     // px that a level is high
const float BUILT = 128.0;    // added to the code of stairs, see Cliffs._codes_of()
const vec3 COLD = vec3(0.05, 0.07, 0.22);

float hash(vec2 p) {
	p = mod(p, 512.0);
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float rolling(vec2 p) {        // the same again after 8192 px
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	vec2 n = mod(i + 1.0, 64.0);
	i = mod(i, 64.0);
	return mix(mix(hash(i + 9.0), hash(vec2(n.x, i.y) + 9.0), f.x), mix(hash(vec2(i.x, n.y) + 9.0), hash(n + 9.0), f.x), f.y);
}

// Land that isn't quite flat: which way it leans decides its light.
vec4 swell(vec2 world, vec3 light) {
	float lean = rolling((world + vec2(14.0, 20.0)) / 128.0) - rolling((world - vec2(14.0, 20.0)) / 128.0);
	float much = clamp(lean * 2.2, -1.0, 1.0);
	much = floor(abs(much) * 7.0 + 0.35 + 0.3 * hash(floor(world / 2.0))) / 7.0 * sign(much);
	return vec4(much > 0.0 ? light : COLD, abs(much) * (much > 0.0 ? 0.17 : 0.2) * texture(wild, world / 4096.0).a);
}

ivec4 cell_at(vec2 p) {
	return ivec4(texelFetch(cells, ivec2(floor(p / 16.0) + PAD), 0) * 255.0 + 0.5);
}

// How high the land is around a point, smoothed: x with the rock, y without it (only what you
// can stand on). A slope counts as low ground. The slopes of both come in `g` and `h`.
vec2 land(vec2 p, out vec2 g, out vec2 h) {
	vec2 q = p / 16.0;
	vec2 i = floor(q);
	vec2 f = q - i;
	vec2 w[3] = {0.5 * (1.0 - f) * (1.0 - f), 0.75 - (f - 0.5) * (f - 0.5), 0.5 * f * f};
	vec2 d[3] = {f - 1.0, 1.0 - 2.0 * f, f};
	vec2 sum = vec2(0.0);
	g = vec2(0.0);
	h = vec2(0.0);
	for (int x = 0; x < 3; x++) {
		for (int y = 0; y < 3; y++) {
			vec4 cell = floor(texelFetch(cells, ivec2(i + PAD) + ivec2(x - 1, y - 1), 0) * 255.0 + 0.5);
			// a ridge lies on low ground, but the first two rows of a southern one are rock
			bool low = cell.b > 0.5 && cell.b < BUILT && (!ridges || (mod(cell.b - 1.0, 4.0) < 0.5 && mod(floor((cell.b - 1.0) / 4.0), 5.0) < 1.5));
			vec2 level = vec2(mod(cell.r, 16.0) - (low ? 1.0 : 0.0), cell.g);
			sum += w[x].x * w[y].y * level;
			g += vec2(d[x].x * w[y].y, w[x].x * d[y].y) * level.x;
			h += vec2(d[x].x * w[y].y, w[x].x * d[y].y) * level.y;
		}
	}
	return sum;
}

float px(float value, float middle, vec2 way) {   // about how far from the edge, in px
	return (value - middle) / max(length(way), 0.35) * 16.0;
}

vec4 tint(float level, vec3 light) {
	float apart = level - look;
	return apart > 0.0 ? vec4(light, min(0.5, 0.19 * apart)) : vec4(COLD, min(0.5, -0.165 * apart));
}

vec4 over(vec4 below, vec4 top) {
	float a = top.a + below.a * (1.0 - top.a);
	return vec4(a > 0.0 ? (top.rgb * top.a + below.rgb * below.a * (1.0 - top.a)) / a : vec3(0.0), a);
}

// Is there a slope here? x across it, y down it from the crest, both in px, z its way (0 south,
// 1 east, 2 west, 3 north) or -1.
vec3 slope_at(vec2 p) {
	if (ridges) {
		return vec3(0.0, 0.0, -1.0);
	}
	for (int x = -1; x < 2; x++) {
		for (int y = -1; y < 2; y++) {
			ivec4 cell = cell_at(p + vec2(float(x), float(y)) * 16.0);
			if (cell.b == 0 || cell.b >= int(BUILT)) {
				continue;
			}
			int code = cell.b - 1;
			int way = code % 4;
			vec2 corner = floor(p / 16.0) * 16.0 + vec2(float(x), float(y)) * 16.0;  // of that tile
			vec2 at = p - corner;
			float back = float((code / 4) % 4);
			float across = float(code / 16);
			vec2 out_ = way == 0 ? at : way == 1 ? at.yx : way == 2 ? vec2(at.y, 16.0 - at.x) : vec2(at.x, 16.0 - at.y);
			return vec3(out_.x + across * 16.0, out_.y + ((way == 3 ? 1.0 : ramp.y) - 1.0 - back) * 16.0, float(way));
		}
	}
	return vec3(0.0, 0.0, -1.0);
}

// The light on a slope: none at the crest, strongest half way down, none again on the flat.
vec4 slope_light(vec3 on, float down, vec3 light) {
	float along = on.y / down;
	float much = smoothstep(-0.28, 0.4, along) * (1.0 - smoothstep(0.6, 1.28, along));
	float lit = on.z == 0.0 ? -0.2 : on.z == 1.0 ? -0.3 : on.z == 2.0 ? 0.2 : 0.16;
	return vec4(lit > 0.0 ? light : COLD, abs(lit) * floor(much * 6.0 + 0.5) / 6.0);
}

// A colour of the land around, mixed where two kinds meet.
vec3 mixed(vec2 p, int column, bool of_rock) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 9; i++) {
		int row = cell_at(p + vec2(float(i % 3) - 1.0, float(i / 3) - 1.0) * 14.0).a;
		sum += texelFetch(colours, ivec2(column, of_rock ? row % 16 : row / 16), 0).rgb;
	}
	return of_rock ? sum / 9.0 : season_ground(sum / 9.0, origin + p);
}

// The ridge at or right beside this point. x px from its left or upper side at the crest, y px
// down from the crest, z its way as above or -1, w the level of the crest.
vec4 ridge_at(vec2 p, out bool built) {
	built = false;
	for (int k = 0; k < 9; k++) {
		vec2 step_ = vec2(float((k + 4) % 9 % 3) - 1.0, float((k + 4) % 9 / 3) - 1.0) * 16.0;  // here first
		ivec4 cell = cell_at(p + step_);
		if (cell.b == 0 || (!ridges && cell.b < int(BUILT))) {
			continue;
		}
		built = cell.b >= int(BUILT);
		int code = built ? cell.b - int(BUILT) : cell.b - 1;
		int way = code % 4;
		float back = float((code / 4) % 5) * 16.0;
		float side = float(code / 20) * 16.0;
		vec2 at = p - (floor(p / 16.0) * 16.0 + step_);
		vec2 on = way == 0 ? at : way == 1 ? at.yx : way == 2 ? vec2(at.y, 16.0 - at.x) : vec2(at.x, 16.0 - at.y);
		return vec4(on.x + side, on.y + back, float(way), float(cell.r % 16) + ((way == 0 && back < 32.0) || (built && way == 3) ? 0.0 : 1.0));
	}
	return vec4(0.0, 0.0, -1.0, 0.0);
}

vec4 rock_of(vec2 p, vec2 world, float darker) {
	int row = cell_at(p).a % 16;
	float tone = floor(texture(rock, vec2(world.x / 64.0, (mod(world.y, 64.0) + float(row) * 64.0) / 384.0)).r * 255.0 / 40.0 + 0.5);
	tone = tone < 0.5 ? 0.0 : clamp(tone - darker, 1.0, 5.0);
	return vec4(mixed(p, int(tone), true), 1.0);
}

// Steps cut out of the rock of the hill (stairs you build). The wooden edges are a picture.
vec4 steps(vec4 result, vec4 on, vec2 p, vec2 world, vec3 light) {
	bool beside = on.z == 1.0 || on.z == 2.0;
	float deep = on.z == 3.0 ? 6.0 : 8.0;     // px from one step to the next
	float run = on.z == 0.0 ? 40.0 : on.z == 3.0 ? 24.0 : 32.0;
	if (on.y < 0.0 || on.y >= run) {
		return result;
	}
	float n = floor(on.y / deep);
	float part = on.y - n * deep;
	float t = on.y / run;
	float a = on.x - (beside ? n * 8.0 + 4.0 : 0.0);
	vec4 shade = tint(on.w - t, light);
	float worn = noise(world / 2.5 + 200.0) > 0.72 ? 1.0 : 0.0;
	if (a >= -1.0 && a < 17.0) {
		float tone;
		if (beside) {
			tone = part < 1.0 && n > 0.0 ? 1.0 : part < 2.0 && n > 0.0 ? 3.0 : 5.0 - worn;
			if (part >= 7.0) {
				tone = on.z == 1.0 ? 1.0 : 3.0;
			}
			if (a < 0.0 || a >= 16.0) {
				tone = a < 0.0 ? 0.0 : 1.0;
			}
		} else if (on.z == 0.0) {
			tone = part < 5.0 ? 5.0 - worn : part < 6.0 ? 0.0 : 1.0;
			if (a < 0.0 || a >= 16.0) {
				tone = 0.0;
			}
		} else {
			tone = part < 5.0 ? 4.0 - worn : 1.0;
			if (a < 0.0 || a >= 16.0) {
				tone = 0.0;
			}
		}
		vec4 stone = vec4(mixed(p, int(tone), true), 1.0);
		if (on.z == 0.0 && a >= 0.0 && a < 3.0 && t < 0.8) {
			stone = over(stone, vec4(COLD, 0.3));       // the shade of the hill beside it
		}
		return over(stone, shade);
	}
	float out_ = a < 0.0 ? -1.0 - a : a - 16.0;
	if (!beside) {
		if (on.z == 0.0 && t > 0.8 && a > 16.0 && out_ < 3.0) {
			return over(result, vec4(COLD, 0.36));
		}
		return on.z == 0.0 && t < 0.8 && out_ < 3.0 ? over(vec4(mixed(p, a < 0.0 ? 1 : 4, true), 1.0), shade) : result;
	}
	if (a < 0.0) {
		return out_ < 2.0 ? over(result, vec4(COLD, 0.22 * (1.0 - t))) : result;
	}
	float foot = 16.0 + CLIFF - on.x;
	if (foot > 0.0) {
		float tuft = hash(vec2(floor(world.x), 9.0)) * 5.0 - 2.5;
		if (foot < tuft) {
			return vec4(mixed(p, foot < tuft - 1.5 ? 11 : 10, false), 1.0);
		}
		float darker = out_ < 3.0 ? 2.0 : foot < 6.0 ? 1.0 : 0.0;
		vec4 stone = foot < 1.2 || (t > 0.97 && on.z == 1.0) || (t > 0.97 && on.z == 2.0) ? vec4(mixed(p, 0, true), 1.0) : rock_of(p, world, darker);
		return over(stone, tint(on.w - 0.5, light));
	}
	return -foot < 4.0 ? over(result, vec4(COLD, 0.36)) : result;
}

// Paints a ridge over what is there. The ground itself shows on it, lit by the way it leans.
vec4 ridge(vec4 result, vec2 p, vec2 world, vec3 light) {
	bool built;
	vec4 on = ridge_at(p, built);
	if (on.z < -0.5) {
		return result;
	}
	bool beside = on.z == 1.0 || on.z == 2.0;
	float run = on.z == 3.0 ? 32.0 : 64.0;
	if (on.y < 0.0 && on.y > (beside ? -12.0 : on.z == 0.0 ? -6.0 : -10.0) && on.x > 1.0 && on.x < (built ? 16.0 : WIDE) - 1.0) {
		return over(tint(on.w, light), swell(world, light));   // no edge across its crest
	}
	if (built) {
		return steps(result, on, p, world, light);
	}
	if (on.y < 0.0 || on.y > run) {
		return result;
	}
	float t = on.y / run;
	float left = 1.0 - t;                     // of its height
	float rough = (noise(world / 7.0 + 40.0) - 0.5) * 3.0;
	float a = on.x + rough * min(1.0, t * 4.0) - (beside ? CLIFF * t : 0.0);
	if (a >= 0.0 && a < WIDE) {
		vec4 ground = tint(on.w - t, light);
		float much = smoothstep(0.0, 0.45, t) * (1.0 - smoothstep(0.45, 1.0, t));
		float lit = on.z == 0.0 ? -0.2 : on.z == 1.0 ? -0.15 : on.z == 2.0 ? 0.3 : 0.24;
		ground = over(ground, vec4(lit > 0.0 ? light : COLD, abs(lit) * floor(much * 12.0 + 0.5) / 12.0));
		// low steps in the ground across the way, closer together on the far side
		float every = on.z == 3.0 ? 6.0 : 11.0;
		float wave = on.y + (noise(vec2(a / 13.0, on.w * 31.0 + floor(world.x / 640.0))) - 0.5) * 6.0;
		float part = mod(wave, every);
		float there = noise(vec2(a / 10.0 + 90.0, floor(wave / every) * 5.0 + 0.5));
		if (t > 0.06 && t < 0.94 && there > 0.44 && a > 4.0 && a < WIDE - 4.0) {
			if (part < 1.0) {
				ground = over(ground, vec4(COLD, 0.3 * min(1.0, left * 2.0)));
			} else if (part < 2.0) {
				ground = over(ground, vec4(light, 0.3 * min(1.0, left * 2.0)));
			}
		}
		// its edges stand out as long as they are high
		float rim = min(a, WIDE - a);
		bool bright = a < WIDE / 2.0;
		if (rim < 2.6 && left > 0.12) {
			vec3 edge = mixed(p, rim < 1.0 ? (bright ? 6 : 8) : (bright ? 7 : 6), false);
			ground = over(ground, vec4(edge, min(1.0, left * 2.2) * (rim < 1.0 ? 1.0 : 0.8)));
		}
		return ground;
	}
	float out_ = a < 0.0 ? -a : a - WIDE;     // px outside of it
	if (beside) {
		if (a < 0.0) {                          // the low ground behind it
			return out_ < 3.0 ? over(result, vec4(COLD, 0.25 * left)) : result;
		}
		float foot = WIDE + CLIFF - on.x;       // px above the ground it stands on
		if (foot > 0.0) {
			float ragged = hash(vec2(floor(world.x / 2.0), 3.0)) * 2.5;
			float darker = out_ < 2.0 + ragged ? 2.0 : out_ < 6.0 + ragged ? -1.0 : 0.0;
			darker += foot < 13.0 + ragged * 2.0 && left > 0.5 ? 1.0 : 0.0;
			darker += foot < 5.0 + ragged ? 1.0 : 0.0;
			float tuft = hash(vec2(floor(world.x), 9.0)) * 6.0 - 2.5;
			if (foot < tuft) {
				return vec4(mixed(p, foot < tuft - 1.5 ? 11 : 10, false), 1.0);
			}
			vec4 stone = foot < 1.2 ? vec4(mixed(p, 0, true), 1.0) : rock_of(p, world, darker);
			return over(stone, tint(on.w - 0.5, light));
		}
		return -foot < 7.0 * left ? over(result, vec4(COLD, 0.36)) : result;
	}
	float band = (on.z == 0.0 ? 9.0 : 5.0) * left + rough * 0.4;
	if (out_ < band) {
		return over(rock_of(p, world, a < 0.0 ? -1.0 : 1.5 + step(band - 1.5, out_)), tint(on.w - 0.5, light));
	}
	return a > WIDE && out_ < band + 9.0 * left ? over(result, vec4(COLD, 0.36)) : result;
}

void fragment() {
	vec2 p = floor(UV * 256.0) + 0.5;
	vec2 world = p + origin;
	ivec4 here = cell_at(p);
	if (here.r < 16) {   // nothing but flat ground around
		vec3 light = mixed(p, 9, false);
		COLOR = over(tint(float(here.g), light), swell(world, light));
	} else {
		vec2 wobble = vec2(noise(world / 9.0), noise(world / 9.0 + 71.0)) * 5.0 - 2.5;
		vec2 q = p + wobble;
		int row = cell_at(p + (vec2(noise(world / 6.0 + 33.0), noise(world / 6.0 + 150.0)) - 0.5) * 7.0).a;
		int kind = row / 16;                   // what grows here decides the edge, the land around the rock
		row = row % 16;
		vec3 light = mixed(p, 9, false);
		vec2 g;
		vec2 h;
		vec2 value = land(q, g, h);
		float top = ceil(value.x - 0.002);       // the higher of the two levels that meet here
		vec2 both = g + h;
		vec2 facing = length(both) > 0.02 ? -normalize(both) : vec2(0.0, 1.0);  // away from the hill
		float side = smoothstep(0.35, 0.9, abs(facing.x));
		float behind = max(0.0, -facing.y) * (1.0 - side);
		float solid = px(value.x, top - 0.5, g) + 1.0 + side * SIDE * 0.5 + behind * 4.0;  // px inside the foot
		float inset = side * SIDE * 0.5 + behind * 2.0;
		float open = px(value.y, top - 0.5, h) - inset;       // px inside the edge of the top

		vec3 on = slope_at(p);
		float width = ramp.x * 16.0;
		float down = (on.z == 3.0 ? 1.0 : ramp.y) * 16.0;
		float grade = 0.0;                       // 1 on a slope
		float level = top > 0.5 && solid > 0.0 && open > 0.0 ? top : max(0.0, top - 1.0);
		float bank = 0.0;                        // px of rock below the edge of a bank
		if (on.z > -0.5 && on.y > -10.0 && on.y < down + 10.0) {
			float along = clamp(on.y / down, 0.0, 1.0);
			float a = on.x + wobble.x * 0.8;
			float low = a;                       // px to the nearest side
			float high = width - a;
			float reach_low = SIDE * 0.6 * along;
			float reach_high = reach_low;
			if (on.z == 1.0 || on.z == 2.0) {    // the northern bank shows its rock, the southern hides it
				float past = max(0.0, on.y - down);   // its end is round
				reach_low = 22.0 * along - past * past * 0.7;
				reach_high = 3.0 * along;
			}
			if (on.x > 0.0 && on.x < width) {
				if (on.y < 0.0 || (low > reach_low && high > reach_high && on.y < down)) {
					grade = 1.0;
					solid = -20.0;
					level = top;   // set below
				} else if (on.y < down || (low <= reach_low && on.y < down + 5.0 && (on.z == 1.0 || on.z == 2.0))) {
					bool lower = low <= reach_low;
					open = lower ? -max(0.5, low) : -max(0.5, high);
					bank = lower ? reach_low - low : reach_high - high;
					facing = on.z == 0.0 || on.z == 3.0 ? vec2(lower ? 1.0 : -1.0, 0.0) : vec2(0.0, lower ? 1.0 : -1.0);
					if (on.y > down - 3.0 && facing.x == 0.0 && lower) {
						facing = vec2(on.z == 1.0 ? 1.0 : -1.0, 0.0);
					}
					top = max(top, 1.0);
					side = abs(facing.x);
					solid = bank + 1.0;
				}
			}
		}

		vec4 result;
		if (grade > 0.5) {
			ivec4 cell = cell_at(p);
			float crest = mod(float(cell.r), 16.0);
			float along = clamp(on.y / down, 0.0, 1.0);
			result = tint(crest - along, light);
			result = over(result, slope_light(on, down, light));
			vec2 spot = vec2(on.x, on.z == 3.0 ? down - on.y : on.y);
			if (on.y > 0.0 && on.y < down) {
				vec4 mark = texelFetch(marks, ivec2(int(spot.x * 48.0 / width), int(spot.y * 32.0 / down) + kind * 32), 0);
				result = over(result, mark);
			}
			// the banks throw their shadow on it
			float shade = on.z == 0.0 || on.z == 3.0 ? on.x - SIDE * 0.6 * along : on.x - 22.0 * along;
			if (shade < 6.0 * along) {
				result = over(result, vec4(COLD, 0.36));
			}
		} else if (top > 0.5 && solid > 0.0 && open <= 0.0) {
			// --- rock
			float below = -open;                 // px under the edge
			float tone = floor(texture(rock, vec2(world.x / 64.0, (mod(world.y, 64.0) + float(row) * 64.0) / 384.0)).r * 255.0 / 40.0 + 0.5);
			if (side > 0.5) {
				tone += facing.x < 0.0 ? 1.0 : -1.0;
			} else if (facing.y < 0.0) {
				tone += 1.0;
			}
			if (facing.y > 0.3 && side < 0.8) {
				float ragged = hash(vec2(floor(world.x / 2.0), 3.0)) * 2.5;
				if (below < 2.0 + ragged) {
					tone = min(tone, 1.0);        // under the overhang
				} else if (below < 6.0 + ragged) {
					tone += 1.0;
				}
				if (solid < 13.0 + ragged * 2.0) {
					tone -= 1.0;                  // darker towards the foot
				}
				if (solid < 5.0 + ragged) {
					tone -= 1.0;
				}
			}
			tone = clamp(tone, 1.0, 5.0) * step(0.5, tone) ;
			if (solid < 1.2) {
				tone = 0.0;
			}
			result = vec4(mixed(p, int(tone), true), 1.0);
			// plants and rubble at the foot
			float tuft = hash(vec2(floor(world.x), 9.0)) * 6.0 - 2.5;
			if (facing.y > 0.3 && solid < tuft) {
				result = vec4(mixed(p, solid < tuft - 1.5 ? 11 : 10, false), 1.0);
			}
			result = over(result, vec4(tint(top - 0.5, light)));
		} else if (top > 0.5 && solid > 0.0) {
			// --- the ground on top
			result = over(tint(top, light), swell(world, light));
			float hang = facing.y > 0.3 ? hash(vec2(floor(world.x / 2.0), 5.0)) * 1.5 : 0.0;
			bool lit_side = facing.x < -0.3 || facing.y < -0.3;
			if (open < 1.0) {
				result = over(vec4(mixed(p, lit_side ? 6 : 8, false), 1.0), result);
			} else if (open < 2.6 + hang) {
				result = over(vec4(mixed(p, lit_side ? 7 : 6, false), 1.0), result);
			} else if (open < 4.2 + hang) {
				result = over(vec4(mixed(p, 7, false), 0.75), result);
			} else if (open < 12.0) {
				result = over(result, vec4(light, 0.12 * (1.0 - floor(open / 3.0) / 4.0)));
			}
		} else {
			// --- low ground, with the shadow of the hill
			result = over(tint(level, light), swell(world, light));
			vec2 unused;
			float shade = 0.0;
			if (land(q + vec2(-6.0, -9.0), unused, unused).x > level + 0.5) {
				shade = 0.24;
			}
			if (land(q + vec2(-3.0, -4.0), unused, unused).x > level + 0.5) {
				shade = 0.42;
			}
			if (top > 0.5 && solid > -2.0) {
				shade = max(shade, 0.36);
			}
			if (on.z > -0.5 && on.x > 0.0 && on.x < width && on.y > 0.0) {
				result = over(result, slope_light(on, down, light));
			}
			result = over(result, vec4(COLD, shade));
		}
		COLOR = ridge(result, p, world, light);
	}
}
