shader_type canvas_item;
// Paints the hills of one chunk over the ground (cliffs.gd, D-090). The hill is one smooth
// shape, worked out for each pixel of the art, not a row of tiles:
//   - rock on every side: tall towards you, a band to the east and west, a thin one behind
//   - the light comes from the north-west, so western rock is bright and eastern rock dark,
//     and the hill throws its shadow on the low ground to the south-east
//   - the ground of the hill hangs over the rock with a lit edge
//   - slopes are gaps in the rock where the ground runs down
// The level you stand on keeps its colours; higher is lighter, lower is darker.

uniform sampler2D cells : filter_nearest;     // one texel per tile, see Cliffs._cells_of()
uniform sampler2D rock : filter_nearest, repeat_enable;
uniform sampler2D colours : filter_nearest;
uniform sampler2D marks : filter_nearest;
uniform vec2 origin;          // the chunk in the world, in px, kept small
uniform float look = 0.0;     // the level the player is on
uniform vec2 ramp = vec2(3.0, 2.0);  // tiles across a slope, tiles from its crest to its foot (1 to the north)

const float PAD = 3.0;        // tiles around the chunk in `cells`
const float SIDE = 11.0;      // px of rock on an eastern or western side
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
			vec2 level = vec2(mod(cell.r, 16.0) - (cell.b > 0.5 ? 1.0 : 0.0), cell.g);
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
	for (int x = -1; x < 2; x++) {
		for (int y = -1; y < 2; y++) {
			ivec4 cell = cell_at(p + vec2(float(x), float(y)) * 16.0);
			if (cell.b == 0) {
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

void fragment() {
	vec2 p = floor(UV * 256.0) + 0.5;
	vec2 world = p + origin;
	ivec4 here = cell_at(p);
	if (here.r < 16) {   // nothing but flat ground around
		vec3 light = texelFetch(colours, ivec2(9, here.a / 16), 0).rgb;
		COLOR = tint(float(here.g), light);
	} else {
		vec2 wobble = vec2(noise(world / 9.0), noise(world / 9.0 + 71.0)) * 5.0 - 2.5;
		vec2 q = p + wobble;
		int row = cell_at(p + (vec2(noise(world / 6.0 + 33.0), noise(world / 6.0 + 150.0)) - 0.5) * 7.0).a;
		int ground = row / 16;                   // what grows here decides the edge, the land around the rock
		row = row % 16;
		vec3 light = texelFetch(colours, ivec2(9, ground), 0).rgb;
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
				vec4 mark = texelFetch(marks, ivec2(int(spot.x * 48.0 / width), int(spot.y * 32.0 / down) + ground * 32), 0);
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
			result = vec4(texelFetch(colours, ivec2(int(tone), row), 0).rgb, 1.0);
			// plants and rubble at the foot
			float tuft = hash(vec2(floor(world.x), 9.0)) * 6.0 - 2.5;
			if (facing.y > 0.3 && solid < tuft) {
				result = vec4(texelFetch(colours, ivec2(solid < tuft - 1.5 ? 11 : 10, ground), 0).rgb, 1.0);
			}
			result = over(result, vec4(tint(top - 0.5, light)));
		} else if (top > 0.5 && solid > 0.0) {
			// --- the ground on top
			result = tint(top, light);
			float hang = facing.y > 0.3 ? hash(vec2(floor(world.x / 2.0), 5.0)) * 1.5 : 0.0;
			bool lit_side = facing.x < -0.3 || facing.y < -0.3;
			if (open < 1.0) {
				result = over(vec4(texelFetch(colours, ivec2(lit_side ? 6 : 8, ground), 0).rgb, 1.0), result);
			} else if (open < 2.6 + hang) {
				result = over(vec4(texelFetch(colours, ivec2(lit_side ? 7 : 6, ground), 0).rgb, 1.0), result);
			} else if (open < 4.2 + hang) {
				result = over(vec4(texelFetch(colours, ivec2(7, ground), 0).rgb, 0.75), result);
			} else if (open < 12.0) {
				result = over(result, vec4(light, 0.12 * (1.0 - floor(open / 3.0) / 4.0)));
			}
		} else {
			// --- low ground, with the shadow of the hill
			result = tint(level, light);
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
		COLOR = result;
	}
}
