shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
// Glass in models: nearly nothing straight on, a sheen the flatter you look along it.
void fragment() {
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = COLOR.rgb * 0.5;
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
	ALPHA = clamp(0.10 + rim * 0.45, 0.0, 0.7);
}
