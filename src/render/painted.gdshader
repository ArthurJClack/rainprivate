shader_type spatial;
// Painted metal, signs, lamps, glass: COLOR = linear color, UV2.x = how brightly it shines at night (by day a fifth).
// UV2.y of 1 or more is a shop window: a room is worked out behind the glass, a different one for every whole number.
#include "res://src/render/noise.gdshaderinc"

uniform float night = 0.0;
uniform float wetness = 0.45;
const vec3 ROOM = vec3(5.0, 3.1, 4.0);  // m along the wall, up, deep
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

// What the ray from the window hits: back wall with shelves of goods, floor, ceiling with lamps, side walls.
vec3 room(vec3 p, vec3 dir, float id, vec3 tint) {
	vec3 cell = vec3(floor(p.x / ROOM.x), 0.0, 0.0);
	p.x = fract(p.x / ROOM.x) * ROOM.x;
	vec3 to = vec3(dir.x > 0.0 ? ROOM.x - p.x : -p.x, dir.y > 0.0 ? ROOM.y - p.y : -p.y, ROOM.z);
	vec3 t = to / (abs(dir) + 0.0001) * sign(to);
	t = abs(t);
	float near = min(t.x, min(t.y, t.z));
	vec3 hit = p + dir * near;
	float deep = hit.z / ROOM.z;
	float h = h21(vec2(id, cell.x));
	vec3 wall = mix(vec3(0.42, 0.36, 0.28), vec3(0.24, 0.32, 0.31), step(0.5, h));
	vec3 c;
	if (near == t.y) {
		c = dir.y > 0.0 ? vec3(0.35) + 2.2 * step(abs(fract(hit.z * 0.7) - 0.5), 0.09) * step(abs(hit.x - ROOM.x * 0.5), 1.4)
			: mix(vec3(0.17, 0.12, 0.08), vec3(0.24), step(0.5, fract(h * 7.0))) * (0.8 + 0.3 * vnoise(hit.xz * 6.0));
	} else {
		float along = near == t.z ? hit.x : hit.z;
		vec2 shelf = vec2(along / 0.34, hit.y / 0.52);
		float good = h21(floor(shelf) + id * 3.1);
		vec2 f = fract(shelf);
		vec3 stuff = vec3(h21(vec2(good, 1.0)), h21(vec2(good, 2.0)), h21(vec2(good, 3.0)));
		stuff = 0.1 + 0.4 * mix(vec3(dot(stuff, vec3(0.333))), stuff, 0.6);
		c = mix(wall, vec3(0.13, 0.09, 0.06), step(f.y, 0.1) * step(hit.y, 2.2));
		c = mix(c, stuff, step(0.1, f.y) * step(f.y, 0.35 + 0.5 * good) * step(0.12, f.x) * step(0.25, good) * step(hit.y, 2.2));
	}
	// A counter or a table halfway in.
	float tc = (ROOM.z * 0.5 - p.z) / max(dir.z, 0.001);
	vec3 q = p + dir * tc;
	float left = 0.6 + 1.6 * h;
	if (tc < near && q.y < 1.0 && q.x > left && q.x < left + 2.1) {
		c = mix(vec3(0.20, 0.12, 0.07), vec3(0.3, 0.29, 0.26), step(0.93, q.y));
		deep = 0.5;
	}
	return c * tint * (1.1 - 0.55 * deep);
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
