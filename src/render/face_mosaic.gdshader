shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Nobody in Cascara has a face you can see: it is always a mosaic. There is no face under it either. A card in front of
// the head, turned to whatever camera is drawing (so mirrors, phones and security cameras get it too), is cut into
// blocks; each block looks where its middle would hit the head and takes the color a face has there, averaged.
// Blocks are 8 px at 720p, and never finer than a seventh of the head, so walking up close shows nothing more.
//
// The mesh is a -1..1 quad under the head bone. cover: 1 eyes, 2 mouth and jaw (src/clothing/masks.gd); 3 = all; 4 = and only what looks out of a helmet.

uniform vec3 skin = vec3(0.30, 0.17, 0.10);       // linear, like the clothes
uniform vec3 hair = vec3(0.01, 0.007, 0.005);
uniform float beard = 0.0;
uniform int cover = 0;
uniform float seed = 0.0;

const vec3 MIDDLE = vec3(0.0, 0.112, 0.0);
const vec3 HEAD = vec3(0.084, 0.122, 0.102);
const float CARD = 0.17;               // half size, m
const float NEAR = 0.125;              // how far in front of the middle of the head

varying vec2 on_card;
varying flat vec3 eye;                 // everything below in head space
varying flat vec3 card;
varying flat vec3 across;
varying flat vec3 upward;
varying flat float block;

void vertex() {
	vec3 mid = (MODEL_MATRIX * vec4(MIDDLE, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - mid;
	float far = max(length(to), 0.01);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 c = mid + to / far * min(NEAR, far * 0.5);
	on_card = VERTEX.xy * CARD;
	vec4 v = VIEW_MATRIX * vec4(c + right * on_card.x + up * on_card.y, 1.0);
	POSITION = PROJECTION_MATRIX * v;
	VERTEX = v.xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	mat4 back = inverse(MODEL_MATRIX);
	eye = (back * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	card = (back * vec4(c, 1.0)).xyz;
	across = (back * vec4(right, 0.0)).xyz;
	upward = (back * vec4(up, 0.0)).xyz;
	float px = 2.0 * -v.z / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);      // m to a pixel
	block = max(px * VIEWPORT_SIZE.y / 90.0, HEAD.y * 2.0 / 7.0);
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// rgb of the face where a ray through this spot of the card hits, a = 1 if it is face at all.
vec4 look(vec2 q, out vec3 n) {
	vec3 o = (eye - MIDDLE) / HEAD;
	vec3 d = normalize((card + across * q.x + upward * q.y - MIDDLE) / HEAD - o);
	float b = dot(o, d);
	float disc = b * b - dot(o, o) + 1.0;
	vec3 h = disc > 0.0 ? o + d * (-b - sqrt(disc)) : normalize(o - d * b);
	n = normalize(h / HEAD);
	if (disc < -0.12 || h.z > -0.22 || h.y > 0.62 || h.y < -0.97) {
		return vec4(0.0);
	}
	if ((cover & 1) != 0 && h.y > -0.08 || (cover & 2) != 0 && h.y <= -0.08) {
		return vec4(0.0);
	}
	if ((cover & 4) != 0 && (h.y > 0.30 || abs(h.x) > 0.60)) {      // the edge of a helmet
		return vec4(0.0);
	}
	float x = abs(h.x);
	vec3 c = skin;
	c = mix(c, skin * vec3(0.95, 0.72, 0.68), smoothstep(0.35, 0.1, length(vec2(x - 0.55, h.y + 0.15))) * 0.6);      // cheeks
	c = mix(c, skin * 0.28, smoothstep(0.24, 0.1, length(vec2(x - 0.4, (h.y - 0.12) * 1.5))));                       // eyes
	c = mix(c, hair * 0.8 + skin * 0.1, smoothstep(0.1, 0.04, abs(h.y - 0.32)) * step(0.14, x) * step(x, 0.68));     // brows
	c *= 1.0 + 0.16 * smoothstep(0.16, 0.05, x) * smoothstep(-0.3, 0.1, h.y);                                        // nose
	c = mix(c, vec3(0.40, 0.17, 0.15) * (0.5 + skin), smoothstep(0.14, 0.05, abs(h.y + 0.5)) * smoothstep(0.42, 0.25, x));
	c = mix(c, hair, beard * smoothstep(-0.28, -0.5, h.y + 0.25 * x));
	return vec4(c, 1.0);
}

void fragment() {
	vec2 cell = floor(on_card / block + 0.5);
	vec4 sum = vec4(0.0);
	vec3 n_sum = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec3 n;
		vec4 s = look((cell + vec2(float(i & 1) - 0.5, float(i >> 1) - 0.5) * 0.55) * block, n);
		sum += vec4(s.rgb * s.a, s.a);
		n_sum += n * s.a;
	}
	if (sum.a < 1.5) {
		discard;
	}
	// The cells shimmer a little, six times a second, like a censored broadcast.
	float beat = floor(TIME * 6.0 + seed);
	float grain = hash(cell + seed * 7.0) * 0.7 + hash(cell + beat * 1.7) * 0.3;
	vec3 c = sum.rgb / sum.a * (0.92 + 0.42 * grain);
	c *= 1.0 / (1.0 + 0.35 * max(max(c.r, c.g), c.b));      // pale skin in the sun is not a sheet of paper
	c = sqrt(c);                       // steps the eye sees as even
	c = floor(c * 14.0 + 0.5) / 14.0;
	ALBEDO = c * c;
	vec3 n = normalize(n_sum);
	vec3 r = normalize(across);
	vec3 u = normalize(upward);
	NORMAL = normalize(vec3(dot(n, r), dot(n, u), max(dot(n, cross(r, u)), 0.15)));
	ROUGHNESS = 0.95;
	SPECULAR = 0.25;
}
