// Street lamps in wet ground: a long smear on the wet, a clear picture in a puddle. src/view/lamplight.gd says where they are.
const int MIRRORED = 12;
uniform vec4 lamps[MIRRORED];          // where it hangs, as drawn; w = how bright
uniform vec3 lamp_colors[MIRRORED];
uniform int lamps_lit = 0;

// p: point on the ground, eye: camera, both in the world. wet and puddle 0 .. 1, stir: how the surface tips there, rain 0 .. 1.
vec3 lamp_mirror(vec3 p, vec3 eye, float wet, float puddle, vec2 stir, float rain) {
	vec3 sum = vec3(0.0);
	if (lamps_lit == 0 || max(wet, puddle) < 0.05) {
		return sum;
	}
	vec3 v = normalize(p - eye);
	vec3 r = reflect(v, normalize(vec3(stir.x, 1.0, stir.y)));
	vec2 side = normalize(vec2(-v.z, v.x) + 1e-5);
	float shine = 0.04 + 0.96 * pow(1.0 - clamp(-v.y, 0.0, 1.0), 5.0);
	vec2 clear = vec2(0.016 + 0.012 * rain, 0.03 + 0.10 * rain);
	vec2 smear = vec2(0.05, 0.30);
	for (int i = 0; i < lamps_lit; i++) {
		vec3 to = lamps[i].xyz - p;
		vec3 d = normalize(to) - r;
		vec2 off = vec2(dot(d.xz, side), d.y);
		if (dot(to, r) <= 0.0 || abs(off.x) > 0.2) {
			continue;
		}
		vec2 a = off / clear;
		vec2 b = off / smear;
		sum += lamp_colors[i] * lamps[i].w * (exp(-dot(a, a)) * puddle * 7.0 / (1.0 + 2.0 * rain) + exp(-dot(b, b)) * wet * (1.0 - puddle * 0.5) * 1.8);
	}
	return sum * shine;
}
