shader_type spatial;
render_mode unshaded, shadows_disabled;
// A lit lamp of a traffic light, by the color's alpha: 1 round, 0.75 an arrow to the left, 0.5 a hand, 0.25 somebody walking.
// With INSTANCE_CUSTOM.x over 1 it is a number instead, that one less 1: the seconds left to get across.
varying flat float count;

void vertex() {
	count = INSTANCE_CUSTOM.x;
}

float limb(vec2 p, vec2 a, vec2 b, float r) {
	vec2 ab = b - a;
	return length(p - a - ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0)) - r;
}

float hand(vec2 p) {
	vec2 q = abs(p - vec2(0.02, 0.32)) - vec2(0.34, 0.36);
	float d = max(q.x, q.y) - 0.05;
	for (int i = 0; i < 4; i++) {
		float k = float(i);
		d = min(d, limb(p, vec2(-0.27 + 0.2 * k, 0.0), vec2(-0.30 + 0.21 * k, -0.74 + 0.1 * abs(k - 1.4)), 0.075));
	}
	return min(d, limb(p, vec2(0.34, 0.45), vec2(0.64, 0.0), 0.08));
}

float walker(vec2 p) {
	float d = length(p - vec2(0.05, -0.68)) - 0.17;
	d = min(d, limb(p, vec2(0.0, -0.38), vec2(0.0, 0.1), 0.15));
	d = min(d, limb(p, vec2(0.0, 0.1), vec2(0.32, 0.78), 0.09));
	d = min(d, limb(p, vec2(0.0, 0.1), vec2(-0.34, 0.76), 0.09));
	d = min(d, limb(p, vec2(0.0, -0.36), vec2(0.42, 0.0), 0.07));
	return min(d, limb(p, vec2(0.0, -0.36), vec2(-0.40, 0.02), 0.07));
}

float arrow(vec2 p) {
	float d = limb(p, vec2(-0.6, 0.0), vec2(0.65, 0.0), 0.13);
	d = min(d, limb(p, vec2(-0.6, 0.0), vec2(-0.1, -0.5), 0.13));
	return min(d, limb(p, vec2(-0.6, 0.0), vec2(-0.1, 0.5), 0.13));
}

// Seven strokes, one bit each: top, right top, right bottom, bottom, left bottom, left top, middle.
float digit(vec2 p, int n) {
	const int BITS[10] = {63, 6, 91, 79, 102, 109, 125, 7, 127, 111};
	const vec2 A[7] = {vec2(-0.36, -0.7), vec2(0.42, -0.62), vec2(0.42, 0.08), vec2(-0.36, 0.7), vec2(-0.42, 0.08), vec2(-0.42, -0.62), vec2(-0.36, 0.0)};
	const vec2 B[7] = {vec2(0.36, -0.7), vec2(0.42, -0.08), vec2(0.42, 0.62), vec2(0.36, 0.7), vec2(-0.42, 0.62), vec2(-0.42, -0.08), vec2(0.36, 0.0)};
	float d = 9.0;
	for (int i = 0; i < 7; i++) {
		if ((BITS[n] >> i & 1) == 1) {
			d = min(d, limb(p, A[i], B[i], 0.09));
		}
	}
	return d;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float d = r - 0.95;
	float dim = mix(1.3, 0.75, r);
	if (COLOR.a < 0.9) {
		d = COLOR.a < 0.35 ? walker(p) : (COLOR.a < 0.6 ? hand(p) : arrow(p));
		dim = 1.1;
	}
	if (count > 1.5) {
		d = digit(p, clamp(int(round(count)) - 1, 0, 9));
		dim = 1.1;
	}
	if (d > 0.0) {
		discard;
	}
	ALBEDO = COLOR.rgb * dim;
}
