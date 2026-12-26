#ifndef RAIN_GLASS
#define RAIN_GLASS
// Rain on a pane: drops that sit there, big ones that let go and run, and the beads they leave behind. Needs noise.gdshaderinc.
// Everything gives vec3(which way the surface leans, how much of a drop is here). A drop is a lens: what is behind it stands on its head.

// Drops in a grid `size` m wide; share: of the places that have one, so they come one by one and don't fade in.
vec3 bead(vec2 at, float size, float share, float salt) {
	vec2 cell = floor(at / size);
	if (h21(cell + salt * 17.0) > share) {
		return vec3(0.0);
	}
	vec2 p = fract(at / size) - 0.5 - (vec2(h21(cell + salt * 5.0 + 2.0), h21(cell + salt * 9.0 + 7.0)) - 0.5) * 0.4;
	float big = h21(cell + salt * 3.0 + 1.0);
	p /= 0.09 + 0.20 * big * big;
	p.y *= p.y > 0.0 ? 0.80 : 1.08;      // it hangs
	float r = length(p) * (0.90 + 0.22 * vnoise(at / size * 5.0 + salt));
	return vec3(p * min(r, 1.0), smoothstep(1.0, 0.82, r));
}

vec3 over(vec3 a, vec3 b) {
	return b.z > a.z ? b : a;
}

// One drop to a lane, on its way to smaller y, with a trail. t: s it has been running, go: share of the lanes that have one.
vec3 runner(vec2 at, float wide, float t, float go, float salt) {
	float lane = floor(at.x / wide);
	float h = h21(vec2(lane, salt));
	float s = t * (0.10 + 0.32 * h * h);
	float y = at.y / 0.62 + s + 0.13 * sin(s * 6.2832 + h * 40.0) + h * 7.0;       // it stops, gathers, and goes on
	float id = floor(y);
	if (h21(vec2(lane + salt * 3.0, id)) > go) {
		return vec3(0.0);
	}
	float up = fract(y) * 0.62;           // m above the end of its stretch
	float x = (fract(at.x / wide) - 0.5) * wide + (vnoise(vec2(at.y * 26.0, lane + salt)) - 0.5) * wide * 0.42;
	float big = 0.0030 + 0.0024 * h21(vec2(id, lane));
	vec2 p = vec2(x, up - 0.014) / vec2(big, big * (up > 0.014 ? 1.9 : 1.15));
	float r = length(p);
	vec3 head = vec3(p * min(r, 1.0), smoothstep(1.0, 0.82, r));
	float behind = up - 0.014;
	float thin = big * mix(0.75, 0.25, smoothstep(0.0, 0.40, behind)) * (0.55 + 0.9 * vnoise(vec2(at.y * 170.0, lane)));
	float line = step(0.0, behind) * (1.0 - smoothstep(0.30, 0.55, behind)) * smoothstep(1.0, 0.7, abs(x) / thin);
	line *= mix(1.0, smoothstep(0.35, 0.5, vnoise(vec2(at.y * 95.0, lane + 9.0))), smoothstep(0.02, 0.12, behind));   // it breaks up into beads
	return over(head, vec3(x / thin, 0.25, line * 0.85));
}

// All of it on a pane. on: m across and up, wet: how wet the world is, rain: how much comes down, t: s, near: m away.
vec3 rain_on_glass(vec2 on, float wet, float rain, float t, float near) {
	float full = smoothstep(0.02, 0.6, wet);
	vec3 o = bead(on, 0.034, 0.30 * full, 1.0);
	if (near < 6.0) {
		o = over(o, bead(on + 3.7, 0.016, 0.42 * full, 2.0));
	}
	if (near < 2.2) {
		vec3 fine = bead(on + 9.1, 0.0065, 0.55 * full, 4.0);
		o = over(o, vec3(fine.xy, fine.z * (1.0 - smoothstep(1.2, 2.2, near))));
	}
	float go = max(rain, 0.12 * full) * 0.85;
	o = over(o, runner(on, 0.041, t, go * 0.8, 3.0));
	o = over(o, runner(on + 5.3, 0.067, t * 1.25, go * 0.7, 11.0));
	return o;
}
#endif
