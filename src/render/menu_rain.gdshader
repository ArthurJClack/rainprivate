shader_type canvas_item;
// The menu backdrop: a wet harbor at night. Sky glow, a dark skyline, light streaks on the water, three layers of rain.
// All on the GPU, so the menu costs no script time.

uniform vec2 size = vec2(1280.0, 720.0);
const float HORIZON = 0.62;

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 lamp_color(float h) { return h < 0.7 ? vec3(1.0, 0.62, 0.28) : (h < 0.9 ? vec3(0.75, 0.9, 1.0) : vec3(1.0, 0.2, 0.15)); }

float rain(vec2 uv, float cols, float speed, float len) {
	uv.x += uv.y * 0.12;
	float c = floor(uv.x * cols);
	float h = hash(c + cols);
	float y = fract(uv.y * (0.8 + h * 0.4) - TIME * speed * (0.8 + h * 0.5) + h * 7.0);
	float x = abs(fract(uv.x * cols) - 0.5);
	return smoothstep(0.12, 0.0, x) * smoothstep(1.0 - len, 1.0, y) * step(y, 0.995) * step(0.45, hash(c * 3.7 + cols));
}

void fragment() {
	vec2 uv = UV;
	float aspect = size.x / size.y;
	float cloud = noise(vec2(uv.x * 3.0 + TIME * 0.02, uv.y * 5.0)) * 0.6 + noise(uv * vec2(9.0, 14.0) - TIME * 0.03) * 0.4;
	float up = clamp((HORIZON - uv.y) / HORIZON, 0.0, 1.0);
	vec3 col = mix(vec3(0.115, 0.105, 0.095), vec3(0.018, 0.026, 0.036), pow(up, 0.55));
	col *= 0.75 + 0.5 * cloud;

	// two rows of buildings
	for (int k = 0; k < 2; k++) {
		float n = k == 0 ? 46.0 : 27.0;
		float b = floor(uv.x * n);
		float top = HORIZON - (0.03 + 0.15 * pow(hash(b + float(k) * 91.0), 2.0)) * (k == 0 ? 1.15 : 0.7);
		if (uv.y > top && uv.y < HORIZON) {
			col = k == 0 ? vec3(0.030, 0.036, 0.042) : vec3(0.012, 0.015, 0.018);
			vec2 cell = vec2(fract(uv.x * n) * 5.0, (uv.y - top) * 90.0);
			vec2 w = floor(cell);
			vec2 f = fract(cell);
			float lit = step(0.86, hash2(vec2(b * 17.0 + w.x, w.y + float(k) * 13.0)));
			float pane = step(0.25, f.x) * step(f.x, 0.75) * step(0.3, f.y) * step(f.y, 0.75) * step(1.0, cell.y);
			col += lit * pane * lamp_color(hash2(vec2(b, w.y)) * 0.85) * (k == 0 ? 0.16 : 0.34);
		}
	}

	// dock lamps and their streaks on the water
	for (int i = 0; i < 11; i++) {
		float fi = float(i);
		float x = (fi + 0.2 + 0.6 * hash(fi + 5.0)) / 11.0;
		float y = HORIZON - 0.012 - 0.025 * hash(fi + 40.0);
		vec3 lc = lamp_color(hash(fi + 77.0));
		vec2 d = vec2((uv.x - x) * aspect, uv.y - y);
		float r = length(d);
		col += lc * (0.0009 / (r * r + 0.0004) * 0.16 + 0.02 * exp(-r * 9.0));
		if (uv.y > HORIZON) {
			float depth = uv.y - HORIZON;
			float wob = (noise(vec2(uv.y * 130.0 - TIME * 1.7, fi * 9.0)) - 0.5) * (0.012 + depth * 0.10);
			float dx = (uv.x - x + wob) * aspect;
			float width = 0.006 + depth * 0.05;
			col += lc * exp(-dx * dx / (width * width)) * 0.42 * exp(-depth * 5.5);
		}
	}
	if (uv.y > HORIZON) {
		float depth = uv.y - HORIZON;
		col += vec3(0.02, 0.026, 0.03) * noise(vec2(uv.x * 40.0 * (1.0 - depth), uv.y * 190.0 - TIME * 2.0)) * (0.4 + depth);
	}

	float fall = rain(uv * vec2(aspect, 1.0), 90.0, 1.5, 0.10) * 0.10 + rain(uv * vec2(aspect, 1.0), 48.0, 2.1, 0.16) * 0.12 + rain(uv * vec2(aspect, 1.0), 21.0, 2.9, 0.24) * 0.10;
	col += vec3(0.70, 0.80, 0.90) * fall * (0.55 + col * 3.0);
	vec2 q = uv * 2.0 - 1.0;
	col *= 1.0 - 0.45 * smoothstep(0.4, 1.7, dot(q, q));
	COLOR = vec4(pow(col, vec3(0.88)), 1.0);
}
