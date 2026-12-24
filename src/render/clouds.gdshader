shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Clouds and stars on a dome round the camera. src/view/sky.gd says how much of it and what color.

uniform sampler2D puffs : repeat_enable, filter_linear_mipmap;
uniform float cover = 0.5;             // 0 none .. 1 closed
uniform vec3 bright = vec3(0.8);
uniform vec3 shade = vec3(0.5);
uniform vec2 drift = vec2(0.0);
uniform vec3 mist = vec3(0.6);         // what lies between us and the horizon
uniform float misty = 0.0;
uniform float stars = 0.0;
varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

float star(vec3 d) {
	vec3 p = d * 210.0;
	vec3 i = floor(p);
	vec3 q = fract(i * 0.1031);
	q += dot(q, q.yzx + 33.33);
	float h = fract((q.x + q.y) * q.z);
	return step(0.9965, h) * smoothstep(0.5, 0.1, length(fract(p) - 0.5)) * (0.3 + 0.7 * fract(h * 7919.0));
}

void fragment() {
	vec3 d = normalize(dir);
	vec2 uv = d.xz / (max(d.y, 0.0) + 0.16) * 0.11;
	float n = texture(puffs, uv + drift).r * 0.62 + texture(puffs, uv * 2.7 + drift * 1.6 + 0.37).r * 0.38;
	float edge = mix(0.78, 0.02, cover);
	float thick = smoothstep(edge, edge + 0.34, n);
	float low = smoothstep(-0.02, 0.10, d.y);
	vec3 c = mix(bright, shade, smoothstep(edge + 0.1, edge + 0.75, n) * 0.85);
	float a = thick * low;
	float veil = misty * mix(1.0 - smoothstep(0.0, 0.45, d.y), 1.0, smoothstep(0.7, 1.0, misty));
	c = mix(c, mist, veil);
	a = max(a, veil);
	float s = star(d) * stars * (1.0 - a) * smoothstep(0.02, 0.25, d.y);
	ALBEDO = mix(c, vec3(0.9, 0.95, 1.0), clamp(s * 4.0, 0.0, 1.0));
	ALPHA = max(a, s);
}
