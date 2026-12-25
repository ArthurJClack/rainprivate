shader_type spatial;
render_mode world_vertex_coords, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// What stays on surfaces: holes, blood, prints, soot (src/view/marks.gd). COLOR = linear color and cover. INSTANCE_CUSTOM.x =
// cell of the atlas + 32 if it ages as blood + 64 if it lies in the open, .y = s when it came and .z = s of rain by then,
// both modulo 1024, .w = shine. The numbers come out of half floats, so nothing in them is finer than that allows.
uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform float now = 0.0;
uniform float rained = 0.0;
uniform vec3 dry = vec3(0.03, 0.005, 0.003);
uniform vec3 washed = vec3(0.15, 0.04, 0.03);
uniform vec2 dries = vec2(30.0, 420.0);
uniform float shines = 240.0;
uniform float stays = 900.0;
uniform float rain = 240.0;
uniform float runs = 9.0;
uniform float spreads = 26.0;
varying flat vec4 info;                // cell, age, share washed out, shine
varying flat vec4 tint;
varying flat float blood;

const float POOL = 7.0;
const float DRIP_A = 18.0;
const float DRIP_B = 19.0;

void vertex() {
	float code = floor(INSTANCE_CUSTOM.x + 0.5);
	float cell = mod(code, 32.0);
	blood = mod(floor(code / 32.0), 2.0);
	float age = mod(now - INSTANCE_CUSTOM.y, 1024.0) * blood;
	float wash = clamp(mod(rained - INSTANCE_CUSTOM.z, 1024.0) / rain, 0.0, 1.0) * blood * floor(code / 64.0);
	info = vec4(cell, age, wash, INSTANCE_CUSTOM.w);
	tint = COLOR;
	vec3 mid = MODEL_MATRIX[3].xyz;
	float big = 1.0 + 0.3 * wash;
	if (cell == POOL && blood > 0.5) {
		big *= mix(0.22, 1.0, sqrt(clamp(age / spreads, 0.0, 1.0)));
	}
	VERTEX = mid + (VERTEX - mid) * big;
	// Towards the eye by a hair, more from afar, where depth gets coarse.
	VERTEX += (CAMERA_POSITION_WORLD - VERTEX) * 0.0012;
}

void fragment() {
	vec2 q = clamp(UV, 0.004, 0.996);
	vec2 at = (vec2(mod(info.x, 8.0), floor(info.x / 8.0)) + q) / vec2(8.0, 4.0);
	vec4 t = textureGrad(atlas, at, dFdx(UV) / vec2(8.0, 4.0), dFdy(UV) / vec2(8.0, 4.0));
	vec3 c = tint.rgb;
	float a = tint.a * t.a;
	float shine = info.w;
	if (blood > 0.5) {
		float old = smoothstep(dries.x, dries.y, info.y);
		c = mix(mix(c, dry, old * 0.9), washed, info.z * 0.6);
		shine = max(shine * (1.0 - smoothstep(shines * 0.15, shines, info.y)), 0.4 * info.z);
		a *= (1.0 - 0.85 * info.z * (1.0 - 0.3 * t.g)) * (1.0 - smoothstep(stays - 90.0, stays, info.y));
		if (info.x == DRIP_A || info.x == DRIP_B) {
			float to = 0.12 + 0.88 * sqrt(clamp(info.y / runs, 0.0, 1.0));
			a *= 1.0 - smoothstep(to - 0.02, to, UV.y);
		}
	}
	// The dents and beads of it, out of how thick it lies.
	vec2 px = vec2(1.0 / 1024.0, 1.0 / 512.0);
	float gx = textureLod(atlas, at + vec2(px.x, 0.0), 0.0).g - textureLod(atlas, at - vec2(px.x, 0.0), 0.0).g;
	float gy = textureLod(atlas, at + vec2(0.0, px.y), 0.0).g - textureLod(atlas, at - vec2(0.0, px.y), 0.0).g;
	NORMAL_MAP = vec3(vec2(0.5) + vec2(-gx, gy) * shine * 0.35, 1.0);
	ALBEDO = c * t.r * 2.0 * (1.0 - 0.15 * shine * t.g);
	ALPHA = a;
	ROUGHNESS = mix(0.9, 0.26, shine * smoothstep(0.1, 0.5, t.g));
	SPECULAR = mix(0.12, 0.35, shine);
}
