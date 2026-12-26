#ifndef DROPS
#define DROPS
// What falling rain does to things, for every shader that gets wet: who is under a roof, rings on standing water, water that
// runs down a wall. Needs noise.gdshaderinc before it. docs/systems/weather.md, "Rain on things"
global uniform sampler2D overhead;     // 32 x 32 m round the camera: how high the first thing under the sky is (src/view/rain.gd)

// 0: something keeps the rain off p, 1: it gets wet. Only known close by; farther out all is wet. wind: air.xy.
float open_sky(vec3 p, vec3 eye, vec2 wind) {
	float known = 1.0 - smoothstep(10.0, 14.5, max(abs(p.x - eye.x), abs(p.z - eye.z)));
	if (known <= 0.0) {
		return 1.0;
	}
	// It comes in at a slant, and nobody can draw a line where it ends.
	vec2 q = p.xz - wind * 0.13 + (vnoise(mod(p.xz, 256.0) * 2.7) - 0.5) * 0.6 - 0.5;
	ivec2 i = ivec2(mod(floor(q), 32.0));
	ivec2 j = ivec2(mod(floor(q) + 1.0, 32.0));
	vec2 f = fract(q);
	vec4 h = vec4(texelFetch(overhead, i, 0).r, texelFetch(overhead, ivec2(j.x, i.y), 0).r,
			texelFetch(overhead, ivec2(i.x, j.y), 0).r, texelFetch(overhead, j, 0).r);
	h = step(vec4(p.y + 1.2), h);
	return 1.0 - known * smoothstep(0.35, 0.65, mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y));
}

// The slope of water that drops land in: rings that open, cross and fade. much: the rain, 0 .. 1.
vec2 rain_rings(vec2 p, float time, float much) {
	vec2 o = vec2(0.0);
	for (int k = 0; k < 3; k++) {
		vec2 q = p * (k == 0 ? 2.9 : (k == 1 ? 4.3 : 6.7)) + float(k) * 7.3;
		vec2 id = floor(q);
		float t = time * (1.5 + 0.4 * float(k)) + h21(id) * 9.0;
		float turn = mod(floor(t), 64.0);
		if (h21(id + turn + 3.0) > much * 0.9 + 0.08) {
			continue;
		}
		vec2 to = fract(q) - 0.3 - 0.4 * vec2(h21(id + turn), h21(id + turn + 31.0));
		float r = length(to);
		float age = fract(t);
		float ring = (r - age * 0.30) * 34.0;
		o += to / max(r, 0.01) * sin(clamp(ring, -6.28, 3.14)) * (1.0 - age) * (1.0 - age) * smoothstep(0.02, 0.10, r) * smoothstep(0.0, 0.12, age);
	}
	return o;
}

// Water on its way down something upright. p: m along it and up. x: how wet that streak is, y: a bright bead on its way.
vec2 running(vec2 p, float time, float rain) {
	float wide = vnoise(vec2(p.x * 2.3, p.y * 0.13)) * 0.6 + vnoise(vec2(p.x * 9.0, p.y * 0.35 + 5.0)) * 0.4;
	float lane = floor(p.x / 0.07);
	float fall = p.y * 1.4 + time * (0.8 + 0.9 * h21(vec2(lane, 4.0)));
	float mid = abs(fract(p.x / 0.07) - 0.5 + (vnoise(vec2(p.y * 9.0, lane)) - 0.5) * 0.5) * 0.07;
	float f = fract(fall);
	float goes = step(h21(vec2(lane, floor(fall))), 0.45 * rain);
	return vec2(wide, smoothstep(0.006, 0.002, mid) * smoothstep(0.0, 0.02, f) * smoothstep(0.35, 0.03, f) * goes);
}
#endif
