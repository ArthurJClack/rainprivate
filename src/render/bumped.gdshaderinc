#ifndef BUMPED
#define BUMPED
// Turns a slope in UV space into a view-space normal, without needing tangents in the mesh.
vec3 bumped(vec3 normal, vec2 slope, vec3 pos, vec2 uv, float strength) {
	vec3 dx = dFdx(pos);
	vec3 dy = dFdy(pos);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	vec3 a = cross(dy, normal);
	vec3 b = cross(normal, dx);
	vec3 t = a * ux.x + b * uy.x;
	vec3 u = a * ux.y + b * uy.y;
	float s = inversesqrt(max(max(dot(t, t), dot(u, u)), 1e-20));
	return normalize(normal * sqrt(max(1.0 - dot(slope, slope), 0.05)) + (t * slope.x + u * slope.y) * s * strength);
}
#endif
