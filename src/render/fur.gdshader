shader_type spatial;
render_mode cull_disabled;
// Short fur (src/view/dog_mesh.gd): the color comes with the vertices (alpha 0 = with dark spots on it), hairs lie along the spine and catch light at the edge.

varying vec3 at;
varying float spotted;


float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}


float hairs(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}


void vertex() {
	at = VERTEX + 4.0 + UV.x;
	spotted = 1.0 - COLOR.a;
}


void fragment() {
	float close = 1.0 - smoothstep(4.0, 11.0, -VERTEX.z);
	float tuft = hairs(at * vec3(34.0, 34.0, 13.0));
	float hair = mix(0.5, hairs(at * vec3(210.0, 210.0, 46.0)), close);
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	vec3 coat = mix(COLOR.rgb, vec3(0.03, 0.027, 0.025), spotted * smoothstep(0.62, 0.68, hairs(at * 26.0) + 0.06 * hair));
	ALBEDO = coat * (0.62 + 0.36 * tuft + 0.40 * hair) * (1.0 + 0.5 * edge);
	ROUGHNESS = 0.93;
	SPECULAR = 0.25;
}
