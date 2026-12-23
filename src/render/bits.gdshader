shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Dust, sparks, smoke, casings: one square each, all in one draw call. COLOR = linear color and how much is left of it,
// INSTANCE_CUSTOM.x = 0 lit like dust .. 1 glows, .y = seed.
varying flat vec4 info;

void vertex() {
	info = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = floor(UV * 8.0) / 7.0 * 2.0 - 1.0;
	float edge = fract(sin(dot(floor(UV * 8.0) + info.y * 57.0, vec2(12.9898, 78.233))) * 43758.5453);
	float cover = (1.0 - smoothstep(0.35, 1.05, length(p) + (edge - 0.5) * 0.5 * (1.0 - info.x))) * COLOR.a;
	// Screen-door instead of blending: no sorting, and it suits the look.
	float grid = fract(dot(floor(FRAGCOORD.xy), vec2(0.7548776662, 0.5698402910)));
	if (cover <= grid) {
		discard;
	}
	ALBEDO = COLOR.rgb * (1.0 - info.x);
	EMISSION = COLOR.rgb * info.x;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.6));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
