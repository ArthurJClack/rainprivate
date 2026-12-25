shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Water off the edges of roofs and awnings: each drop hangs, lets go, falls and breaks on what is below.
// COLOR.a: which edge; rgb random. edges: x, y of the edge, z, and which way it runs (0 along x, 1 along z); lands: y below.

uniform vec4 edges[48];
uniform float lands[48];
uniform float amount = 0.0;            // 0 .. 1
uniform vec3 tone = vec3(0.6);
varying float ring;
varying float near;                    // one right in front of the eye would be a white board

void vertex() {
	int e = int(COLOR.a * 47.99);
	vec4 g = edges[e];
	float high = g.y - lands[e];
	float falls = sqrt(max(high, 0.01) * 2.0 / 9.81);
	float t = TIME / 1.3 + COLOR.r * 5.0;
	float turn = mod(floor(t), 61.0);
	float s = fract(t) * 1.3;
	float where_ = fract(COLOR.g + turn * 0.137) - 0.5;
	vec3 at = vec3(g.x, 0.0, g.z) + (g.w > 0.5 ? vec3(0.0, 0.0, where_) : vec3(where_, 0.0, 0.0));
	bool live = lands[e] > -500.0 && COLOR.b < amount && high > 0.6;
	float drop = 0.5 * 9.81 * s * s;
	ring = 0.0;
	if (s < falls) {
		at.y = g.y - drop;
		float long_ = 0.012 + min(s * 0.09, 0.09);
		vec3 side = normalize(cross(CAMERA_POSITION_WORLD - at, vec3(0.0, 1.0, 0.0)));
		at += side * (UV.x - 0.5) * (0.005 + min(length(CAMERA_POSITION_WORLD - at), 12.0) * 0.0009) + vec3(0.0, UV.y * long_, 0.0);
	} else if (s < falls + 0.22) {
		ring = (s - falls) / 0.22;
		at.y = lands[e] + 0.03;
		at += vec3(UV.x - 0.5, 0.0, UV.y - 0.5) * (0.05 + 0.14 * ring);
	} else {
		live = false;
	}
	near = smoothstep(0.5, 2.0, length(CAMERA_POSITION_WORLD - at));
	VERTEX = live ? at : vec3(0.0, -9999.0, 0.0);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float circle = smoothstep(0.55, 0.8, r) * smoothstep(1.0, 0.85, r) * (1.0 - ring) * 0.6;
	ALBEDO = min(tone * 1.5, vec3(1.0));
	ALPHA = (ring > 0.0 ? circle : (1.0 - pow(abs(UV.x * 2.0 - 1.0), 2.0)) * smoothstep(1.0, 0.3, UV.y) * smoothstep(0.0, 0.12, UV.y) * 0.65) * near;
}
