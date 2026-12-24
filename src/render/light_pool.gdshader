shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// Lamplight on the ground. UV runs -1..1 across the pool, COLOR is the lamp's color, `night` turns it on.

uniform float night = 0.0;
global uniform vec4 air;               // wind to x, wind to z, haze, rain

void vertex() {
	// Drawn a little nearer than it is, so curbs and slopes don't cut it.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 near = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - min(0.6 / max(length(v.xyz), 1.0), 0.2)), 1.0);
	POSITION = PROJECTION_MATRIX * v;
	POSITION.z = near.z / near.w * POSITION.w;
	if (night < 0.01) {
		POSITION = vec4(0.0, 0.0, 2.0, 1.0);
	}
}

void fragment() {
	float r = length(UV);
	float k = max(1.0 - r, 0.0);
	ALBEDO = COLOR.rgb * k * k * (0.35 + 0.65 * k) * 0.34 * night * 3.0 * exp(-length(VERTEX) * (0.0012 + air.z));
}
