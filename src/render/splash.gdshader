shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Where drops land. COLOR as in rain.gdshader. `roofs` says how high it is there and what it is: 0 hard (a crown of spray and a
// blot that spreads), 1 soft (hardly anything), 2 water (a ring that travels, and a jet in its middle). With `given` they land on
// what moves instead, on cars: `hits` = where, and how far each splash has come (1: over).

const float SIZE = 18.0;
uniform sampler2D roofs : filter_nearest, repeat_enable;
uniform vec3 eye;
uniform float amount = 0.0;
uniform vec3 tone = vec3(0.6);
uniform bool given = false;
uniform vec4 hits[48];
varying float age;
varying flat float stands;             // 1: spray that stands up, 0: lies flat
varying flat float kind;
varying flat float seed;
varying float near;

float h(float n) {
	return fract(sin(n * 91.345) * 4375.85);
}

void vertex() {
	int number = VERTEX_ID / 4;
	stands = float(number & 1);
	seed = fract(COLOR.b * 7.7);
	vec3 at;
	bool gone = false;
	kind = 0.0;
	if (given) {
		vec4 s = hits[(number / 2) % 48];
		at = s.xyz;
		age = s.w;
		gone = age >= 1.0 || number >= 96;
	} else {
		float turn_ = TIME * (3.4 + 1.2 * COLOR.b) + COLOR.a * 700.0;
		age = fract(turn_);
		float turn = mod(floor(turn_), 64.0);
		vec2 p = vec2(h(COLOR.r * 13.0 + turn), h(COLOR.g * 17.0 + turn * 1.7)) * SIZE;
		p = mod(p - eye.xz, SIZE) - SIZE * 0.5 + eye.xz;
		vec2 t = texelFetch(roofs, ivec2(mod(floor(p), 32.0)), 0).rg;
		at = vec3(p.x, t.r, p.y);
		kind = t.g;
		gone = fract(COLOR.a * 331.0) > amount || t.r < -500.0;
	}
	bool water = kind > 1.5;
	bool soft = kind > 0.5 && !water;
	float big = 0.6 + 0.8 * seed * seed;
	float dist = length(at - eye);
	if (stands > 0.5) {
		vec3 side = normalize(vec3(at.z - eye.z, 0.0, eye.x - at.x) + 1e-5);
		float tall = (given ? 0.050 : (water ? 0.085 : (soft ? 0.022 : 0.060))) * big;
		VERTEX = at + side * (UV.x * 2.0 - 1.0) * tall * 0.9 + vec3(0.0, UV.y * tall * 1.25 + 0.004, 0.0);
		near = 1.0 - smoothstep(6.0, 9.0, dist);
	} else {
		float r = water ? 0.03 + 0.16 * age : (0.008 + 0.028 * sqrt(age)) * big;
		VERTEX = at + vec3(UV.x * 2.0 - 1.0, 0.0, UV.y * 2.0 - 1.0) * r + vec3(0.0, 0.022, 0.0);
		near = (1.0 - smoothstep(6.0, 9.0, dist)) * (soft || given ? 0.0 : 1.0);
	}
	near *= smoothstep(0.3, 0.9, dist);
	if (gone || near <= 0.0) {
		VERTEX = vec3(0.0, -9999.0, 0.0);
	}
}

void fragment() {
	float a;
	if (stands > 0.5) {
		// Droplets thrown up and out, each on its own arc.
		vec2 p = vec2(UV.x * 2.0 - 1.0, UV.y);
		float t = age * 1.7;
		a = 0.0;
		for (int i = 0; i < 6; i++) {
			float out_ = h(seed + float(i) * 1.3) * 2.0 - 1.0;
			float up = 0.35 + 0.65 * h(seed * 3.0 + float(i) * 1.7);
			vec2 q = vec2(out_ * t * 0.62, up * 4.0 * t * 0.55 * (1.0 - t * 0.55 / 0.95));
			a = max(a, smoothstep(0.075, 0.02, length((p - q) * vec2(1.0, 0.55))) * (0.4 + 0.6 * h(seed * 5.0 + float(i))));
		}
		a = max(a, smoothstep(0.07, 0.0, abs(p.x)) * smoothstep(0.55 * (1.0 - age), 0.0, p.y) * 0.8 * (1.0 - age));      // the jet in the middle
		a *= smoothstep(1.0, 0.5, age) * 0.75;
	} else {
		float r = length(UV * 2.0 - 1.0);
		a = kind > 1.5 ? smoothstep(0.6, 0.85, r) * smoothstep(1.0, 0.88, r) * (1.0 - age) * 0.5 : smoothstep(1.0, 0.3, r) * (1.0 - age) * 0.22;
	}
	ALBEDO = tone;
	ALPHA = a * near;
}
