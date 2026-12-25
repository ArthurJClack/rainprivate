shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Car windows: darker and shinier the flatter you look along them, wet on the outside. UV2.x = which pane, UV = where in
// it: a windshield cracks and stays, the others are whole or crumbs.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/dents.gdshaderinc"
global uniform float wetness;
global uniform vec4 air;                // wind to x, wind to z, haze, rain
uniform float tint = 0.5;
uniform int panes = 0;                  // 2 bits each: whole, cracked, gone
uniform vec2 wipe = vec2(-1.0, 1.0);    // the wipers: how far round (0 .. TAU, down again at TAU; less than 0: parked), s a round takes
const vec2 SCREEN = vec2(1.34, 0.72);   // m, about, for every windshield
varying vec3 rest;
varying flat float which;

void vertex() {
	rest = VERTEX;
	which = UV2.x;
	if (dented) {
		dent(VERTEX, NORMAL);
	}
}

// Cracks run out from where it was hit, with a few rings across. thin: half a line, m: a hair from the seat, about a pixel
// from the street.
float web(vec2 p, float seed, float thin) {
	float r = length(p) + 0.0001;
	float a = atan(p.y, p.x) / 6.2832 + 0.5;
	float n = 17.0;
	float bend = (vnoise(vec2(a * 9.0, r * 7.0 + seed)) - 0.5) * 0.5;
	float s = a * n + bend;
	float ray = abs(fract(s) - 0.5) / n * 6.2832 * r;
	float ends = 0.25 + 1.1 * h21(vec2(floor(s), seed));
	float line = smoothstep(thin, thin * 0.35, ray) * step(r, ends);
	float ring = r * 11.0 + (h21(vec2(floor(s), floor(r * 11.0) + seed)) - 0.5) * 0.35;
	line = max(line, smoothstep(thin * 15.0, thin * 5.0, abs(fract(ring) - 0.5)) * step(r, ends * 0.55) * 0.8);
	return max(line, smoothstep(0.06, 0.0, r) * 0.9);
}

// The arm that reaches here: x = how far out along it (m), y = how far round it is (0 .. 1 of its swing).
vec2 arm(vec2 p, float at) {
	vec2 d = p - vec2(at * SCREEN.x, -0.045);
	return vec2(length(d), (atan(d.y, d.x) - 0.09) / 1.72);
}

void fragment() {
	int how = panes >> (int(which + 0.5) * 2) & 3;
	if (how == 2) {                                      // crumbs left in the frame
		vec2 e = min(UV, 1.0 - UV);
		if (min(e.x, e.y) > 0.035 + 0.075 * vnoise(rest.zy * 23.0 + rest.x * 17.0) * step(0.45, vnoise(rest.zy * 4.0 + rest.x * 5.0))) {
			discard;
		}
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	float d = length(VERTEX);
	float drops = smoothstep(0.70, 0.80, vnoise(vec2(rest.x * 70.0 + rest.z * 60.0, rest.y * 62.0))) * wetness * fade(d, 1.5, 7.0);
	// Rain runs down it.
	float lane = floor(rest.x * 38.0 + rest.z * 34.0);
	float run = fract(rest.y * 1.7 + TIME * (0.25 + 0.5 * h21(vec2(lane, 3.0))) + h21(vec2(lane, 9.0)));
	drops = max(drops, smoothstep(0.90, 0.99, run) * step(0.62, h21(vec2(lane, floor(TIME * 0.4 + h21(vec2(lane, 5.0)))))) * min(air.w * 2.0, 1.0) * fade(d, 1.5, 7.0));
	float blade = 0.0;
	if (int(which + 0.5) == 0 && how == 0) {
		float swing = wipe.x < 0.0 ? 0.0 : 0.5 - 0.5 * cos(wipe.x);
		for (int i = 0; i < 2; i++) {
			vec2 a = arm(UV * SCREEN, i == 0 ? 0.17 : 0.55);
			float reach = step(0.10, a.x) * step(a.x, 0.60);
			float off = abs(a.y - swing) * 1.72 * a.x;
			blade = max(blade, reach * (1.0 - smoothstep(0.005, 0.005 + max(d * 0.0012, 0.002), off)));
			if (wipe.x >= 0.0 && a.y > 0.0 && a.y < 1.0) {
				// Wiped when it last came by, and the rain has had since then.
				float up = acos(1.0 - 2.0 * a.y);
				float last = wipe.x > 6.2832 - up ? 6.2832 - up : (wipe.x > up ? up : -up);
				float dry = 1.0 - smoothstep(0.0, 5.5, wipe.x - last);
				drops *= 1.0 - reach * dry * 0.95;
			}
		}
	}
	ALBEDO = mix(vec3(0.012, 0.016, 0.016), vec3(0.25, 0.27, 0.28), drops * 0.35);
	ROUGHNESS = 0.05;
	SPECULAR = 0.7;
	ALPHA = clamp((FRONT_FACING ? tint : tint * 0.35) + rim * 0.5 + drops * (FRONT_FACING ? 0.16 : 0.34), 0.0, 0.95);
	ALBEDO = mix(ALBEDO, vec3(0.008), blade);
	ALPHA = max(ALPHA, blade);
	ROUGHNESS = mix(ROUGHNESS, 0.8, blade);
	if (how == 1) {
		vec3 p = rest + part_at;
		float line = 0.0;
		float thin = clamp(d * 0.0012, 0.0009, 0.0035);
		for (int i = 0; i < hole_count; i++) {
			line = max(line, web((p.xy - holes[i].xy) * vec2(1.0, 1.35), float(i) * 3.7, thin));
		}
		if (hole_count == 0) {
			line = max(web(p.xy - vec2(-0.28, 0.72), 2.0, thin), web((p.xy - vec2(0.36, 0.62)) * 1.15, 9.0, thin));
		}
		for (int i = 0; i < hole_count; i++) {
			if (length((p.xy - holes[i].xy) * vec2(1.0, 1.35)) < 0.007) {
				discard;
			}
		}
		line *= fade(d, 14.0, 45.0) * 0.8 + 0.2;
		float haze = 0.10 + 0.12 * vnoise(p.xy * 5.0);
		ALBEDO = mix(ALBEDO, vec3(0.55, 0.60, 0.60), max(line, haze));
		ALPHA = clamp(max(ALPHA + haze * 0.5, line * 0.9), 0.0, 0.97);
		ROUGHNESS = mix(0.05, 0.4, line);
	}
}
