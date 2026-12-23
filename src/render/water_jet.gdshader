shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Water standing up out of a broken hydrant: one upright square that turns to the camera. Narrow and dense at the
// bottom, wide and torn at the top where it falls back.

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 to_eye = (INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz) * vec3(1.0, 0.0, 1.0);
	vec3 z = normalize(to_eye + vec3(0.0001, 0.0, 0.0));
	vec3 x = cross(vec3(0.0, 1.0, 0.0), z);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(x, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(z, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float h = 1.0 - UV.y;
	float x = abs(UV.x * 2.0 - 1.0);
	// The core shoots up and slows, the outside falls back past it.
	float core = 0.10 + 0.22 * h * h;
	float up = noise(vec2(UV.x * 16.0, h * 7.0 - TIME * 7.0 * (1.2 - h * 0.6)));
	float down = noise(vec2(UV.x * 20.0 + 7.0, h * 9.0 + TIME * 5.0));
	float skirt = 0.22 + 0.6 * h;
	float a = (1.0 - smoothstep(core * 0.6, core, x + (up - 0.5) * 0.12)) * (0.65 + 0.45 * up);
	a = max(a, (1.0 - smoothstep(skirt * 0.4, skirt, x)) * smoothstep(0.42, 0.75, down) * 0.75);
	a *= 1.0 - smoothstep(0.72, 1.0, h + (up - 0.5) * 0.35);
	float grid = fract(dot(floor(FRAGCOORD.xy), vec2(0.7548776662, 0.5698402910)));
	if (a <= grid) {
		discard;
	}
	ALBEDO = mix(vec3(0.24, 0.30, 0.34), vec3(0.52, 0.58, 0.62), up);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.8));
	ROUGHNESS = 0.4;
	SPECULAR = 0.3;
}
