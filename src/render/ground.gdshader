shader_type spatial;
// Terrain. What it is made of comes from the bake: UV = (grass, forest floor), UV2 = (sand, rock), the rest is mud, or gravel where COLOR.a says so.
// The two strongest get drawn, and the higher one of them wins at the seam, so grass grows between stones.
// Every pattern repeats within 128 m on purpose: the floating origin moves by whole cells, so nothing ever slides.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"
#include "res://src/render/materials.gdshaderinc"
#include "res://src/render/tide.gdshaderinc"

#include "res://src/render/drops.gdshaderinc"
global uniform float wetness;
global uniform float pools;
global uniform vec4 air;               // wind to x, wind to z, haze, rain
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float tiled(vec2 p, float per) {       // per = noise cells in 128 m, a whole number
	vec2 q = mod(p / 128.0, 1.0) * per;
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(mod(i + vec2(1.0, 0.0), per)), f.x), mix(h21(mod(i + vec2(0.0, 1.0), per)), h21(mod(i + vec2(1.0, 1.0), per)), f.x), f.y);
}

Mat ground(float layer, vec2 p, float d) {
	Mat m = with_grain(mat_at(layer, p), layer, p, d);
	// Farther out the same texture eight times as big takes over, or the tiles would show.
	float far = smoothstep(12.0, 70.0, d);
	if (far > 0.0) {
		vec3 c = texture(tex_c, vec3(p.yx * TILE / 8.0, layer)).rgb;
		m.color = mix(m.color, mix(c, m.color, 0.35), far);
		m.bump *= 1.0 - far * 0.6;
	}
	if (layer > 4.5) {                 // washed gray, and no blotches as large as houses
		m.color = mix(vec3(dot(m.color, vec3(0.3, 0.6, 0.1))), m.color, 0.45);
		m.color = mix(m.color, vec3(0.150, 0.142, 0.126), 0.25 + 0.5 * far);
	}
	return m;
}

void fragment() {
	float d = length(VERTEX);
	float w[5] = float[5](UV.x, UV.y, UV2.x, UV2.y, max(1.0 - UV.x - UV.y - UV2.x - UV2.y, 0.0));
	float stony = w[4] > 0.02 ? clamp((COLOR.a - w[0] - 0.6 * w[1]) / (0.3 * w[4]), 0.0, 1.0) : 0.0;      // how much of the rest is gravel
	int a = 0;
	for (int i = 1; i < 5; i++) {
		if (w[i] > w[a]) { a = i; }
	}
	int b = a == 0 ? 1 : 0;
	for (int i = 0; i < 5; i++) {
		if (i != a && w[i] > w[b]) { b = i; }
	}
	vec2 p = mod(wp.xz, 128.0);
	float rest = stony > 0.5 ? 5.0 : 4.0;
	Mat m = ground(a == 4 ? rest : float(a), p, d);
	if (w[b] > 0.02) {
		Mat n = ground(b == 4 ? rest : float(b), p, d);
		float edge = (w[b] - w[a]) * 1.6 + (n.height - m.height) * 0.8 + (tiled(wp.xz, 61.0) - 0.5) * 0.5;
		m = mix_mat(m, n, smoothstep(-0.25, 0.25, edge));
	}
	float big = tiled(wp.xz, 11.0) * 0.6 + tiled(wp.xz, 29.0) * 0.4;
	vec3 c = m.color * (0.34 + 0.26 * big) * (1.0 + 0.5 * w[4] * stony);
	c = mix(c, c * vec3(1.18, 1.02, 0.80), UV.x * smoothstep(0.45, 0.75, big) * 0.7);       // dry patches in the grass
	float white = snowed(wp, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	float soaked = 0.0;
	if (wp.y < sea.y + 0.8) {
		c = mix(c, tidal(c, wp.y, big, soaked), 0.7);
	}
	// Bare earth turns to mud and holds puddles in its hollows; grass only gets darker and glistens, blade by blade.
	float open = wetness > 0.03 ? open_sky(wp, CAMERA_POSITION_WORLD, air.xy) : 1.0;
	float wet = wetness * mix(0.1, 1.0, open);
	float bare = clamp(w[4] + 0.5 * w[1] + 0.3 * w[2], 0.0, 1.0);
	float flat_ = smoothstep(0.93, 0.99, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	float puddle = 0.0;
	if (bare > 0.05 && pools > 0.02 && d < 90.0) {
		puddle = smoothstep(0.60, 0.68, tiled(wp.xz, 83.0) * 0.6 + tiled(wp.xz, 211.0) * 0.25 + (1.0 - m.height) * 0.25 + 0.16 * pools - 0.12 - 0.17 * stony) * smoothstep(0.35, 0.7, bare) * flat_ * open * fade(d, 50.0, 90.0);
	}
	float glint = (w[0] + 0.6 * w[1]) * wet * smoothstep(0.45, 0.8, m.height) * fade(d, 6.0, 26.0);
	vec2 rings = vec2(0.0);
	if (puddle > 0.05 && air.w > 0.02 && d < 18.0) {
		rings = rain_rings(p, TIME, air.w * open) * fade(d, 8.0, 18.0) * puddle;
	}
	ALBEDO = mix(c * (1.0 - mix(0.25, 0.42, bare) * max(wet, soaked)) * (1.0 - 0.4 * puddle), snow_at(wp, d) * (0.85 + 0.15 * m.height), white);
	ROUGHNESS = mix(mix(mix(mix(m.rough, 0.6, max(soaked, wet * bare)), 0.32, glint), 0.06, puddle), 0.85, white);
	SPECULAR = mix(0.2, 0.32, max(glint, puddle) * (1.0 - white));
	m.bump *= 1.0 - puddle * (1.0 - white);
	AO = m.ao;
	NORMAL = bumped(NORMAL, mix(vec2(m.bump.x, -m.bump.y), snow_slope(wp, d), white * 0.8), VERTEX, vec2(wp.x, -wp.z), 1.0);
	NORMAL = bumped(NORMAL, rings * 0.2 * (1.0 - white), VERTEX, wp.xz, 1.0);
}
