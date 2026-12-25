shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Tire smoke, dust, spray, steam, exhaust: one square each that faces us, all in one draw call. COLOR = linear color and how
// thick it is, INSTANCE_CUSTOM.x = 1 glows (sparks), .y = seed, .z = 1 a hard little thing and not a cloud. src/view/tire_fx.gd
varying flat vec4 info;
varying flat vec4 tint;

float lump(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.9898, 78.233)), dot(i + vec2(1.0, 0.0), vec2(12.9898, 78.233)), dot(i + vec2(0.0, 1.0), vec2(12.9898, 78.233)), dot(i + vec2(1.0, 1.0), vec2(12.9898, 78.233)))) * 4375.85453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void vertex() {
	info = INSTANCE_CUSTOM;
	tint = COLOR;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float s = info.y * 57.0;
	float n = lump(UV * 3.0 + s) * 0.65 + lump(UV * 7.0 + s * 1.7) * 0.35;
	float cloud = (1.0 - smoothstep(0.25, 1.0, length(p) + (n - 0.5) * 0.7)) * (0.55 + 0.6 * n) * (1.0 - smoothstep(0.72, 1.0, length(p)));      // gone before the square ends
	float bead = 1.0 - smoothstep(0.5, 0.9, length(p));
	ALPHA = clamp(mix(cloud, bead, info.z) * tint.a, 0.0, 1.0);
	ALBEDO = tint.rgb * (1.0 - info.x);
	EMISSION = tint.rgb * info.x;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(p * vec2(0.4, -0.4), 0.5));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
