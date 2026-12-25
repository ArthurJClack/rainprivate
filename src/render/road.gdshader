shader_type spatial;
// Every road. UV = (m right of the center line, m along), UV2 = (half width, look).
// Looks: 0 painted tarmac, 1 plain old tarmac, 2 broken tarmac, 3 gravel, 4 junction patch, 5 white paint (crosswalks),
// 6 painted, all lanes one way (freeways: flat), 7 painted and flat, 8 a flat junction.
// Potholes, patches and manhole covers are where src/world/underfoot.gd has them for the wheels: change both or neither.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"
#include "res://src/render/materials.gdshaderinc"
#include "res://src/render/lamp_mirror.gdshaderinc"

global uniform float wetness;
global uniform float pools;
global uniform vec4 air;               // wind to x, wind to z, haze, rain
global uniform vec2 world_offset;
varying float high;
varying vec2 spot;                     // world, for what the wheels feel: src/world/underfoot.gd has the same formulas
varying flat float look;
varying flat float oneway;
varying flat float stripe;
varying flat float even;               // 1 = a freeway: nothing to feel
varying float half_w;

void vertex() {
	even = step(5.5, UV2.y);
	oneway = even * step(UV2.y, 6.5);
	stripe = step(4.5, UV2.y) - even;
	look = UV2.y > 7.5 || stripe > 0.5 ? 4.0 : (even > 0.5 ? 0.0 : UV2.y);
	half_w = UV2.x;
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz + world_offset;
}

float line(float x, float at, float w, float px) {
	return 1.0 - smoothstep(w * 0.5, w * 0.5 + px, abs(x - at));
}

float bad_at(vec2 p) {
	return smoothstep(0.3, 0.8, wnoise(p / 96.0 + 5.0));
}

void fragment() {
	float d = length(VERTEX);
	float x = UV.x;
	float s = UV.y;
	float px = max(fwidth(x), 0.01);
	float near = fade(d, 12.0, 50.0);
	bool loose = look > 2.5 && look < 3.5;
	float layer = loose ? 2.0 : (look > 0.5 && look < 2.5 ? 1.0 : 0.0);
	Mat m = with_grain(mat_at(layer, UV), layer, UV, d);
	float grain = m.height;
	float blotch = vnoise(UV * vec2(0.35, 0.12)) * 0.6 + vnoise(UV * 1.1 + 7.0) * 0.4;
	vec3 c;
	float rough = 0.9;
	float low = 0.0;                    // where water lies
	float metal = 0.0;
	if (loose) {
		float ruts = exp(-pow((abs(x) - half_w * 0.42) / 0.35, 2.0));
		c = m.color * mix(1.0, 0.62, ruts * 0.8) * (0.55 + 0.5 * blotch);
		m.bump *= 1.0 - 0.6 * ruts;
		low = ruts * smoothstep(0.55, 0.8, blotch);
	} else {
		float age = look < 0.5 ? 0.25 : (look < 1.5 ? 0.6 : (look < 2.5 ? 1.0 : 0.35));
		c = m.color * mix(1.15, 0.85, age) * (0.78 + 0.35 * blotch);
		// darker wheel tracks
		if (look < 3.5) {
			c *= 1.0 - 0.13 * exp(-pow((abs(abs(x) - half_w * 0.5) - 0.75) / 0.3, 2.0));
		}
		// repairs: a sunken or a raised rectangle with a seam of tar round it
		float seam = 0.0;
		if (even < 0.5 && look != 3.0) {
			vec2 pi = floor(spot / 12.8);
			vec2 ph = mod(pi, 256.0);
			if (h21(ph + 61.0) < 0.22 + 0.5 * bad_at((pi + 0.5) * 12.8)) {
				vec2 half_p = vec2(0.45 + 0.9 * h21(ph + 63.0), 0.9 + 4.2 * h21(ph + 62.0));
				half_p = h21(ph + 64.0) < 0.5 ? half_p.yx : half_p;
				vec2 q = spot - pi * 12.8 - mix(half_p, 12.8 - half_p, vec2(h21(ph + 65.0), h21(ph + 66.0)));
				vec2 e2 = half_p - abs(q);
				float e = min(e2.x, e2.y) + (vnoise(mod(spot, 256.0) * 7.0) - 0.5) * 0.03;
				float pw = max(max(fwidth(spot.x), fwidth(spot.y)), 0.01);
				float fresh = h21(ph + 68.0);
				c = mix(c, mix(vec3(0.022, 0.023, 0.025), vec3(0.060, 0.059, 0.056), fresh) * (0.75 + 0.6 * grain), smoothstep(0.0, 0.05 + pw, e) * 0.85);
				seam = smoothstep(-0.05 - pw, 0.0, e) * (1.0 - smoothstep(0.05, 0.10 + pw, e));
				c = mix(c, vec3(0.012), seam * 0.8);
				low = max(low, step(h21(ph + 67.0), 0.35) * smoothstep(0.1, 0.5, e) * 0.35);
			}
		}
		// cracks: thin lines where a warped noise crosses its middle
		float cr = vnoise(UV * 0.9 + vnoise(UV * 2.6) * 1.4);
		float crack = (1.0 - smoothstep(0.0, 0.018 + px * 0.25, abs(cr - 0.5))) * near;
		c = mix(c, c * 0.35, crack * (0.25 + 0.75 * age));
		if (even < 0.5) {
			float worn = look < 0.5 || look > 3.5 ? 0.3 : (look < 1.5 ? 0.6 : 1.0);
			vec2 hi = floor(spot / 3.2);
			float bad = bad_at((hi + 0.5) * 3.2);
			vec2 hc = mod(hi, 256.0);
			float hh = h21(hc + 21.0);
			vec2 hp = fract(spot / 3.2) - 0.5 - (vec2(h21(hc + 1.0), h21(hc + 2.0)) - 0.5) * 0.4;
			float hole = (1.0 - smoothstep(0.08, 0.17, length(hp) + (wnoise(spot * 5.0) - 0.5) * 0.07)) * step(hh, worn * worn * 0.16 + bad * bad * 0.10);
			// a broken lip, then the stones underneath
			float lip = smoothstep(0.02, 0.35, hole) * (1.0 - smoothstep(0.35, 0.95, hole));
			c = mix(c, vec3(0.075, 0.066, 0.055) * (0.35 + 1.3 * grain), hole);
			c *= 1.0 - 0.6 * lip;
			m.bump *= 1.0 + 1.5 * hole;
			low = max(low, hole);
		}
		if (look < 0.5) {
			// worn paint: yellow in the middle, white at the sides
			float wear = smoothstep(0.18, 0.5, vnoise(UV * 6.0) * 0.5 + blotch * 0.5 + 0.12);
			float mid = max(line(x, 0.13, 0.11, px), line(x, -0.13, 0.11, px)) * (1.0 - oneway);
			float dash = line(x, 0.0, 0.12, px) * step(fract(s / 9.0), 0.34) * oneway;
			float side = line(abs(x), half_w - 0.35, 0.11, px);
			c = mix(c, vec3(0.42, 0.27, 0.035), mid * wear * 0.85);
			c = mix(c, vec3(0.42, 0.42, 0.40), max(side, dash) * wear * 0.8);
		}
		c = mix(c, vec3(0.40, 0.40, 0.38), stripe * smoothstep(0.22, 0.42, vnoise(UV * 5.0) * 0.6 + blotch * 0.4 + grain * 0.15) * 0.85);
		// manhole covers, on top of the paint
		if (even < 0.5 && look != 2.0) {
			vec2 ci = floor(spot / 16.0);
			vec2 ch = mod(ci, 256.0);
			if (h21(ch + 71.0) < 0.4) {
				vec2 q = spot - (ci + 0.1 + 0.8 * vec2(h21(ch + 72.0), h21(ch + 73.0))) * 16.0;
				float r = length(q);
				float pw = max(max(fwidth(q.x), fwidth(q.y)), 0.004);
				float lid = 1.0 - smoothstep(0.33, 0.33 + pw, r);
				float rim = (1.0 - smoothstep(0.42, 0.42 + pw, r)) - lid;
				vec2 stud = abs(fract(q * 11.0) - 0.5);
				float knob = (1.0 - smoothstep(0.22, 0.30, max(stud.x, stud.y))) * fade(d, 6.0, 25.0);
				float ring = 1.0 - smoothstep(0.0, 0.012 + pw, abs(r - 0.27));
				c = mix(c, vec3(0.05, 0.044, 0.038) * (0.6 + 0.9 * knob * (1.0 - ring)), lid);
				c = mix(c, vec3(0.012), rim * 0.75);
				metal = lid;
			}
		}
		low = max(low, smoothstep(0.82 - 0.2 * pools, 0.96 - 0.2 * pools,
				wnoise(spot * 0.31 + 31.0) + (wnoise(spot * 1.3 + 7.0) - 0.5) * 0.34 + (wnoise(spot * 5.1) - 0.5) * 0.10));      // no two alike, ragged at the edge
	}
	
	// Rain runs off along the curb, downhill, and takes a while to stop.
	float gutter = 0.0;
	float run = max(air.w, pools * 0.55);
	if (look < 2.5 && stripe < 0.5 && run > 0.02) {
		float off = half_w - abs(x);
		float wide = 0.16 + 0.34 * run;
		float g = dFdx(high) * dFdx(s) + dFdy(high) * dFdy(s);
		float down = g > 0.004 * (dFdx(s) * dFdx(s) + dFdy(s) * dFdy(s)) ? 1.0 : -1.0;
		float t = mod(TIME, 512.0) * down;
		float ripple = vnoise(vec2(off * 14.0, s * 1.6 + t * 1.9)) * 0.6 + vnoise(vec2(off * 30.0, s * 5.0 + t * 2.6)) * 0.4;
		gutter = (1.0 - smoothstep(wide * 0.6, wide, off + (ripple - 0.5) * 0.12)) * smoothstep(0.02, 0.2, run);
		low = max(low, gutter);
		m.bump += vec2(ripple - 0.5, 0.0) * gutter * near * 0.4;
		c = mix(c, vec3(0.30, 0.31, 0.30), gutter * near * smoothstep(0.66, 0.85, ripple) * 0.5 * run);
	}

	float wet = wetness * (loose ? 0.4 : 1.0);
	float puddle = max(low * smoothstep(0.0, 0.3, pools), gutter * 0.85);
	c *= 1.0 - 0.35 * wet;
	rough = mix(mix(rough, 0.45, metal), 0.55, wet);
	c = mix(c, c * 0.5, puddle);
	// Snow: two lanes of it driven flat and gray.
	float white = snowed(vec3(spot.x, high, spot.y), 1.0);
	float tracks = exp(-pow((abs(abs(x) - half_w * 0.5) - 0.75) / 0.28, 2.0));
	c = mix(c, SNOW * mix(0.92, 0.42, tracks) * (0.85 + 0.15 * grain), white * mix(1.0, 0.8, tracks));
	puddle *= 1.0 - white;
	rough = mix(rough, 0.8, white);
	ALBEDO = c;
	ROUGHNESS = mix(rough, 0.07 + 0.16 * air.w, puddle);          // rain breaks the mirror
	SPECULAR = mix(mix(0.35, 0.5, wet), 0.27, puddle);          // more, and an overcast sky turns every puddle white
	AO = m.ao;
	EMISSION = lamp_mirror((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, wet * (1.0 - white) * (0.4 + 0.9 * grain), puddle, m.bump * 0.05 * (1.0 - puddle), air.w);
	NORMAL = bumped(NORMAL, m.bump * (1.0 - puddle * (1.0 - gutter)), VERTEX, UV, 0.8);
}
