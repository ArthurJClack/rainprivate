shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The rear lens of a scope. `view` is what its own camera sees down the barrel. The picture stands at infinity like the
// real thing: it is as wide as the lens lets it be from where the eye is, goes black from the side when the eye wanders
// off the axis, and closes to a tunnel when it is too near or too far behind the glass.

uniform sampler2D view : filter_linear, repeat_disable;
uniform float gain = 4.0;              // the camera renders this much too dark, so that bright things survive 8 bits
uniform float open = 0.0;              // 0 nobody looks: dark glass .. 1
uniform float field = 0.2;             // tangent of half the picture, at the eye
uniform float relief = 0.09;           // m behind the glass where the eye belongs
uniform float times = 4.0;
uniform int mark = 0;                  // 0 duplex, 1 mil hashes, 2 circle and mils, 3 chevron

varying vec3 eye;
varying vec3 on;

void vertex() {
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	on = VERTEX;
}

float line(float d, float w, float px) {
	return 1.0 - smoothstep(-0.6, 0.6, (d - w) / px);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	if (dot(q, q) > 1.0) {
		discard;
	}
	vec3 ray = on - eye;
	vec2 a = ray.xy / max(-ray.z, 0.0001);
	float px = max(length(fwidth(a)) * 0.7071, 0.000001);
	vec3 c = texture(view, vec2(0.5, 0.5) + vec2(0.5, -0.5) * clamp(a / field, -1.0, 1.0)).rgb;
	c = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045))) * gain;
	c = 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055 * step(vec3(0.0031), c);      // an unshaded color goes in as sRGB
	vec2 m = a / times * 1000.0;       // mrad out there
	float mp = px / times * 1000.0;
	vec2 t = abs(m);
	float ink = 0.0;
	float red = 0.0;
	float thin = mp * 0.55;
	float wide = field / times * 1000.0;
	if (mark == 0) {
		float cross_ = max(line(t.x, thin, mp), line(t.y, thin, mp));
		float post = wide * 0.016;
		ink = max(cross_, max(line(max(t.y - post, wide * 0.38 - t.x), 0.0, mp), line(max(t.x - post, wide * 0.38 - t.y), 0.0, mp)));
	} else if (mark == 3) {
		float v = abs(m.y + t.x * 1.15 + 0.9) - 0.55;
		red = line(max(v, t.x - 2.4), 0.0, mp);
		float low = -m.y;
		for (int i = 1; i < 4; i++) {
			float at = 1.0 + float(i) * 2.2;
			ink = max(ink, line(max(abs(low - at), t.x - (2.4 - float(i) * 0.45)), thin, mp));
		}
		ink = max(ink, line(max(t.x, max(3.0 - low, low - 8.5)), thin, mp));
	} else {
		float gap = mark == 1 ? 0.35 : 0.0;
		float near_ = max(t.x, t.y);
		ink = max(line(max(t.x, max(gap - t.y, t.y - 10.0)), thin, mp), line(max(t.y, max(gap - t.x, t.x - 10.0)), thin, mp));
		float each = abs(near_ - round(near_));
		float long_ = 0.22 + 0.16 * step(0.5, 1.0 - min(mod(round(near_), 5.0), 1.0));
		if (near_ > 0.5 && near_ < 10.4) {
			ink = max(ink, line(max(each, min(t.x, t.y) - long_), thin, mp));
		}
		float bar = wide * 0.016;
		ink = max(ink, line(max(min(t.x, t.y) - bar, max(10.0, wide * 0.55) - near_), 0.0, mp));
		red = line(length(m), max(0.12, mp * 1.1), mp);
		if (mark == 2) {
			red = max(red, line(abs(length(m) - 7.0), max(0.35, mp * 0.6), mp));
		}
	}
	c = mix(c, vec3(0.002), ink * 0.94);
	c = mix(c, vec3(1.1, 0.03, 0.02), red);
	float off = eye.z / relief - 1.0;
	float r = length(a) / field;
	float tunnel = 1.0 - clamp((abs(off) - 0.12) * 1.3, 0.0, 0.8);
	float fade = 0.03 + 0.16 * clamp(abs(off) * 2.0, 0.0, 1.0);
	float seen = (1.0 - smoothstep(tunnel - fade, tunnel, r)) * (1.0 - smoothstep(0.72, 1.06, length(q * 0.62 + eye.xy / 0.0085)));
	vec3 dark = vec3(0.004, 0.005, 0.009) + vec3(0.010, 0.006, 0.022) * (1.0 - length(q));
	ALBEDO = mix(dark, c * seen + vec3(0.001), open);
}
