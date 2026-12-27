shader_type spatial;
render_mode cull_disabled;
// The water in a storm drain. UV = m across, m along; it runs toward +y. `fast`: m/s.
#include "res://src/render/noise.gdshaderinc"
uniform float fast = 0.5;
uniform float sea = -999.0;         // m: nothing is seen of it under that, where it falls into the sea
uniform float murk = 0.0;           // 0 a trickle .. 1 brown after hours of rain

float waves(vec2 p, float t) {
	return vnoise(vec2(p.x * 7.0, (p.y - t) * 2.6)) * 0.55 + vnoise(vec2(p.x * 17.0 + 4.0, (p.y - t * 1.35) * 7.0)) * 0.3 + vnoise(vec2(p.x * 5.0 - 9.0, (p.y - t * 0.7) * 1.1)) * 0.4;
}

varying float high;

void vertex() {
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (high < sea) { discard; }
	float t = TIME * fast;
	float d = length(VERTEX);
	vec2 p = UV;
	float e = 0.02;
	float h = waves(p, t);
	float k = 1.0 - smoothstep(6.0, 26.0, d);
	vec3 n = normalize(vec3((h - waves(p + vec2(e, 0.0), t)) * 1.2 * k, 1.0, (h - waves(p + vec2(0.0, e), t)) * 1.2 * k));
	if (!FRONT_FACING) { n = -n; }
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	vec3 c = mix(vec3(0.028, 0.034, 0.026), vec3(0.085, 0.07, 0.045), murk);
	// Foam along the edges and in long threads.
	float side = smoothstep(0.42, 0.62, abs(p.x));
	float thread = smoothstep(0.66, 0.8, vnoise(vec2(p.x * 9.0 + 2.0 * vnoise(vec2(p.y * 0.7 - t * 0.7, 1.0)), (p.y - t) * 0.8)));
	float foam = thread * (0.25 + 0.75 * murk) + side * step(0.6, vnoise((p - vec2(0.0, t)) * 22.0)) * 0.5;
	ALBEDO = mix(c, vec3(0.3, 0.29, 0.25), clamp(foam, 0.0, 1.0) * 0.5 * k);
	ROUGHNESS = mix(0.06, 0.4, foam);
	SPECULAR = 0.6;
}
