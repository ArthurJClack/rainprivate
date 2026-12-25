// What crews leave on streets and sidewalks alike: src/render/road.gdshader, src/render/walk.gdshader. Needs noise.gdshaderinc.

const float INLET = 34.0;              // m from one storm drain to the next, on each side of a street
const float INLET_LONG = 0.62;         // m

// m along the curb from the middle of the closest storm drain; far away if that stretch has none. side: -1 or 1.
float drain(float s, float side, float street) {
	float i = floor(s / INLET);
	return h21(vec2(i + street * 91.0, side * 3.0 + 40.0)) < 0.85 ? s - (i + 0.5) * INLET : 99.0;
}

// Spray paint that says what runs below, in the colors every utility in the country uses. a = how much of it is left.
// at: (m across, m along).
vec4 located(vec2 at, float px) {
	vec2 cell = vec2(9.0, 21.0);
	vec2 i = floor(at / cell);
	vec2 h = mod(i, 256.0);
	float pick = h21(h + 131.0);
	if (pick > 0.24) {
		return vec4(0.0);
	}
	vec2 q = at - (i + 0.25 + 0.5 * vec2(h21(h + 132.0), h21(h + 133.0))) * cell;
	q = h21(h + 134.0) < 0.6 ? q : q.yx;
	q.x += (vnoise(q.yy * 1.3 + h) - 0.5) * 0.12;
	float spray = 0.022 + 0.02 * vnoise(at * 9.0);
	float dash = (1.0 - smoothstep(spray, spray + 0.02 + px, abs(q.x))) * step(abs(fract(q.y / 0.8) - 0.5), 0.24) * step(abs(q.y), 2.4);
	// an arrow head at one end
	float head = (1.0 - smoothstep(spray, spray + 0.02 + px, abs(abs(q.x) - (2.75 - q.y)) * 0.7)) * step(2.45, q.y) * step(q.y, 2.75);
	float k = fract(pick * 61.0);
	vec3 c = k < 0.3 ? vec3(0.02, 0.16, 0.62) : (k < 0.55 ? vec3(0.75, 0.17, 0.01) : (k < 0.75 ? vec3(0.03, 0.36, 0.08) : (k < 0.9 ? vec3(0.70, 0.45, 0.02) : vec3(0.62, 0.02, 0.02))));
	return vec4(c, max(dash, head) * (0.25 + 0.75 * h21(h + 135.0)) * smoothstep(0.15, 0.5, vnoise(at * 14.0)));
}
