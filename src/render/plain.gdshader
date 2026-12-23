shader_type spatial;
// One layer of the road set on anything with UVs in meters: sidewalks, bridge decks, piers.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/materials.gdshaderinc"

uniform float layer = 3.0;
uniform float wetness = 0.45;
uniform float wet_response = 0.5;

void fragment() {
	float d = length(VERTEX);
	Mat m = with_grain(mat_at(layer, UV), layer, UV, d);
	float big = vnoise(UV * 0.31) * 0.6 + vnoise(UV * 0.09 + 4.0) * 0.4;
	float wet = wetness * wet_response * smoothstep(0.25, 0.75, big);
	ALBEDO = m.color * (0.30 + 0.26 * big) * COLOR.rgb * (1.0 - 0.45 * wet);
	ROUGHNESS = mix(m.rough, 0.4, wet);
	SPECULAR = 0.3;
	AO = m.ao;
	NORMAL = bumped(NORMAL, m.bump, VERTEX, UV, 1.0);
}
