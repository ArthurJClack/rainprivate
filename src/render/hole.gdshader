shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// Bullet holes: a dark middle and a chipped rim in the color of the stuff. COLOR = linear dust color.
varying flat float seed;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec2 q = floor(UV * 14.0) / 13.0 * 2.0 - 1.0;
	float a = atan(q.y, q.x);
	float r = length(q) * (1.0 + 0.22 * sin(a * 3.0 + seed * 40.0) + 0.16 * sin(a * 7.0 + seed * 90.0));
	if (r > 0.85) {
		discard;
	}
	ALBEDO = r < 0.36 ? vec3(0.004) : COLOR.rgb * mix(0.5, 1.0, r);
	ALPHA = r < 0.36 ? 1.0 : 0.75 * (1.0 - smoothstep(0.5, 0.85, r));
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
