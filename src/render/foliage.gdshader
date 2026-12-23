shader_type spatial;
render_mode cull_disabled;
// Trees: vertex color, darker low down and inside, a little sway.
#include "res://src/render/noise.gdshaderinc"

varying float seed;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	seed = h21(mod(floor(at.xz), 128.0));
	float k = max(VERTEX.y - 2.0, 0.0) * 0.004;
	VERTEX.xz += vec2(sin(TIME * 1.1 + seed * 6.28), cos(TIME * 0.9 + seed * 9.0)) * k * k * 6.0;
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(vec3(0.75, 0.85, 0.8), vec3(1.35, 1.15, 0.85), seed);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
