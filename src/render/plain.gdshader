shader_type spatial;
// One layer of the road set on anything with UVs in meters: sidewalks, bridge decks, piers.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"
#include "res://src/render/materials.gdshaderinc"
#include "res://src/render/tide.gdshaderinc"

uniform float layer = 3.0;
global uniform float wetness;
uniform float wet_response = 0.5;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = length(VERTEX);
	Mat m = with_grain(mat_at(layer, UV), layer, UV, d);
	float big = vnoise(UV * 0.31) * 0.6 + vnoise(UV * 0.09 + 4.0) * 0.4;
	float wet = wetness * wet_response * smoothstep(0.25, 0.75, big);
	ALBEDO = m.color * (0.30 + 0.26 * big) * COLOR.rgb * (1.0 - 0.45 * wet);
	float soaked = 0.0;
	if (wp.y < sea.y + 0.8) {
		ALBEDO = tidal(ALBEDO, wp.y, big, soaked);
	}
	ALBEDO = mix(ALBEDO, SNOW, snowed(wp, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y));
	ROUGHNESS = mix(m.rough, 0.4 + 0.25 * soaked, max(wet, soaked));
	SPECULAR = 0.3;
	AO = m.ao;
	NORMAL = bumped(NORMAL, m.bump, VERTEX, UV, 1.0);
}
