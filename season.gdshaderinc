// What the seasons do to everything green (seasons.gd, D-162). Art is drawn for summer. Only
// green pixels change, so trunks, berries, flowers, sand and rock stay as they are, and where
// two kinds of ground run into each other the change fades with the green.

global uniform vec4 season;   // how much of it is spring, summer, autumn and winter; adds up to 1

float season_hash(vec2 p) {
	vec3 q = fract(mod(p, 1024.0).xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float season_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(season_hash(i), season_hash(i + vec2(1, 0)), f.x), mix(season_hash(i + vec2(0, 1)), season_hash(i + vec2(1, 1)), f.x), f.y);
}

float season_green(vec3 c) {
	return smoothstep(0.02, 0.12, c.g - c.b) * smoothstep(-0.05, 0.02, c.g - c.r);
}

vec3 season_ground(vec3 c, vec2 world) {
	float green = season_green(c);
	if (green <= 0.0 || season.y >= 1.0) {
		return c;
	}
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	vec2 p = floor(world);
	vec2 spot = floor(p / 2.0);
	float one = season_hash(spot + 3.0);
	vec3 result = c * season.y;
	if (season.x > 0.0) {
		vec3 fresh = c * vec3(0.94, 1.07, 0.92);
		float meadow = season_noise(p / 40.0 + 60.0);
		if (one > 1.0 - 0.035 * smoothstep(0.45, 0.8, meadow)) {   // patches of little flowers
			fresh = season_hash(spot + 8.0) > 0.5 ? vec3(0.98, 0.78, 0.86) : vec3(0.98, 0.97, 0.90);
		}
		result += fresh * season.x;
	}
	if (season.z > 0.0) {
		vec3 dry = l * mix(vec3(1.24, 0.98, 0.46), vec3(1.16, 0.80, 0.42), season_noise(p / 46.0 + 9.0));
		float fallen = season_noise(p / 30.0 + 20.0);
		if (one > 1.0 - 0.055 * smoothstep(0.4, 0.8, fallen)) {    // leaves that came down
			float kind = season_hash(spot + 5.0);
			dry = kind < 0.4 ? vec3(0.80, 0.34, 0.14) : kind < 0.75 ? vec3(0.88, 0.58, 0.18) : vec3(0.58, 0.24, 0.14);
		}
		result += dry * season.z;
	}
	if (season.w > 0.0) {
		float deep = season_noise(p / 36.0 + 40.0) * 0.6 + season_noise(p / 12.0) * 0.4;
		vec3 snow = mix(vec3(0.70, 0.78, 0.90), vec3(0.92, 0.96, 1.0), smoothstep(0.18, 0.60, l));
		vec3 bare = l * vec3(1.06, 1.0, 0.74);
		float lies = smoothstep(0.27, 0.36, deep);
		vec3 cold = mix(bare, snow, lies);
		cold = lies > 0.05 && lies < 0.6 ? mix(cold, vec3(0.62, 0.70, 0.82), 0.35) : cold;   // the edge of the snow
		result += cold * season.w;
	}
	return mix(c, result, green);
}

// `own` is a number from 0 to 1 that every plant has for itself.
vec3 season_plant(vec3 c, float own, bool evergreen, bool tree) {
	float green = season_green(c);
	if (green <= 0.0 || season.y >= 1.0) {
		return c;
	}
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 result = c * season.y;
	vec3 fresh = c * vec3(1.0, 1.08, 0.9);
	if (tree && !evergreen && own > 0.62) {        // in blossom
		fresh = mix(fresh, mix(vec3(0.74, 0.36, 0.50), vec3(1.0, 0.86, 0.90), smoothstep(0.34, 0.62, l)), smoothstep(0.30, 0.42, l));
	}
	result += fresh * season.x;
	vec3 turned = c;
	if (!evergreen) {
		vec3 tone = own < 0.28 ? vec3(1.62, 0.50, 0.24) : own < 0.58 ? vec3(1.72, 0.84, 0.22) : own < 0.84 ? vec3(1.62, 1.20, 0.28) : vec3(1.18, 1.02, 0.34);
		turned = min(vec3(1.0), tone * (l * 1.05 + 0.02));
		turned = mix(turned, tone * 0.5 * l + vec3(0.10, 0.02, 0.05), 1.0 - smoothstep(0.10, 0.24, l));
	}
	result += turned * season.z;
	vec3 cold = mix(c * vec3(0.80, 0.84, 0.95), vec3(0.72, 0.82, 0.93), smoothstep(0.36, 0.46, l));
	cold = mix(cold, vec3(0.95, 0.98, 1.0), smoothstep(0.48, 0.58, l));
	result += cold * season.w;
	return mix(c, result, green);
}
