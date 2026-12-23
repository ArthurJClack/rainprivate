// A car's dents: src/vehicles/dents.gd's grid as a small 3D texture. Shared by its body and its glass.
uniform sampler3D dents : filter_linear, repeat_disable;
uniform bool dented = false;
uniform vec3 part_at = vec3(0.0);       // where this piece sits in the car
uniform vec3 grid_lo = vec3(0.0);
uniform vec3 grid_size = vec3(1.0);
const vec3 GRID = vec3(5.0, 4.0, 11.0);

vec4 dent_at(vec3 p) {
	vec4 s = textureLod(dents, ((p - grid_lo) / grid_size * (GRID - 1.0) + 0.5) / GRID, 0.0);
	return vec4((s.xyz * 255.0 - 128.0) / 127.0 * 0.7, s.a);
}

uniform int hole_count = 0;
uniform vec4 holes[16];                 // where a bullet went in, and the axis it came along

// m to the nearest hole, on the side it came from.
float hole(vec3 p) {
	float d = 9.0;
	for (int i = 0; i < hole_count; i++) {
		vec3 v = p - holes[i].xyz;
		vec3 along = vec3(holes[i].w < 0.5 ? 1.0 : 0.0, abs(holes[i].w - 1.0) < 0.5 ? 1.0 : 0.0, holes[i].w > 1.5 ? 1.0 : 0.0);
		if (abs(dot(v, along)) < 0.3) {
			d = min(d, length(v - v * along));
		}
	}
	return d;
}

// Moves a point and turns its normal. Gives back how crumpled it is there.
float dent(inout vec3 v, inout vec3 n) {
	vec3 p = v + part_at;
	vec4 d = dent_at(p);
	const float STEP = 0.14;
	vec3 dx = (dent_at(p + vec3(STEP, 0.0, 0.0)).xyz - dent_at(p - vec3(STEP, 0.0, 0.0)).xyz) / (2.0 * STEP);
	vec3 dy = (dent_at(p + vec3(0.0, STEP, 0.0)).xyz - dent_at(p - vec3(0.0, STEP, 0.0)).xyz) / (2.0 * STEP);
	vec3 dz = (dent_at(p + vec3(0.0, 0.0, STEP)).xyz - dent_at(p - vec3(0.0, 0.0, STEP)).xyz) / (2.0 * STEP);
	v += d.xyz;
	n = normalize(n - vec3(dot(dx, n), dot(dy, n), dot(dz, n)) + n * 0.001);
	return d.a;
}
