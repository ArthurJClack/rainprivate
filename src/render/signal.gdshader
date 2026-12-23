shader_type spatial;
render_mode unshaded, shadows_disabled;
// A lit lamp of a traffic light: round, brightest in the middle.

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	if (r > 0.95) {
		discard;
	}
	ALBEDO = COLOR.rgb * mix(1.3, 0.75, r);
}
