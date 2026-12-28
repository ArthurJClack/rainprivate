// Value noise shared by the world shaders.
float h21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// The same with a lattice that repeats every 256 points: src/world/underfoot.gd works it out too, for the wheels.
float wnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec2 a = mod(i, 256.0);
	vec2 b = mod(i + 1.0, 256.0);
	return mix(mix(h21(a), h21(vec2(b.x, a.y)), f.x), mix(h21(vec2(a.x, b.y)), h21(b), f.x), f.y);
}

// Fine detail fades out with distance instead of shimmering.
float fade(float dist, float from, float to) {
	return 1.0 - smoothstep(from, to, dist);
}

// A crack in something poured: 0 in the middle of one, about 0.5 far from any. They run between fields of p's units, meet in corners
// and wander on the way, which the edge of a vnoise never does: that one closes in loops, like something scribbled on the floor.
float cracks(vec2 p) {
	p += vec2(vnoise(p * 3.1), vnoise(p * 3.1 + 31.0)) * 0.22 + vec2(vnoise(p * 13.0), vnoise(p * 13.0 + 57.0)) * 0.045;
	vec2 id = floor(p);
	vec2 f = p - id;
	vec2 to = vec2(8.0);
	float best = 64.0;
	for (int k = 0; k < 9; k++) {
		vec2 o = vec2(float(k % 3) - 1.0, float(k / 3) - 1.0);
		vec2 r = o + vec2(h21(id + o), h21(id + o + 71.0)) - f;
		float l = dot(r, r);
		if (l < best) {
			best = l;
			to = r;
		}
	}
	float edge = 8.0;
	for (int k = 0; k < 9; k++) {
		vec2 o = vec2(float(k % 3) - 1.0, float(k / 3) - 1.0);
		vec2 r = o + vec2(h21(id + o), h21(id + o + 71.0)) - f;
		vec2 way = r - to;
		if (dot(way, way) > 0.00001) {
			edge = min(edge, dot(0.5 * (to + r), normalize(way)));
		}
	}
	return edge;
}
