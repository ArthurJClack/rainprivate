shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Car windows: darker and shinier the flatter you look along them, wet on the outside.
#include "res://src/render/noise.gdshaderinc"
uniform float wetness = 0.45;
uniform float tint = 0.5;
varying vec3 rest;

void vertex() {
	rest = VERTEX;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	float d = length(VERTEX);
	float drops = smoothstep(0.70, 0.80, vnoise(vec2(rest.x * 70.0 + rest.z * 60.0, rest.y * 62.0))) * wetness * fade(d, 1.5, 7.0);
	ALBEDO = mix(vec3(0.012, 0.016, 0.016), vec3(0.25, 0.27, 0.28), drops * 0.35);
	ROUGHNESS = 0.05;
	SPECULAR = 0.7;
	ALPHA = clamp((FRONT_FACING ? tint : tint * 0.35) + rim * 0.5 + drops * 0.16, 0.0, 0.95);
}
