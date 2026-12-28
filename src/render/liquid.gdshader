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
	// It mirrors the more, the flatter one looks at it, however clear it is: that is what makes it wet and not a shadow.
	float t = TIME * 0.35;
	vec2 sway = vec2(vnoise(UV * 5.0 + t), vnoise(UV * 5.0 + 60.0 - t)) - 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(sway.x * 0.035, 1.0, sway.y * 0.035, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float shine = 0.03 + 0.97 * pow(1.0 - facing, 5.0);
	// A film as thin as a soap bubble's: its color turns with how thick it is and how one looks at it.
	float film = vnoise(UV * 1.7 + sway * 0.6) * 9.0 + vnoise(UV * 6.0) * 2.5 + facing * 5.0;
	vec3 bow = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + film);
	float thin = oily * (0.25 + 0.75 * rim) * smoothstep(0.35, 0.65, vnoise(UV * 0.9 + 7.0) + 0.2 * rim);
	c = mix(c, bow * bow * 0.20, thin * 0.32);
	float a = wet * clamp(max(mix(0.92, 0.34, clearness), shine) + thin * 0.10, 0.0, 0.96);
	ALBEDO = mix(vec3(0.012, 0.011, 0.010), c * (1.0 - 0.7 * shine), wet);
	ALPHA = max(a, soot * (1.0 - wet * 0.5));
	ROUGHNESS = mix(0.95, 0.10, wet);
	SPECULAR = mix(0.1, 0.5, wet);
}
