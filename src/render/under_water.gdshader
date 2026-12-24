shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Over the whole picture while the camera is at the water: below the line it is green, dim and short of sight, with
// light dancing on whatever lies near the top.
#include "res://src/render/noise.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depths : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 murk = vec3(0.045, 0.17, 0.155);
uniform float top = 0.0;               // m, the water where the camera is
uniform vec2 lean = vec2(0.0);         // and its slope
uniform float light = 1.0;             // 0 night .. 1 day
varying vec3 eye;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
	eye = CAMERA_POSITION_WORLD;
}

float dance(vec2 p) {
	float t = mod(TIME, 512.0) * 0.9;
	float a = vnoise(p * 1.4 + vec2(t * 0.5, t * 0.2));
	float b = vnoise(p * 1.7 - vec2(t * 0.3, t * 0.45));
	return pow(1.0 - abs(a - b), 9.0);
}

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.0, 1.0);
	vec3 ray = (INV_VIEW_MATRIX * vec4(normalize(v.xyz / v.w), 0.0)).xyz;
	vec3 lens = eye + ray * 0.16;
	float line = top + dot(lean, lens.xz - eye.xz) - lens.y;
	if (line < 0.0) {
		discard;
	}
	vec2 uv = SCREEN_UV + vec2(sin(SCREEN_UV.y * 21.0 + TIME * 1.7), cos(SCREEN_UV.x * 17.0 + TIME * 1.3)) * 0.0022;
	float sink = max(top - eye.y, 0.0);
	// Straight up one looks out through the top, bent; flatter than that it is a mirror of the deep.
	float to_top = ray.y > 0.001 ? sink / ray.y : 1e6;
	float out_ = 0.0;
	if (to_top < 80.0) {
		vec2 at = eye.xz + ray.xz * to_top;
		float t = mod(TIME, 512.0);
		vec2 tilt = vec2(vnoise(at * 1.3 + t * 0.6) - 0.5, vnoise(at * 1.3 - t * 0.5 + 40.0) - 0.5);
		out_ = smoothstep(0.52, 0.70, ray.y + (tilt.x + tilt.y) * 0.35);
		uv += tilt * 0.05 * smoothstep(0.0, 1.0, to_top);
	}
	float z = texture(depths, uv).r;
	vec4 q = INV_PROJECTION_MATRIX * vec4(vec3(uv, z) * 2.0 - 1.0, 1.0);
	float d = length(q.xyz / q.w);
	vec3 c = texture(screen, uv).rgb;
	vec3 water = murk * mix(0.03, 1.0, light) * exp(-sink * 0.10) * max(1.0 + 0.9 * ray.y, 0.4);
	if (d > to_top) {                  // through the top
		vec2 at = eye.xz + ray.xz * to_top;
		c = mix(water * (1.3 + 0.7 * dance(at)), c * vec3(0.8, 0.95, 0.92) + water * 0.5, out_);
		d = to_top;
	} else {
		vec3 hit = eye + ray * d;
		float sunk = max(top - hit.y, 0.0);
		c *= 1.0 + 1.5 * light * dance(hit.xz + hit.y * 0.3) * exp(-sunk * 0.35) * exp(-d * 0.12);
		c *= exp(-vec3(0.30, 0.09, 0.08) * sunk);
	}
	c = mix(water, c, exp(-vec3(0.26, 0.13, 0.13) * d));
	ALBEDO = c * (1.0 - 0.35 * smoothstep(0.02, 0.0, line));       // the lens where the line cuts it
}
