shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
// Spray paint on a model: a print without its white paper.
uniform sampler2DArray tex_p : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying flat float layer;

void vertex() {
	layer = floor(UV2.x - 63.999);
}

void fragment() {
	vec3 c = texture(tex_p, vec3(UV, layer)).rgb;
	float a = 1.0 - min(c.r, min(c.g, c.b));
	ALBEDO = max(c - (1.0 - a), 0.0) / max(a, 0.02);
	ROUGHNESS = 0.6;
	ALPHA = a * 0.92;
}
