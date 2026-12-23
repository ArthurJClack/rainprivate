shader_type spatial;
// Stand-in water for the sea, ponds and creeks: ripples and sky reflection. The real sea is package 1.17.
#include "res://src/render/noise.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.055, 0.11, 0.125);
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float waves(vec2 p) {
	return vnoise(p * 0.22 + TIME * vec2(0.10, 0.06)) * 1.4 + vnoise(p * 0.7 - TIME * vec2(0.18, 0.11)) * 0.6 + vnoise(p * 2.3 + TIME * 0.5) * 0.2;
}

void fragment() {
	float d = length(VERTEX);
	vec2 p = mod(wp.xz, 4096.0);
	float k = fade(d, 30.0, 900.0);
	float h = waves(p);
	vec3 n = normalize(vec3((h - waves(p + vec2(0.35, 0.0))) * k * 0.9, 1.0, (h - waves(p + vec2(0.0, 0.35))) * k * 0.9));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = deep;
	ROUGHNESS = mix(0.35, 0.16, k);
	SPECULAR = 0.45;
}
