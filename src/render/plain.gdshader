shader_type spatial;
// One layer of the road set on anything with UVs in meters: sidewalks, bridge decks, piers.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"
#include "res://src/render/materials.gdshaderinc"
#include "res://src/render/tide.gdshaderinc"
#include "res://src/render/lamp_mirror.gdshaderinc"
#include "res://src/render/drops.gdshaderinc"

uniform float layer = 3.0;
uniform bool laid = false;             // planks
global uniform float wetness;
global uniform vec4 air;               // wind to x, wind to z, haze, rain
uniform float wet_response = 0.5;

varying vec3 wp;
varying flat float outside;               // 0 under a roof, where neither rain nor snow gets to: UV2.y = -1

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	outside = step(-0.5, UV2.y);
}

void fragment() {
	float d = length(VERTEX);
	Mat m = laid ? with_grit(mat_at(layer, UV), UV, d) : with_grain(mat_at(layer, UV), layer, UV, d);
	float big = vnoise(UV * 0.31) * 0.6 + vnoise(UV * 0.09 + 4.0) * 0.4;
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float open = outside * (wetness > 0.03 ? open_sky(wp, CAMERA_POSITION_WORLD, air.xy) : 1.0);
	float falling = air.w * open * step(0.7, up);
	// Wood and concrete drink it: darker first, and only what they can't take stands on them and shines.
	float wet = wetness * min(wet_response * 1.5, 1.0) * mix(smoothstep(0.25, 0.75, big), 1.0, wetness * 0.7) * mix(0.08 * outside, 1.0, open);
	float film = wet * step(0.7, up) * smoothstep(0.45, 0.85, big * 0.5 + (1.0 - m.height) * 0.6 + 0.35 * falling);
	vec2 rings = falling > 0.02 && d < 18.0 && film > 0.05 ? rain_rings(mod(wp.xz, 256.0), TIME, falling) * fade(d, 8.0, 18.0) : vec2(0.0);
	ALBEDO = m.color * (0.30 + 0.26 * big) * COLOR.rgb * (1.0 - 0.45 * wet);
	float soaked = 0.0;
	if (wp.y < sea.y + 0.8 && outside > 0.5) {
		ALBEDO = tidal(ALBEDO, wp.y, big, soaked);
	}
	float white = snowed(wp, up) * outside;
	ALBEDO = mix(ALBEDO, snow_at(wp, d), white);
	EMISSION = lamp_mirror(wp, CAMERA_POSITION_WORLD, wet * 1.6 * step(0.9, up) * (1.0 - white) * (0.4 + 0.9 * m.height), film * 0.35, mix(m.bump, rings, film) * 0.05, falling);
	ROUGHNESS = mix(mix(m.rough, 0.45 + 0.2 * soaked, max(wet, soaked)), 0.24, film * (1.0 - white));
	SPECULAR = 0.3;
	AO = m.ao;
	NORMAL = bumped(NORMAL, mix(m.bump * (1.0 - 0.7 * film), snow_slope(wp, d), white), VERTEX, UV, 1.0);
	NORMAL = bumped(NORMAL, rings * 0.10 * film * film * (1.0 - white), VERTEX, wp.xz, 1.0);
}
