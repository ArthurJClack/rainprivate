shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Water standing up out of a broken hydrant: one upright square that turns to the camera. A column that shoots up, frays and
// slows, and a curtain that falls back around it, wider the deeper it has fallen. `size` = m of the square.
#include "res://src/render/noise.gdshaderinc"

uniform vec2 size = vec2(3.6, 6.4);

void vertex() {
	vec3 to_eye = (INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz) * vec3(1.0, 0.0, 1.0);
	vec3 z = normalize(to_eye + vec3(0.0001, 0.0, 0.0));
	vec3 x = cross(vec3(0.0, 1.0, 0.0), z);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(x, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(z, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float h = (1.0 - UV.y) * size.y;                 // m over the ground
	float pulse = vnoise(vec2(TIME * 2.3, 3.0));
	float top = size.y * (0.78 + 0.10 * pulse);      // how high it gets just now
	float k = clamp(h / top, 0.0, 1.0);
	float sway = (vnoise(vec2(h * 0.7 - TIME * 3.0, 9.0)) - 0.5) * 0.28 * k * k;
	float x = (UV.x - 0.5) * size.x + sway;
	float r = abs(x);
	// Going up: fast at the bottom, nearly standing at the top. t = s since that bit left the pipe, so streaks stretch as they should.
	float t = 1.0 - sqrt(1.0 - k);
	float rise = t * 3.2 - TIME * 2.6;
	float streak = vnoise(vec2(x * 13.0, rise * 3.0)) * 0.6 + vnoise(vec2(x * 34.0, rise * 8.0)) * 0.4;
	float wide = 0.09 + 0.10 * k + 0.42 * k * k * k;
	float core = (1.0 - smoothstep(wide * 0.35, wide * 1.15, r + (streak - 0.5) * 0.30 * (0.3 + k))) * smoothstep(0.02 + 0.62 * k * k, 0.30 + 0.62 * k * k, streak + 0.22);
	core *= 1.0 - smoothstep(0.88, 1.02, k + (streak - 0.5) * 0.25);
	// Coming down: an umbrella, in torn strings and drops.
	float fell = 1.0 - k;
	float out_ = 0.22 + 1.25 * sqrt(fell);
	float drop = sqrt(fell) * 3.0 - TIME * 2.4;
	float strings = vnoise(vec2(x * 9.0 + 5.0, drop * 2.2)) * 0.55 + vnoise(vec2(x * 27.0, drop * 7.0)) * 0.45;
	float curtain = smoothstep(0.52, 0.80, strings) * (1.0 - smoothstep(out_ * 0.55, out_, r)) * mix(0.75, 0.45, fell) * smoothstep(1.02, 0.86, k);
	// Where all of it lands.
	float mist = (1.0 - smoothstep(0.0, 0.9, h)) * (1.0 - smoothstep(0.5, 1.6, r)) * (0.25 + 0.35 * vnoise(vec2(x * 2.2, h * 2.0 - TIME * 0.9)));
	float a = max(max(core * 0.92, curtain), mist);
	ALPHA = clamp(a, 0.0, 1.0) * smoothstep(0.5 * size.x, 0.42 * size.x, r);
	ALBEDO = mix(vec3(0.44, 0.52, 0.55), vec3(0.88, 0.92, 0.93), clamp(streak * core + strings * curtain, 0.0, 1.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.8));
	ROUGHNESS = 0.4;
	SPECULAR = 0.3;
}
