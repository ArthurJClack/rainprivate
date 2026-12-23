shader_type spatial;
// Terrain: the baked surface color (linear, in COLOR; alpha = how grassy) broken up by noise.
// The noise repeats every 128 m on purpose: the floating origin moves by whole cells, so the pattern never slides.
#include "res://src/render/noise.gdshaderinc"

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

void fragment() {
	float d = length(VERTEX);
	float big = tiled(wp.xz, 11.0) * 0.6 + tiled(wp.xz, 29.0) * 0.4;
	float mid = tiled(wp.xz, 97.0);
	float fine = mix(0.5, tiled(wp.xz, 733.0), fade(d, 15.0, 70.0));
	vec3 c = COLOR.rgb;
	vec3 dry = c * vec3(1.35, 1.18, 0.80);
	c = mix(c, dry, COLOR.a * smoothstep(0.45, 0.75, big) * 0.7);
	c *= 0.72 + 0.28 * big + 0.22 * mid + 0.22 * fine;
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
