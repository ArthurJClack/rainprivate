shader_type spatial;
// Clothes and skin: COLOR = linear color, alpha = weave (1 denim and wool, 0 skin and rubber). UV in m on the cloth.
// UV2.x = pattern, a place in PATTERNS of src/clothing/outfit.gd, UV2.y = part of them (Targets.Zone) * 2 + how high up, m.
#include "res://src/render/noise.gdshaderinc"

#include "res://src/render/drops.gdshaderinc"
global uniform float wetness;
global uniform vec4 air;               // wind to x, wind to z, haze, rain
varying vec3 wp;
uniform float soaks = 0.8;               // how much of it cloth shows
uniform float soaked = 0.0;              // what they got wet with themselves
uniform float dirt = 0.0;
uniform float blood = 0.0;
uniform float torn = 0.0;
uniform float dye = 0.0;                 // red, from a pack between stolen bills
uniform vec2 wounds[7];                  // by zone: how bad 0 .. 1, how high up they are, m in the rest pose
varying vec2 hurt;
varying float high;
varying flat float pat;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	pat = UV2.x;
	hurt = wounds[clamp(int(UV2.y * 0.5), 0, 6)];
	high = mod(UV2.y, 2.0);
}

// Bands w wide, one every `by` m, fading out where they get too thin to see.
float bands(float at, float by, float w) {
	float f = fwidth(at) / by;
	float x = abs(fract(at / by) - 0.5) * by;
	return mix(1.0 - smoothstep(w * 0.5 - fwidth(at), w * 0.5 + fwidth(at), x), w / by, smoothstep(0.3, 1.0, f));
}

vec3 pattern(vec3 c, vec2 uv, inout float weave) {
	float light = dot(c, vec3(0.3, 0.6, 0.1));
	vec3 other = light > 0.09 ? c * 0.3 : c * 2.4 + 0.05;
	if (pat < 1.5) {                     // plaid
		float a = bands(uv.x, 0.085, 0.036);
		float b = bands(uv.y, 0.085, 0.036);
		c = mix(c, other, 0.42 * a + 0.42 * b);
		return mix(c, vec3(0.5, 0.47, 0.4), 0.35 * max(bands(uv.x + 0.042, 0.085, 0.006), bands(uv.y + 0.042, 0.085, 0.006)));
	}
	if (pat < 2.5) return mix(c, other, 0.75 * bands(uv.y, 0.062, 0.024));
	if (pat < 3.5) {                     // camo
		float n = vnoise(uv * 19.0);
		float m = vnoise(uv * 27.0 + 40.0);
		return n > 0.6 ? c * 0.38 : (m > 0.62 ? c * 1.5 : c);
	}
	if (pat < 4.5) return c * (1.0 - 0.35 * bands(uv.x, 0.014, 0.004)) * (0.9 + 0.1 * bands(uv.y, 0.010, 0.005));
	if (pat < 5.5) return c * (1.0 - 0.45 * bands(uv.y, 0.075, 0.008));      // quilted
	if (pat < 6.5) {                     // tape that shines in headlights
		weave = 0.2;
		return mix(c, vec3(0.75), bands(uv.y + 0.02, 0.19, 0.05));
	}
	if (pat < 7.5) return mix(c, other, 0.25 * max(bands(uv.x, 0.05, 0.004), bands(uv.y, 0.05, 0.004)));
	if (pat < 8.5) return c * (0.82 + 0.36 * vnoise(uv * vec2(60.0, 9.0)));  // denim
	weave = 0.1;                         // leather
	return c * (0.8 + 0.3 * vnoise(uv * 30.0));
}

void fragment() {
	float d = length(VERTEX);
	float cloth = COLOR.a;
	vec3 c = COLOR.rgb;
	if (pat > 0.5) c = pattern(c, UV, cloth);
	float weave = cloth * fade(d, 0.8, 3.0);
	float folds = vnoise(vec2(UV.x * 22.0, high * 9.0));      // on the cloth, not in the air: VERTEX has the pose in it
	float thread = vnoise(UV * 420.0) * 0.5 + 0.5 * step(0.5, fract((UV.x + UV.y) * 160.0));
	c *= (0.82 + 0.30 * mix(0.5, folds, cloth)) * mix(1.0, 0.8 + 0.4 * thread, weave * 0.6);
	// Black cloth is a dark gray, and the nap of it catches light along the edges: without both, people in black are holes.
	float edge = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	c += vec3(0.058, 0.058, 0.062) * cloth * (0.5 + folds) * (1.0 - smoothstep(0.0, 0.16, dot(c, vec3(0.3, 0.6, 0.1))));
	c += (c * 0.6 + 0.06) * cloth * edge * edge * edge;
	if (dirt + blood > 0.01) {
		float smear = vnoise(UV * 14.0) * 0.6 + vnoise(UV * 43.0) * 0.4;
		c = mix(c, vec3(0.055, 0.040, 0.026) * (0.6 + smear), smoothstep(1.0 - dirt * 0.8, 1.15 - dirt * 0.6, smear) * 0.85);
		float spots = vnoise(UV * 23.0 + 7.0) * 0.65 + vnoise(UV * 71.0) * 0.35;
		c = mix(c, vec3(0.085, 0.004, 0.004), smoothstep(1.0 - blood * 0.46, 1.05 - blood * 0.42, spots) * 0.92);
	}
	if (dye > 0.01) {                    // a cloud of it: from the chest out, thick in the middle, dust and drops at the edge
		float cloud = vnoise(UV * 6.0 + 2.0) * 0.45 + vnoise(UV * 31.0) * 0.35 + vnoise(UV * 160.0) * 0.2;
		float near = 1.0 - smoothstep(0.15, 0.95, abs(high - 1.12));
		c = mix(c, vec3(0.42, 0.006, 0.075) * (0.7 + 0.5 * cloud), smoothstep(1.05 - dye * (0.45 + 0.45 * near), 1.22 - dye * (0.45 + 0.45 * near), cloud + 0.25 * near) * 0.95);
	}
	if (torn > 0.05) {                   // slits, dark inside, frayed at the edge
		float r = vnoise(UV * vec2(9.0, 34.0) + 3.0);
		c = mix(c, c * 1.6 + 0.02, smoothstep(0.90 - torn * 0.2, 0.93 - torn * 0.2, r) * cloth);
		c = mix(c, c * 0.16 + vec3(0.030, 0.020, 0.014), smoothstep(0.93 - torn * 0.2, 0.95 - torn * 0.2, r) * cloth);
	}
	float fresh = 0.0;
	if (hurt.x > 0.01) {                 // soaked through from where it went in, and further down than up
		float s = vnoise(UV * 17.0 + 31.0) * 0.6 + vnoise(UV * vec2(64.0, 13.0)) * 0.4;
		float off = high - hurt.y;
		float reach = off > 0.0 ? off / (0.05 + 0.07 * hurt.x) : -off / (0.09 + 0.30 * hurt.x * (0.5 + vnoise(vec2(UV.x * 55.0, 3.0))));
		float lo = 0.12 + 0.75 * smoothstep(0.15, 1.0, reach) + 0.25 * (1.0 - hurt.x);
		c = mix(c, c * vec3(0.55, 0.16, 0.14) + vec3(0.03, 0.001, 0.001), smoothstep(lo - 0.16, lo, s) * 0.8 * step(reach, 1.6));
		fresh = smoothstep(lo, lo + 0.07, s) * step(reach, 1.3);
		c = mix(c, vec3(0.100, 0.004, 0.003), fresh * 0.95);
	}
	float damp = max(wetness * soaks * smoothstep(0.1, 0.9, NORMAL.y + folds * 0.5), soaked) * COLOR.a;
	ALBEDO = c * (1.0 - 0.42 * damp);
	ROUGHNESS = mix(0.55, 0.92, cloth) - 0.28 * damp - 0.4 * fresh;
	SPECULAR = 0.25;
	if (cloth < 0.6 && air.w > 0.02 && d < 9.0) {      // skin, leather and rubber: it runs off and leaves a shine
		vec2 water = running(vec2(UV.x, high) * 2.5, TIME, air.w);
		float slick = smoothstep(0.05, 0.5, air.w) * open_sky(wp, CAMERA_POSITION_WORLD, air.xy) * (1.0 - cloth) * fade(d, 5.0, 9.0);
		ROUGHNESS = mix(ROUGHNESS, 0.26 - 0.14 * water.y, slick * (0.6 + 0.4 * water.x));
		SPECULAR = mix(SPECULAR, 0.42, slick);
	}
}
