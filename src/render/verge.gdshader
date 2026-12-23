shader_type spatial;
// The strip between a road's edge and the ground: gravel at the road, dirt below. UV.x = m from the center line.
#include "res://src/render/noise.gdshaderinc"

void fragment() {
	float d = length(VERTEX);
	float n = vnoise(UV * 3.0);
	float g = mix(0.5, vnoise(UV * 22.0), fade(d, 10.0, 45.0));
	ALBEDO = mix(vec3(0.085, 0.072, 0.052), vec3(0.17, 0.155, 0.13), g * 0.7 + n * 0.3);
	ROUGHNESS = 0.97;
	SPECULAR = 0.2;
}
