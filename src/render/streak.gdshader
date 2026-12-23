shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Tracers and muzzle flashes: light only. COLOR = linear color, alpha = strength; UV.x across.
void fragment() {
	float k = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALBEDO = COLOR.rgb * COLOR.a * k * k * 2.0;
}
