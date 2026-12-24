shader_type spatial;
// Painted metal, signs, lamps, glass: COLOR = linear color, UV2.x = how brightly it shines at night (by day a fifth).
// UV2.y of 1 or more is a shop window: a room is worked out behind the glass, a different one for every whole number.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/fake_room.gdshaderinc"

uniform float night = 0.0;
global uniform float wetness;
varying vec3 at;
varying vec3 look;
varying vec3 out_of_wall;
varying flat vec2 info;

void vertex() {
	at = VERTEX;
	look = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	out_of_wall = NORMAL;
	info = UV2;
}

void fragment() {
	float d = length(VERTEX);
	if (info.y > 0.5) {
		vec3 n = normalize(out_of_wall);
		vec3 right = vec3(n.z, 0.0, -n.x);
		vec3 dir = normalize(look);
		vec3 in_dir = vec3(dot(dir, right), dir.y, max(-dot(dir, n), 0.02));
		vec3 c = room(vec3(dot(at, right) + 200.0, clamp(UV.y + 1.7, 0.01, ROOM.y - 0.01), 0.0), in_dir, floor(info.y), mix(vec3(0.8, 0.85, 0.9), COLOR.rgb, night));
		float lit = info.x > 0.5 ? mix(0.2, 1.2, night) : mix(0.08, 0.02, night);
		ALBEDO = vec3(0.015, 0.018, 0.02);
		ROUGHNESS = 0.06;
		SPECULAR = 0.6;
		EMISSION = c * lit;
	} else {
		float shine = info.x;
		float dirt = vnoise(at.xz * 1.7 + at.y * 2.3) * 0.6 + vnoise(vec2(at.x + at.z, at.y * 0.4) * 5.0) * 0.4;
		ALBEDO = COLOR.rgb * (shine > 0.05 ? 1.0 : 0.82 + 0.4 * dirt * fade(d, 20.0, 90.0));
		ROUGHNESS = shine > 0.05 ? 0.25 : mix(0.55, 0.3, wetness * dirt);
		SPECULAR = 0.4;
		EMISSION = COLOR.rgb * shine * mix(0.18, 1.0, night);
	}
}
