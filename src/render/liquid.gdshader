shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// A puddle on the ground (src/view/liquid_view.gd). COLOR.r = how much lies there, COLOR.g = soot. UV = meters in the world.
#include "res://src/render/noise.gdshaderinc"

uniform vec3 tint;
uniform float clearness;
uniform float oily;                // 1: rainbows on wet ground

void fragment() {
	float edge = vnoise(UV * 3.1) * 0.34 + vnoise(UV * 11.0) * 0.16 - 0.25;
	float wet = smoothstep(0.26, 0.40, COLOR.r + edge * smoothstep(0.0, 0.2, COLOR.r));
	float rim = 1.0 - smoothstep(0.40, 0.75, COLOR.r + edge);
	float soot = smoothstep(0.2, 0.8, COLOR.g + edge * 1.4) * 0.82;
	vec3 c = tint * mix(1.0, 1.25, rim);
	float film = vnoise(UV * 2.3) * 6.0 + vnoise(UV * 7.0) * 2.0;
	c += oily * (0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + film)) * 0.035 * rim;
	float a = wet * mix(0.92, 0.34, clearness);
	ALBEDO = mix(vec3(0.012, 0.011, 0.010), c, wet);
	ALPHA = max(a, soot * (1.0 - wet * 0.5));
	ROUGHNESS = mix(0.95, 0.16, wet);
	SPECULAR = mix(0.1, 0.2 + 0.08 * clearness, wet);
}
