shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Clouds and stars on a dome round the camera. src/view/sky.gd says how much of it and what color.
// Two decks: heaps with a lit side and a dark belly, and thin streaks of ice far above them.

uniform sampler2D puffs : repeat_enable, filter_linear_mipmap;
uniform float cover = 0.5;             // 0 none .. 1 closed
uniform vec3 bright = vec3(0.8);
uniform vec3 shade = vec3(0.5);
uniform vec2 drift = vec2(0.0);
uniform vec3 mist = vec3(0.6);         // what lies between us and the horizon
uniform float misty = 0.0;
uniform float stars = 0.0;
uniform vec3 sun = vec3(0.0, 1.0, 0.0);  // where the light comes from
uniform vec3 glow = vec3(0.0);           // what of it shines through thin cloud
varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

float star(vec3 d) {
	vec3 p = d * 210.0;
	vec3 i = floor(p);
	vec3 q = fract(i * 0.1031);
	q += dot(q, q.yzx + 33.33);
	float h = fract((q.x + q.y) * q.z);
	return step(0.9965, h) * smoothstep(0.5, 0.1, length(fract(p) - 0.5)) * (0.3 + 0.7 * fract(h * 7919.0));
}

// How much cloud there is: big heaps first, then what frays their edges.
float heap(vec2 uv) {
	float big = texture(puffs, uv * 0.55 + drift * 0.8).r;
	float mid = texture(puffs, uv * 1.3 + drift + 0.21).r;
	float fine = texture(puffs, uv * 4.1 + drift * 1.5 + 0.37).r;
	return big * 0.46 + mid * 0.38 + fine * 0.16;
}

void fragment() {
	vec3 d = normalize(dir);
	vec2 uv = d.xz / (max(d.y, 0.0) + 0.16) * 0.11;
	float n = heap(uv);
	float edge = mix(0.66, 0.06, cover);
	float thick = smoothstep(edge, edge + mix(0.13, 0.34, cover), n);
	float low = smoothstep(-0.02, 0.10, d.y);
	// Toward the sun there is less cloud in the way, so that side is bright.
	float ahead = heap(uv + sun.xz * 0.022);
	float side = clamp(0.5 + (n - ahead) * 5.0, 0.0, 1.0);
	float belly = smoothstep(edge + 0.05, edge + mix(0.30, 0.80, cover), n);
	float dark = clamp(belly * 0.75 + (0.5 - side) * 0.9 + 0.1, 0.0, 1.0);
	// A closed sky has holes that are nearly through and folds that hang low.
	float fold = smoothstep(0.30, 0.70, n);
	vec3 c = mix(bright, shade, dark) * mix(1.0, mix(1.22, 0.74, fold), smoothstep(0.6, 0.95, cover));
	float near = max(dot(d, sun), 0.0);
	float rim = pow(near, 10.0) * (1.0 - belly * 0.7) + pow(near, 90.0) * (1.0 - belly);
	c += glow * rim;
	float a = thick * low;
	// Ice, combed out by the wind up there.
	vec2 streak = vec2(uv.x * 0.8 + uv.y * 0.6, (uv.y * 0.8 - uv.x * 0.6) * 4.5);
	float ice = texture(puffs, streak * 0.7 + drift * 0.3 + 0.6).r * texture(puffs, uv * 0.6 + drift * 0.3).r;
	float thin = smoothstep(0.20, 0.50, ice) * 0.5 * low * (1.0 - a);
	c = mix(bright + glow * rim, c, a / max(a + thin, 0.001));
	a += thin;
	float veil = misty * mix(1.0 - smoothstep(0.0, 0.45, d.y), 1.0, smoothstep(0.7, 1.0, misty));
	veil = max(veil, (1.0 - smoothstep(0.11, 0.32, d.y)) * smoothstep(0.03, 0.25, misty));      // as thick as on the mountains
	// Rain hides the shape of the clouds, not that some hang lower than others.
	c = mix(c, mist * mix(1.0, mix(1.20, 0.72, fold), smoothstep(0.06, 0.5, d.y) * 0.8), veil);
	a = max(a, veil);
	float s = star(d) * stars * (1.0 - a) * smoothstep(0.02, 0.25, d.y);
	ALBEDO = mix(c, vec3(0.9, 0.95, 1.0), clamp(s * 4.0, 0.0, 1.0));
	ALPHA = max(a, s);
}
