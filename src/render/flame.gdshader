shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// One tongue of fire: an upright square that turns to the camera. INSTANCE_CUSTOM: r = seed, g = height 0 .. 1.
#include "res://src/render/noise.gdshaderinc"

varying flat vec2 own;

void vertex() {
	own = INSTANCE_CUSTOM.xy;
	vec3 to_eye = (INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz) * vec3(1.0, 0.0, 1.0);
	vec3 z = normalize(to_eye + vec3(0.0001, 0.0, 0.0));
	vec3 x = cross(vec3(0.0, 1.0, 0.0), z);
	// Most are small, a few shoot up, and each breathes at its own pace.
	float wild = own.x * own.x;
	float tall = (0.45 + 0.75 * own.y + 0.95 * wild) * (0.85 + 0.3 * vnoise(vec2(own.x * 91.0, TIME * 2.6)));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(x * (0.75 + 0.6 * wild + 0.25 * own.y), 0.0), vec4(0.0, tall, 0.0, 0.0), vec4(z, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float h = 1.0 - UV.y;
	float t = TIME * (1.5 + own.x * 0.7) + own.x * 40.0;
	float sway = (vnoise(vec2(own.x * 31.0, h * 1.6 - t)) - 0.5) * 0.55 * h;
	float x = abs((UV.x + sway) * 2.0 - 1.0);
	float body = (1.0 - x) * 1.35 - h * h * 0.95;
	float torn = vnoise(vec2(UV.x * 6.0 + own.x * 17.0, h * 3.0 - t * 2.1)) * 0.75 + vnoise(vec2(UV.x * 14.0, h * 7.0 - t * 3.6)) * 0.45;
	float f = smoothstep(0.25, 1.05, body + torn * 0.85 - 0.55) * smoothstep(0.0, 0.16, h);
	// Little blue: a hundred of them over each other turn yellow, not white.
	vec3 c = mix(vec3(0.55, 0.06, 0.002), vec3(0.95, 0.30, 0.018), smoothstep(0.1, 0.7, f));
	c = mix(c, vec3(1.1, 0.62, 0.075), smoothstep(0.7, 1.0, f) * (1.0 - h));
	ALBEDO = c * f * 0.6;
}
