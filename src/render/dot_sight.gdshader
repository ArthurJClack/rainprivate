shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// The glass of a red dot, a reflex or a holographic sight. The mark isn't painted on it: it stands at infinity along the
// barrel, so it stays on what the gun points at wherever the eye is behind the glass, and is gone where the glass ends.
// The mesh is a quad of the glass's size, the gun pointing toward -z.

uniform int mark = 0;                  // 0 dot, 1 ring and dot
uniform bool round_glass = false;
uniform float mrad = 0.8;              // the dot, half
uniform vec3 color : source_color = vec3(1.0, 0.06, 0.03);
uniform float glow = 1.15;              // brighter by day
uniform vec3 tint = vec3(0.020, 0.028, 0.034);

varying vec3 eye;
varying vec3 on;

void vertex() {
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	on = VERTEX;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	if (round_glass && dot(q, q) > 1.0) {
		discard;
	}
	vec3 ray = on - eye;
	vec2 a = ray.xy / max(-ray.z, 0.0001) * 1000.0;      // mrad off the barrel
	float px = max(length(fwidth(a)) * 0.7071, 0.0001);
	float r = length(a);
	float dot_ = 1.0 - smoothstep(-0.6, 0.6, (r - max(mrad, px * 0.95)) / px);
	float lit = dot_;
	if (mark == 1) {
		float w = max(0.55, px * 0.6);
		lit = max(lit, (1.0 - smoothstep(-0.6, 0.6, (abs(r - 9.5) - w) / px)) * 0.85);
		vec2 t = abs(a);
		float tick = max(min(t.x, t.y) - w, abs(max(t.x, t.y) - 11.0) - 1.6);
		lit = max(lit, (1.0 - smoothstep(-0.6, 0.6, tick / px)) * 0.85);
	}
	float halo = exp(-r / (mrad * 5.0 + px * 2.0)) * 0.10;
	float edge = smoothstep(0.78, 1.0, round_glass ? length(q) : max(abs(q.x), abs(q.y)));
	ALBEDO = mix(tint, color * glow, clamp(lit + halo, 0.0, 1.0));
	ALPHA = clamp(0.10 + 0.35 * edge + lit + halo, 0.0, 1.0);
}
