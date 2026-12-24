shader_type spatial;
render_mode cull_disabled;
// Trees: vertex color, darker low down and inside, a little sway.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"

global uniform vec4 air;               // wind to x, wind to z, haze, rain
varying vec3 wp;
uniform float sway = 1.0;
varying float seed;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	seed = h21(mod(floor(at.xz), 128.0));
	float k = max(VERTEX.y - 2.0, 0.0) * 0.004;
	float wind = length(air.xy);
	VERTEX.xz += vec2(sin(TIME * 1.1 + seed * 6.28), cos(TIME * 0.9 + seed * 9.0)) * k * k * sway * (4.0 + wind * 0.55);
	// In a storm the crowns lean away from it and whip.
	VERTEX.xz += air.xy * k * k * sway * wind * (0.10 + 0.05 * sin(TIME * 2.9 + seed * 17.0) + 0.03 * sin(TIME * 6.1 + seed * 5.0 + VERTEX.y * 0.6));
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(vec3(0.75, 0.85, 0.8), vec3(1.35, 1.15, 0.85), seed);
	ALBEDO = mix(ALBEDO, SNOW, snowed(wp, 0.35 + 0.35 * seed + 0.3 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y) * 0.8);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
