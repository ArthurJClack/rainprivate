shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Foam behind a boat (src/view/skiffs_view.gd, boats_view.gd, ferry_view.gd). COLOR.a = how much of it is left: it doesn't fade like a
// picture, it is eaten from its holes until only threads swim there. UV = m across and along the way, UV2.x = 1 for what is in the air.
#include "res://src/render/noise.gdshaderinc"

void fragment() {
	float d = length(VERTEX);
	float left = clamp(COLOR.a, 0.0, 1.0);
	float air = UV2.x;
	vec2 p = UV + vec2(vnoise(UV * 1.3 + TIME * 0.12), vnoise(UV * 1.3 + 40.0 - TIME * 0.10)) * 0.35;
	float big = vnoise(p * vec2(0.9, 0.55));
	// Threads between bubbles, large ones and small ones.
	float a = 1.0 - abs(vnoise(p * 2.6) * 2.0 - 1.0);
	float b = 1.0 - abs(vnoise(p * 6.5 + 13.0) * 2.0 - 1.0);
	float c = vnoise(p * 19.0);
	float near = fade(d, 25.0, 90.0);
	float lace = mix(0.5, a * 0.42 + b * 0.30 + c * 0.16 + big * 0.24, mix(0.45, 1.0, near));
	float eaten = 1.02 - left * 0.60;
	float on = smoothstep(eaten - 0.05, eaten + 0.30, lace);
	// Milk under the threads while it is fresh: air that hasn't come up yet.
	float milk = left * left * 0.38 * (0.6 + 0.8 * big) * (1.0 - air);
	// Up in the air it is drops: streaks along the way they fly.
	float drops = smoothstep(0.95 - left * 0.66, 1.25 - left * 0.52, vnoise(UV * vec2(3.0, 9.0)) * 0.6 + vnoise(UV * vec2(11.0, 23.0)) * 0.55);
	on = mix(on, drops, air);
	ALPHA = clamp(max(on * min(left * 3.0, 1.0), milk), 0.0, 0.96);
	ALBEDO = mix(vec3(0.30, 0.52, 0.52), vec3(0.52, 0.62, 0.63) + vec3(0.30, 0.25, 0.24) * smoothstep(0.35, 0.80, lace + air), max(on, air));
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
