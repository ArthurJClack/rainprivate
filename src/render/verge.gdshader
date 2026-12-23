shader_type spatial;
// The strip between a road's edge and the ground: gravel at the road, dirt below. UV.x = m from the center line.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/materials.gdshaderinc"

void fragment() {
	Mat m = with_grain(mat_at(2.0, UV), 2.0, UV, length(VERTEX));
	ALBEDO = m.color * (0.55 + 0.4 * vnoise(UV * vec2(0.8, 0.15)));
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	AO = m.ao;
	NORMAL = bumped(NORMAL, m.bump, VERTEX, UV, 1.0);
}
