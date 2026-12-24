shader_type spatial;
// Stands behind the windows and doors of a building whose rooms are only there for whoever is close
// (src/interiors/interiors.gd). COLOR = the light inside, or the door's own color. UV2.x = lit at night,
// UV2.y of 1 or more = a window, a different room for every whole number; 0 = a shut door.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/fake_room.gdshaderinc"

uniform float night = 0.0;
const float NEAR = 26.0;           // m, closer than Interiors.SHOWN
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
	if (dot(VERTEX, VERTEX) < NEAR * NEAR) {
		discard;
	}
	if (info.y > 0.5) {
		vec3 n = normalize(out_of_wall);
		vec3 right = vec3(n.z, 0.0, -n.x);
		vec3 dir = normalize(look);
		vec3 in_dir = vec3(dot(dir, right), dir.y, max(-dot(dir, n), 0.02));
		vec3 c = room(vec3(dot(at, right) + 200.0, clamp(UV.y + 1.7, 0.01, ROOM.y - 0.01), 0.0), in_dir, floor(info.y), mix(vec3(0.8, 0.85, 0.9), COLOR.rgb, night));
		ALBEDO = vec3(0.015, 0.018, 0.02);
		ROUGHNESS = 0.06;
		SPECULAR = 0.6;
		EMISSION = c * (info.x > 0.5 ? mix(0.2, 1.2, night) : mix(0.08, 0.02, night));
	} else {
		ALBEDO = COLOR.rgb;
		ROUGHNESS = 0.6;
	}
}
