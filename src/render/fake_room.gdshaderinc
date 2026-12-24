// A made-up room behind a window. Needs noise.gdshaderinc before it.
const vec3 ROOM = vec3(5.0, 3.1, 4.0);  // m along the wall, up, deep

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
