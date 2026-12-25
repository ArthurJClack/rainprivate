shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// The mountains on the horizon: two flat ridges in haze. UV.y = height in m, UV2.x = 1 for the snowy far one.
#include "res://src/render/noise.gdshaderinc"

uniform vec3 haze : source_color = vec3(0.68, 0.73, 0.76);
uniform float light = 1.0;
uniform float murk = 0.0;              // 1: gone in the clouds
global uniform float snow_line;

void fragment() {
	float n = vnoise(vec2(UV.x * 0.004, UV.y * 0.006)) * 0.6 + vnoise(vec2(UV.x * 0.017, UV.y * 0.012)) * 0.4;
	vec3 rock = mix(vec3(0.10, 0.15, 0.17), vec3(0.17, 0.21, 0.24), n);
	float snow = max(UV2.x, step(snow_line, 400.0)) * smoothstep(snow_line - 280.0, snow_line - 100.0, UV.y + (n - 0.5) * 420.0);
	vec3 c = mix(rock, vec3(0.62, 0.68, 0.74), snow) * light;
	float thick = mix(0.5, 0.72, UV2.x) * mix(1.0, 0.75, smoothstep(0.0, 900.0, UV.y));
	ALBEDO = mix(c, haze, min(mix(thick + 0.28 * (1.0 - smoothstep(0.0, 260.0, UV.y)), 1.0, murk), 1.0));
	// The tops are gone in the clouds before the feet are.
	ALPHA = 1.0 - smoothstep(0.12, 0.7, murk) * smoothstep(60.0, 420.0 + 380.0 * UV2.x, UV.y);
}
