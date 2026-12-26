shader_type spatial;
render_mode cull_disabled;
// A fishing rod that bends toward its line. src/view/fishing_view.gd has the same bow for where the tip is.
uniform float bow = 0.0;               // m the tip is off
uniform float long_ = 2.1;

void vertex() {
	float t = max(VERTEX.y, 0.0) / long_;
	VERTEX.z -= bow * t * t;
	VERTEX.y -= abs(bow) * 0.28 * t * t;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.45;
}
