shader_type spatial;
// Clothes and skin: COLOR = linear color, alpha = weave (1 denim and wool, 0 skin and rubber). UV in m on the cloth.
#include "res://src/render/noise.gdshaderinc"

global uniform float wetness;
uniform float soaks = 0.8;               // how much of it cloth shows
varying vec3 rest;

void vertex() {
	rest = VERTEX;
}

void fragment() {
	float d = length(VERTEX);
	float weave = COLOR.a * fade(d, 0.8, 3.0);
	float folds = vnoise(rest.xy * vec2(22.0, 9.0) + rest.z * 14.0);
	float thread = vnoise(UV * 420.0) * 0.5 + 0.5 * step(0.5, fract((UV.x + UV.y) * 160.0));
	vec3 c = COLOR.rgb * (0.82 + 0.30 * mix(0.5, folds, COLOR.a)) * mix(1.0, 0.8 + 0.4 * thread, weave * 0.6);
	float damp = wetness * soaks * COLOR.a * smoothstep(0.1, 0.9, NORMAL.y + folds * 0.5);
	ALBEDO = c * (1.0 - 0.35 * damp);
	ROUGHNESS = mix(0.55, 0.92, COLOR.a) - 0.25 * damp;
	SPECULAR = 0.25;
}
