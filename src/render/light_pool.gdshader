shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// Lamplight on the ground. UV runs -1..1 across the pool, COLOR is the lamp's color, `night` turns it on.
// It looks up what is really there behind each pixel, so it leaves out legs, wheels and boxes,
// which get their light from src/view/lamplight.gd.

uniform float night = 0.0;
uniform sampler2D depths : hint_depth_texture, repeat_disable, filter_nearest;
global uniform vec4 air;               // wind to x, wind to z, haze, rain

void vertex() {
	// Drawn a little nearer than it is, so curbs and slopes don't cut it.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 near = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - min(0.6 / max(length(v.xyz), 1.0), 0.2)), 1.0);
	POSITION = PROJECTION_MATRIX * v;
	POSITION.z = near.z / near.w * POSITION.w;
	if (night < 0.01) {
		POSITION = vec4(0.0, 0.0, 2.0, 1.0);
	}
}

vec3 seen(vec2 uv, mat4 inv) {
	vec4 v = inv * vec4(vec3(uv, texture(depths, uv).r) * 2.0 - 1.0, 1.0);
	return v.xyz / v.w;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 v = seen(SCREEN_UV, INV_PROJECTION_MATRIX);
	// Which way it faces, from the neighbors that belong to it: no dark rim on the ground around a leg.
	vec3 r = seen(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX) - v;
	vec3 l = v - seen(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 a = seen(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX) - v;
	vec3 b = v - seen(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	vec3 sky = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 up = normalize(cross(abs(r.z) < abs(l.z) ? r : l, abs(a.z) < abs(b.z) ? a : b));
	float lies = smoothstep(0.45, 0.8, abs(dot(up, sky)));
	lies *= 1.0 - smoothstep(0.35, 0.7, abs(dot(v - VERTEX, sky)));
	float k = max(1.0 - length(UV), 0.0) * lies;
	ALBEDO = COLOR.rgb * k * k * (0.35 + 0.65 * k) * 0.34 * night * 3.0 * exp(-length(v) * (0.0012 + air.z));
}
