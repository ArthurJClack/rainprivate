shader_type spatial;
// The strip between a road's edge and the ground: gravel at the road, dirt below. UV.x = m from the center line, UV2 = (where it begins, how wide it is):
// grass comes in from the far side.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"
#include "res://src/render/materials.gdshaderinc"

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	Mat m = with_grain(mat_at(2.0, UV), 2.0, UV, length(VERTEX));
	ALBEDO = m.color * (0.55 + 0.4 * vnoise(UV * vec2(0.8, 0.15)));
	if (UV2.y > 0.0) {
		float out_ = (abs(UV.x) - UV2.x) / UV2.y;
		float tuft = smoothstep(0.42, 0.62, out_ * 0.62 + (vnoise(wp.xz * 0.35) - 0.5) * 0.35 + (vnoise(wp.xz * 5.0) - 0.5) * 0.45);
		ALBEDO *= 0.72;
		ALBEDO = mix(ALBEDO, mix(vec3(0.070, 0.082, 0.026), vec3(0.120, 0.108, 0.042), vnoise(wp.xz * 0.9)) * (0.65 + 0.7 * vnoise(wp.xz * 19.0)), tuft);
	}
	ALBEDO = mix(ALBEDO, snow_at(wp, length(VERTEX)), snowed(wp, 1.0));
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	AO = m.ao;
	NORMAL = bumped(NORMAL, m.bump, VERTEX, UV, 1.0);
}
