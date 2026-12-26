shader_type canvas_item;
// The menu backdrop: a wet harbor at night. Mountains under a sky lit from below, three rows of buildings with haze between
// them, cranes, a ferry going over, lamps with their streaks in the ripples, three layers of rain. All on the GPU, so the menu
// costs no script time.

uniform vec2 size = vec2(1280.0, 720.0);
const float HORIZON = 0.64;

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) { return noise(p) * 0.53 + noise(p * 2.1 + 7.0) * 0.27 + noise(p * 4.3 + 19.0) * 0.13 + noise(p * 8.9) * 0.07; }

vec3 lamp_color(float h) { return h < 0.72 ? vec3(1.0, 0.62, 0.28) : (h < 0.92 ? vec3(0.75, 0.9, 1.0) : vec3(1.0, 0.2, 0.15)); }

float rain(vec2 uv, float cols, float speed, float len) {
	uv.x += uv.y * 0.12;
	float c = floor(uv.x * cols);
	float h = hash(c + cols);
	float y = fract(uv.y * (0.8 + h * 0.4) - TIME * speed * (0.8 + h * 0.5) + h * 7.0);
	float x = abs(fract(uv.x * cols) - 0.5);
	return smoothstep(0.12, 0.0, x) * smoothstep(1.0 - len, 1.0, y) * step(y, 0.995) * step(0.45, hash(c * 3.7 + cols));
}

// a line from a to b, 1 on it
float beam(vec2 p, vec2 a, vec2 b, float w) {
	vec2 d = b - a;
	return 1.0 - smoothstep(w * 0.6, w, length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)));
}

// One row of buildings: every slot holds one of its own width and height. rgb and how much is covered.
vec4 row(vec2 p, float n, float tall, float seed, vec3 body, float lamps) {
	float b = floor(p.x * n);
	vec4 out_ = vec4(0.0);
	for (float o = -1.0; o <= 1.0; o += 1.0) {
		float id = b + o + seed * 91.0;
		float wide = 0.34 + 0.38 * hash(id + 3.0);
		float mid = 0.5 + 0.3 * (hash(id + 9.0) - 0.5);
		float x = p.x * n - (b + o) - mid;
		float h = tall * (0.22 + 0.78 * pow(hash(id), 2.4));
		float above = HORIZON - p.y;
		float step_ = hash(id + 21.0) < 0.35 && h > tall * 0.4 ? 0.78 : 1.0;       // a narrower top
		float half_ = above > h * step_ && step_ < 1.0 ? wide * 0.55 : wide;
		if (abs(x) < half_ && above < h && above > 0.0) {
			vec2 cell = vec2((x + wide) * 1080.0 / n / 7.5, above * 82.0);
			vec2 w = floor(cell);
			vec2 f = fract(cell);
			float used = 0.16 + 0.26 * hash(id + 31.0);                                 // some houses are awake, some not
			float lit = step(1.0 - used, hash2(vec2(id * 17.0 + w.x, w.y))) * (0.35 + 0.65 * hash2(w + id));
			float pane = smoothstep(0.18, 0.30, f.x) * smoothstep(0.82, 0.70, f.x) * smoothstep(0.22, 0.34, f.y) * smoothstep(0.80, 0.68, f.y);
			pane *= step(cell.y, h * 82.0 - 0.8);
			out_ = vec4(body * (0.85 + 0.3 * hash(id + 5.0)) + lit * pane * lamps * lamp_color(hash2(vec2(id, w.y)) * 0.85), 1.0);
		}
		// a mast with a red light that comes and goes
		if (h > tall * 0.72) {
			float m = above - h;
			if (abs(x) < 0.012 && m >= 0.0 && m < 0.022) { out_ = vec4(body, 1.0); }
			vec2 d = vec2(x / n * size.x / size.y, m - 0.023);
			out_.rgb += vec3(1.0, 0.12, 0.08) * exp(-dot(d, d) * 90000.0) * (0.5 + 0.5 * sin(TIME * 1.8 + id)) * 0.9;
		}
	}
	return out_;
}

void fragment() {
	vec2 uv = UV;
	float aspect = size.x / size.y;
	float up = clamp((HORIZON - uv.y) / HORIZON, 0.0, 1.0);
	float cloud = fbm(vec2(uv.x * 2.6 + TIME * 0.012, uv.y * 6.5 - TIME * 0.004));
	vec3 col = mix(vec3(0.190, 0.140, 0.098), vec3(0.016, 0.026, 0.040), pow(up, 0.60));
	col *= 0.45 + 1.15 * cloud;

	// mountains, then the city in three rows, each with less air in front of it
	float ridge = 0.115 + 0.085 * fbm(vec2(uv.x * 4.0 + 3.0, 1.0)) + 0.05 * sin(uv.x * 3.4 + 0.6);
	col = mix(col, vec3(0.036, 0.040, 0.046), smoothstep(0.0, 0.004, uv.y - (HORIZON - ridge)) * 0.75 * step(uv.y, HORIZON));
	vec4 far = row(uv, 34.0, 0.20, 1.0, vec3(0.050, 0.051, 0.054), 0.22);
	col = mix(col, far.rgb, far.a) + far.rgb * (1.0 - far.a);
	col += vec3(0.050, 0.036, 0.022) * exp(-up * 14.0) * step(uv.y, HORIZON);
	vec4 middle = row(uv + vec2(0.013, 0.0), 23.0, 0.145, 2.0, vec3(0.022, 0.025, 0.029), 0.42);
	col = mix(col, middle.rgb, middle.a) + middle.rgb * (1.0 - middle.a);

	// two cranes on the right
	vec2 p = vec2(uv.x * aspect, HORIZON - uv.y);
	float iron = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 c = vec2((0.74 + 0.085 * float(i)) * aspect, 0.0);
		iron = max(iron, beam(p, c, c + vec2(0.0, 0.125), 0.0030));
		iron = max(iron, beam(p, c + vec2(0.040, 0.0), c + vec2(0.034, 0.125), 0.0030));
		iron = max(iron, beam(p, c + vec2(-0.105, 0.112 + 0.05 * float(i)), c + vec2(0.075, 0.112), 0.0032));
		iron = max(iron, beam(p, c + vec2(0.012, 0.125), c + vec2(0.012, 0.168), 0.0026));
		iron = max(iron, beam(p, c + vec2(0.012, 0.166), c + vec2(-0.080, 0.113 + 0.04 * float(i)), 0.0016));
		iron = max(iron, beam(p, c + vec2(0.012, 0.166), c + vec2(0.072, 0.113), 0.0016));
		iron = max(iron, beam(p, c, c + vec2(0.036, 0.062), 0.0018));
	}
	col = mix(col, vec3(0.012, 0.014, 0.016), iron * step(uv.y, HORIZON));

	// sheds along the quay
	float shed = floor(uv.x * 13.0);
	float roof = 0.014 + 0.016 * hash(shed + 4.0) + 0.008 * (1.0 - abs(fract(uv.x * 13.0) - 0.5) * 2.0);
	if (uv.y > HORIZON - roof && uv.y < HORIZON) {
		col = vec3(0.009, 0.011, 0.013);
	}

	// the water: what hangs over it upside down, broken up by ripples that get longer toward us
	float depth = max(uv.y - HORIZON, 0.0);
	float near = log(1.0 + depth * 38.0);
	float ripple = 0.0;
	if (depth > 0.0) {
		ripple = (noise(vec2(uv.x * 26.0 / (0.25 + depth * 3.0), near * 24.0 - TIME * 0.9)) - 0.5) + (noise(vec2(uv.x * 60.0 / (0.25 + depth * 3.0) + 4.0, near * 46.0 - TIME * 1.5)) - 0.5) * 0.6;
		vec2 q = vec2(uv.x + ripple * 0.010, HORIZON - depth * 0.55 + ripple * 0.012);
		vec4 a = row(q, 34.0, 0.20, 1.0, vec3(0.020), 0.10);
		vec4 b = row(q + vec2(0.013, 0.0), 23.0, 0.145, 2.0, vec3(0.013), 0.22);
		vec3 sky = mix(vec3(0.060, 0.050, 0.042), vec3(0.012, 0.018, 0.026), clamp(depth * 2.6, 0.0, 1.0));
		col = mix(sky, a.rgb, a.a * 0.75);
		col = mix(col, b.rgb, b.a * 0.75);
		col *= 0.82 + 0.7 * ripple;
		col += vec3(0.05, 0.06, 0.07) * smoothstep(0.33, 0.55, ripple) * (0.25 + depth);
	}

	// lamps on the quay and their streaks
	for (int i = 0; i < 13; i++) {
		float fi = float(i);
		float x = (fi + 0.2 + 0.6 * hash(fi + 5.0)) / 13.0;
		float y = HORIZON - 0.020 - 0.020 * hash(fi + 40.0);
		vec3 lc = lamp_color(hash(fi + 77.0));
		float strong = 0.55 + 0.45 * hash(fi + 12.0);
		vec2 d = vec2((uv.x - x) * aspect, uv.y - y);
		float r = length(d);
		col += lc * strong * (0.00012 / (r * r + 0.00005) * 0.5 + 0.045 * exp(-r * 22.0) + 0.012 * exp(-r * 6.0));
		if (depth > 0.0) {
			float dx = (uv.x - x) * aspect + ripple * (0.006 + depth * 0.075);
			float width = 0.0045 + depth * 0.030;
			float bands = 0.45 + 0.55 * smoothstep(-0.25, 0.30, ripple);
			col += lc * strong * exp(-dx * dx / (width * width)) * bands * 0.55 * exp(-depth * 6.5);
		}
	}

	// the ferry goes over and comes back
	float t = TIME * 0.0045 + 0.32;
	float way = abs(fract(t) * 2.0 - 1.0);
	vec2 f = vec2((uv.x - mix(-0.08, 1.08, way)) * aspect, HORIZON + 0.022 - uv.y);
	float hull = step(abs(f.x), 0.070 - max(-f.y + 0.012, 0.0) * 0.6) * step(0.0, f.y) * step(f.y, 0.013);
	float deck = step(abs(f.x), 0.058) * step(0.013, f.y) * step(f.y, 0.026);
	float house = step(abs(f.x), 0.040) * step(0.026, f.y) * step(f.y, 0.035);
	house = max(house, step(abs(f.x), 0.011) * step(0.035, f.y) * step(f.y, 0.043));
	if (hull + deck + house > 0.0) {
		col = vec3(0.020, 0.024, 0.027);
		float pane = step(0.22, fract(f.x * 210.0)) * (step(0.017, f.y) * step(f.y, 0.0225) + step(0.029, f.y) * step(f.y, 0.0325) * step(abs(f.x), 0.037));
		col += vec3(1.0, 0.80, 0.50) * pane * 0.75;
	}
	if (f.y < 0.0 && f.y > -0.10) {
		float dx = f.x + ripple * (0.010 - f.y * 0.2);
		col += vec3(1.0, 0.74, 0.42) * smoothstep(0.064, 0.050, abs(dx)) * (0.4 + 0.6 * smoothstep(-0.2, 0.3, ripple)) * 0.20 * exp(f.y * 34.0);
	}
	col += vec3(1.0, 0.78, 0.48) * 0.035 * exp(-dot(f * vec2(1.0, 2.2), f * vec2(1.0, 2.2)) * 300.0);

	vec2 wet = uv * vec2(aspect, 1.0);
	float fall = rain(wet, 90.0, 1.5, 0.10) * 0.08 + rain(wet, 48.0, 2.1, 0.16) * 0.10 + rain(wet, 21.0, 2.9, 0.24) * 0.08;
	col += vec3(0.70, 0.80, 0.90) * fall * (0.45 + col * 3.0);
	col *= 1.0 - 0.22 * smoothstep(0.62, 0.0, uv.x);      // calm behind the letters
	vec2 q2 = uv * 2.0 - 1.0;
	col *= 1.0 - 0.40 * smoothstep(0.5, 1.8, dot(q2, q2));
	col += (hash2(uv * size + fract(TIME)) - 0.5) / 190.0;                              // no bands in the dark
	COLOR = vec4(pow(max(col * 1.45, vec3(0.0)), vec3(0.80)), 1.0);
}
