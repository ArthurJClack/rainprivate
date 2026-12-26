shader_type spatial;
render_mode cull_disabled;
// Trees and bushes: vertex color, darker low down and inside, a little sway. UV.x 1 .. 3 is a tuft or a spray out of the sheet
// of leaves, anything below is plain. UV2: x = 1 for leaves that turn in the fall, y = its own seed where it was merged.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"

global uniform float wetness;
global uniform vec4 air;               // wind to x, wind to z, haze, rain
varying vec3 wp;
uniform float sway = 1.0;
uniform sampler2D leaves : filter_linear_mipmap, repeat_disable;
varying float turned;                  // how far into the fall this one is
varying float seed;
varying float indoors;                 // under 0: a plant in a pot
varying vec3 leaf_at;                  // where on the tree, for leaves that stay where they are when it sways

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	seed = h21(mod(floor(at.xz), 128.0));
	if (UV2.y > 0.0) {
		seed = UV2.y;
	}
	// It is early fall: most are green, some have begun, a few are all the way there.
	turned = max(UV2.x, 0.0) * smoothstep(0.62, 0.97, fract(seed * 7.31));
	indoors = UV2.x;
	leaf_at = VERTEX;
	float k = max(VERTEX.y - 2.0, 0.0) * 0.004;
	float wind = length(air.xy);
	VERTEX.xz += vec2(sin(TIME * 1.1 + seed * 6.28), cos(TIME * 0.9 + seed * 9.0)) * k * k * sway * (4.0 + wind * 0.55);
	// In a storm the crowns lean away from it and whip.
	VERTEX.xz += air.xy * k * k * sway * wind * (0.10 + 0.05 * sin(TIME * 2.9 + seed * 17.0) + 0.03 * sin(TIME * 6.1 + seed * 5.0 + VERTEX.y * 0.6));
	if (UV.x > 0.5 && air.w > 0.05) {   // every drop that hits a spray makes it nod
		float t = TIME * 2.6 + seed * 31.0 + dot(leaf_at, vec3(3.1, 5.3, 4.7));
		VERTEX.y -= pow(max(1.0 - fract(t) * 1.6, 0.0), 2.0) * abs(sin(fract(t) * 19.0)) * 0.035 * air.w * step(0.45, h21(vec2(floor(t), seed)));
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// What is green is leaves: ragged where one looks along it, and light and dark in tufts. Bark stays whole.
	bool card = UV.x > 0.5;            // a pixel on the very edge may read a little less than 1
	float green = step(COLOR.r, COLOR.g * 0.92);
	vec3 own = COLOR.rgb;
	if (green > 0.0) {
		float much = dot(own, vec3(0.3, 0.6, 0.1));
		vec3 fall = mix(vec3(2.3, 1.05, 0.10), vec3(1.9, 0.38, 0.12), step(0.5, fract(seed * 31.7)));
		own = mix(own, fall * much, turned);
	}
	float near = 1.0 - smoothstep(45.0, 90.0, length(VERTEX));
	vec2 q = vec2(leaf_at.x + leaf_at.y * 0.73, leaf_at.z - leaf_at.y * 0.61);
	float tuft = vnoise(q * 3.1) * 0.6 + vnoise(q * 9.7 + 5.0) * 0.4;
	float along = abs(dot(normalize(NORMAL), normalize(VIEW)));
	if (!card && green * near > 0.0 && vnoise(q * 13.0 + 3.0) * 0.6 + vnoise(q * 29.0) * 0.4 > 0.36 + along * 1.5 + (1.0 - near)) {
		discard;
	}
	float shade = 1.0;
	if (card) {
		vec2 at = vec2((UV.x - 1.0) * 0.5, UV.y);
		if (UV.x < 1.004 || UV.x > 2.996 || abs(UV.x - 2.0) < 0.004 || UV.y < 0.004 || UV.y > 0.996) {
			discard;
		}
		vec4 t = texture(leaves, at);
		// The smaller the picture, the thinner what is left of a leaf: so it asks for less.
		vec2 px = fwidth(at) * vec2(1024.0, 512.0);
		vec3 flat_ = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		// Seen from the side it would be a line in the air.
		if (t.a < 0.5 / (1.0 + max(log2(min(px.x, px.y)), 0.0) * 0.25) || abs(dot(flat_, normalize(VERTEX))) < 0.2) {
			discard;
		}
		shade = t.r * 1.75;
	}
	ALBEDO = own * shade * mix(1.0, 0.55 + 0.95 * tuft, card ? 0.0 : green) * mix(vec3(0.75, 0.85, 0.8), vec3(1.35, 1.15, 0.85), seed);
	// Bark, up close: ridges that run up a brown trunk, fine marks across a pale one.
	float high = max(own.r, max(own.g, own.b));
	float dist = length(VERTEX);
	bool red = own.r > 0.17 && own.b < own.r * 0.3;      // a madrona's: it peels in sheets, and is smooth and yellow green under them
	if (!card && green < 0.5 && indoors > -0.5 && dist < 26.0 && high > 0.05 && (red || high - min(own.r, own.b) < high * 0.5)) {
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 side = (INV_VIEW_MATRIX * vec4(normalize(cross(dx, dy)), 0.0)).xyz;
		float round_ = dot(leaf_at.xz, normalize(vec2(-side.z, side.x) + vec2(1e-4)));
		round_ += floor(atan(side.z, side.x) * 3.0 + 0.5) * 3.7;      // no two faces of a trunk alike
		float up = leaf_at.y;
		float bump;
		float tone;
		if (red) {
			float sheet = vnoise(vec2(round_ * 9.0 + seed * 11.0, up * 1.5)) * 0.65 + vnoise(vec2(round_ * 19.0, up * 7.0)) * 0.35;
			float curl = smoothstep(0.47, 0.50, sheet);
			ALBEDO = mix(vec3(0.27, 0.235, 0.115), ALBEDO, mix(1.0, curl, 1.0 - smoothstep(12.0, 26.0, dist)));
			tone = mix(1.0, 0.45, smoothstep(0.03, 0.0, abs(sheet - 0.485))) * mix(0.88, 1.1, vnoise(vec2(round_ * 40.0, up * 5.0)));
			bump = 0.006 * curl;
		} else if (high > 0.4) {
			float ring = vnoise(vec2(round_ * 7.0 + seed * 40.0, up * 46.0));
			float peel = vnoise(vec2(round_ * 11.0, up * 5.0 + seed * 9.0));
			tone = mix(1.04, 0.42, smoothstep(0.70, 0.84, ring)) * mix(0.86, 1.08, peel);
			bump = -0.004 * smoothstep(0.66, 0.86, ring) + 0.004 * smoothstep(0.55, 0.62, peel);
		} else {
			float bend = vnoise(vec2(round_ * 5.0, up * 2.3 + seed * 17.0)) * 1.6;
			float plate = vnoise(vec2(round_ * 36.0 + bend, up * 3.4)) * 0.7 + vnoise(vec2(round_ * 71.0 + bend, up * 8.0)) * 0.3;
			float cross_ = vnoise(vec2(round_ * 17.0, up * 21.0));
			float ridge = smoothstep(0.30, 0.56, plate + (cross_ - 0.5) * 0.22) * (0.72 + 0.28 * cross_);
			tone = mix(0.40, 1.35, ridge) * mix(0.85, 1.15, vnoise(vec2(round_ * 90.0, up * 34.0)));
			bump = 0.017 * ridge;
			float moss = smoothstep(0.55, 0.8, vnoise(vec2(round_ * 4.0 + 7.0, up * 1.7 + seed * 5.0)) - up * 0.10 + 0.12);
			ALBEDO = mix(ALBEDO, vec3(0.075, 0.115, 0.035), moss * 0.65);
		}
		float close = 1.0 - smoothstep(12.0, 26.0, dist);
		ALBEDO *= mix(1.0, tone, close);
		vec3 a = cross(dy, NORMAL);
		vec3 b = cross(NORMAL, dx);
		float det = dot(dx, a);
		NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(bump) * a + dFdy(bump) * b) * close * (1.0 - smoothstep(5.0, 14.0, dist)));
	}
	ALBEDO = mix(ALBEDO, SNOW, step(-0.5, indoors) * snowed(wp, 0.35 + 0.35 * seed + 0.3 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y) * 0.8);
	// Wet leaves are darker and have a shine to them, wet bark is nearly black.
	float wet = wetness * smoothstep(-0.6, 0.5, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y + 0.3);
	ALBEDO *= 1.0 - wet * mix(0.45, 0.20, max(green, float(card)));
	ROUGHNESS = mix(0.95, 0.42 + 0.3 * tuft, wet * max(green, float(card)));
	SPECULAR = mix(0.15, 0.32, wet);
	if (!FRONT_FACING && !card) {
		NORMAL = -NORMAL;
	}
	if (card) {                        // light comes through a leaf
		BACKLIGHT = ALBEDO * 0.55;
	}
}
