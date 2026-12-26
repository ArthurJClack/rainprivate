shader_type spatial;
// Stands behind the windows and doors of a building whose rooms are only there for whoever is close
// (src/interiors/interiors.gd). UV2.y of 1 or more = a window: which room, in which colors (pane() in src/render/window_rooms.gd), COLOR = how
// wide and tall it is, UV2.x = lit at night. UV2.y of 0 = a shut door, COLOR = its own.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/bumped.gdshaderinc"
#include "res://src/render/window_rooms.gdshaderinc"

global uniform float wetness;
global uniform vec4 air;               // wind to x, wind to z, haze, rain
uniform float night = 0.0;
const float NEAR = 26.0;           // m, closer than Interiors.SHOWN
varying vec3 look;
varying vec3 out_of_wall;
varying flat vec2 info;

void vertex() {
	look = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	out_of_wall = NORMAL;
	info = UV2;
}

void fragment() {
	if (dot(VERTEX, VERTEX) < NEAR * NEAR) {
		discard;
	}
	if (info.y > 0.5) {
		// UV = m from the middle of the room and over its floor, COLOR = how wide, tall it is / 32, 8 (pane() in window_rooms.gd).
		float what = info.y - 1.0;
		float turned = floor(what / 1024.0);
		float shades = floor((what - turned * 1024.0) / 128.0);
		int set = int(what - turned * 1024.0 - shades * 128.0 + 0.5);
		vec2 size = COLOR.rg * vec2(32.0, 8.0);
		vec3 n = normalize(out_of_wall);
		vec3 dir = normalize(look);
		vec3 in_dir = vec3(dir.x * n.z - dir.z * n.x, dir.y, max(-dot(dir, n), 0.02));
		// rain on the glass: from this far it is only a pane that swims
		vec2 on = UV + vec2(fract(info.y * 0.137) * 40.0, 0.0);
		float swim = (vnoise(vec2(on.x * 23.0, on.y * 2.5 + TIME * 0.35 * air.w)) - 0.5) * wetness * fade(length(VERTEX), 40.0, 70.0);
		in_dir = normalize(in_dir + vec3(swim * 0.10, swim * 0.05, 0.0));
		in_dir.z = max(in_dir.z, 0.02);
		vec4 seen = look_in(set, shades, turned > 0.5, vec2(UV.x + size.x * 0.5, UV.y), in_dir, size, max(fwidth(UV.x) + fwidth(UV.y), 0.002) * 0.6, length(VERTEX));
		float lit = info.x > 0.5 ? mix(0.22, 1.25, night) : mix(0.10, 0.02, night);
		ALBEDO = vec3(0.012, 0.015, 0.018);
		ROUGHNESS = 0.06;
		SPECULAR = 0.6;
		EMISSION = seen.rgb * mix(vec3(0.9, 0.95, 1.0), vec3(1.0, 0.82, 0.60), night) * lit * (1.0 - 0.35 * seen.a * (1.0 - night)) * (1.0 - 0.7 * pow(1.0 - in_dir.z, 4.0));
		NORMAL = bumped(NORMAL, vec2(swim * 0.16, 0.0), VERTEX, on, 1.0);
	} else {
		ALBEDO = COLOR.rgb;
		ROUGHNESS = 0.6;
	}
}
