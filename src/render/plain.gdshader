shader_type spatial;
// One layer of the road set on anything with UVs in meters: sidewalks, bridge decks, piers.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"
#include "res://src/render/materials.gdshaderinc"
#include "res://src/render/tide.gdshaderinc"
#include "res://src/render/lamp_mirror.gdshaderinc"

uniform float layer = 3.0;
global uniform float wetness;
global uniform vec4 air;               // wind to x, wind to z, haze, rain
uniform float wet_response = 0.5;

varying vec3 wp;
varying flat float open;               // 0 under a roof, where neither rain nor snow gets to: UV2.y = -1

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	open = step(-0.5, UV2.y);
}

void fragment() {
	float d = length(VERTEX);
	Mat m = with_grain(mat_at(layer, UV), layer, UV, d);
	float big = vnoise(UV * 0.31) * 0.6 + vnoise(UV * 0.09 + 4.0) * 0.4;
	float wet = wetness * wet_response * open * smoothstep(0.25, 0.75, big);
	ALBEDO = m.color * (0.30 + 0.26 * big) * COLOR.rgb * (1.0 - 0.45 * wet);
	float soaked = 0.0;
	if (wp.y < sea.y + 0.8 && open > 0.5) {
		ALBEDO = tidal(ALBEDO, wp.y, big, soaked);
	}
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float white = snowed(wp, up) * open;
	ALBEDO = mix(ALBEDO, snow_at(wp, d), white);
	EMISSION = lamp_mirror(wp, CAMERA_POSITION_WORLD, wet * 1.6 * step(0.9, up) * (1.0 - white) * (0.4 + 0.9 * m.height), 0.0, m.bump * 0.05, air.w);
	ROUGHNESS = mix(m.rough, 0.4 + 0.25 * soaked, max(wet, soaked));
	SPECULAR = 0.3;
	AO = m.ao;
	NORMAL = bumped(NORMAL, mix(m.bump, snow_slope(wp, d), white), VERTEX, UV, 1.0);
}
