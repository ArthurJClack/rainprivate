shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Smoke, dust and fireballs: one square each that faces us, sorted from far to near (src/view/gun_view.gd). COLOR = linear
// color and how thick it is, INSTANCE_CUSTOM: x = 1 burns, y = seed, z = how much of its life is over.
#include "res://src/render/noise.gdshaderinc"

varying flat vec4 info;
varying flat vec4 tint;

void vertex() {
	info = INSTANCE_CUSTOM;
	tint = COLOR;
}

void fragment() {
	// Turned by its seed, and slowly rolling: no two look alike.
	float a = info.y * 6.2831 + info.z * (info.y - 0.5) * 1.6;
	vec2 p = UV * 2.0 - 1.0;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p + info.y * 41.0;
	float n = vnoise(q * 1.7) * 0.5 + vnoise(q * 3.9 - info.z * 1.2) * 0.32 + vnoise(q * 8.5 + info.z * 2.0) * 0.18;
	float thick = 1.0 - smoothstep(0.30, 0.98, length(p) + (n - 0.5) * 0.85);
	thick *= smoothstep(0.0, 0.35, n + 0.35 - info.z * 0.45);      // it tears as it thins
	// A fireball: white in the middle, orange, then soot with the last glow in its folds.
	float heat = clamp(1.25 - info.z * 1.5 + (n - 0.5) * 1.6 - length(p) * 0.35, 0.0, 1.0);
	vec3 fire = mix(vec3(0.05, 0.004, 0.0), vec3(1.3, 0.26, 0.02), smoothstep(0.1, 0.55, heat));
	fire = mix(fire, vec3(2.2, 1.35, 0.42), smoothstep(0.6, 1.0, heat));
	vec3 soot = mix(tint.rgb, vec3(0.03), info.x);
	ALPHA = clamp(thick * tint.a, 0.0, 1.0);
	// The side toward the light, and the folds: without them thick smoke is a hole in the picture.
	float lit = clamp(0.5 - p.y * 0.45 + (n - 0.5) * 1.6, 0.0, 1.0);
	ALBEDO = soot * (0.55 + 1.35 * lit * lit) + vec3(0.030, 0.029, 0.028) * lit * (1.0 - info.x);
	EMISSION = fire * info.x;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz * 0.8 + vec3(p * vec2(0.8, -0.8), 0.5));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
