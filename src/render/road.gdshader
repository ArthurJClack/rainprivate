shader_type spatial;
// Every road. UV = (m right of the center line, m along), UV2 = (half width, look).
// Looks: 0 painted tarmac, 1 plain old tarmac, 2 broken tarmac, 3 gravel, 4 junction patch, 5 white paint (crosswalks),
// 6 painted, all lanes one way (freeways: flat), 7 painted and flat, 8 a flat junction.
// 9 a rumble strip. Beyond the half width of a freeway lie its shoulders.
// COLOR: r = 0 between curbs (a concrete gutter, storm drains), 0.75 on the deck of a freeway's bridge, 0.6 where a ramp leaves it, g = 0 poured in concrete slabs, b = a number of its own for each street.
// Potholes, patches, slabs and manhole covers are where src/world/underfoot.gd has them for the wheels: change both or neither.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"
#include "res://src/render/materials.gdshaderinc"
#include "res://src/render/lamp_mirror.gdshaderinc"
#include "res://src/render/street_marks.gdshaderinc"
#include "res://src/render/drops.gdshaderinc"

uniform float night = 0.0;
global uniform float wetness;
global uniform float pools;
global uniform vec4 air;               // wind to x, wind to z, haze, rain
global uniform vec2 world_offset;
varying float high;
varying vec2 spot;                     // world, for what the wheels feel: src/world/underfoot.gd has the same formulas
varying flat float look;
varying flat float oneway;
varying flat float rumble;
varying flat float stripe;
varying flat float even;               // 1 = a freeway: nothing to feel
varying float half_w;
varying flat vec3 built;

const float PAN = 0.32;                // m of concrete gutter along a curb
const float PLATE = 4.6;               // m from joint to joint of a freeway poured in concrete
const float GROOVE = 0.305;            // RUMBLE in src/world/underfoot.gd
const float SLAB = 4.8;                // m from joint to joint: SLAB in src/world/underfoot.gd

void vertex() {
	even = step(5.5, UV2.y);
	rumble = step(8.5, UV2.y);
	oneway = max(even * step(UV2.y, 6.5), rumble);
	stripe = step(4.5, UV2.y) - even;
	look = UV2.y > 7.5 && rumble < 0.5 || stripe > 0.5 ? 4.0 : (even > 0.5 ? 0.0 : UV2.y);
	half_w = UV2.x;
	built = COLOR.rgb;
	if (stripe > 0.5) {                // paint lies a finger over the road: too little to tell them apart from afar, so it goes
		VERTEX.y -= smoothstep(170.0, 185.0, length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)) * 0.4;
	}
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz + world_offset;
}

float line(float x, float at, float w, float px) {
	return 1.0 - smoothstep(w * 0.5, w * 0.5 + px, abs(x - at));
}

// How much of a thin line `w` m wide shows at `at` m from its middle, when a pixel covers px m.
float thin(float at, float w, float px) {
	return (1.0 - smoothstep(w * 0.5, w * 0.5 + px, abs(at))) * min(1.0, w / px + 0.15);
}

// m to the closest edge of a net of cracks with meshes about 1 wide.
float net(vec2 p) {
	vec2 i = floor(p);
	float a = 9.0;
	float b = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = i + vec2(float(x), float(y));
			vec2 q = c + 0.15 + 0.7 * vec2(h21(c + 3.0), h21(c + 17.0)) - p;
			float r = dot(q, q);
			if (r < a) {
				b = a;
				a = r;
			} else {
				b = min(b, r);
			}
		}
	}
	return (sqrt(b) - sqrt(a)) * 0.5;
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
	bool highway = oneway > 0.5 && half_w > 4.0;
	bool slabs = built.g < 0.5 && !loose && !highway;
	vec3 shine = vec3(0.0);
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
		if (look < 3.5 && !highway) {
			c *= 1.0 - 0.13 * exp(-pow((abs(abs(x) - half_w * 0.5) - 0.75) / 0.3, 2.0));
		}
		if (highway) {
			float ax = abs(x);
			float wide_px = max(px, fwidth(s));
			float lane = step(0.0, x);
			float seed = floor(built.b * 97.0);
			float track = exp(-pow((abs(ax - half_w * 0.5) - 0.78) / 0.36, 2.0));
			float middle = exp(-pow((ax - half_w * 0.5) / 0.42, 2.0));
			float drip = smoothstep(0.25, 0.8, vnoise(vec2(x * 0.7, s * 0.045) + 50.0) * 0.6 + vnoise(vec2(x * 2.0, s * 0.35)) * 0.4);
			float outside = smoothstep(0.0, px, ax - half_w);
			bool deck = built.r > 0.7 && built.r < 0.9;
			vec3 tar = vec3(0.014, 0.013, 0.013);
			// The shoulder, and the lanes where they are asphalt: laid in one pass each, a stretch of it newer now and then.
			float strip = floor(s / 74.0);
			vec2 hr = vec2(mod(strip, 256.0) + seed, lane + 3.0 * outside);
			float relaid = step(h21(hr + 91.0), 0.22) * (1.0 - outside);
			vec3 black = m.color * mix(0.86, 0.52, relaid) * (0.80 + 0.30 * blotch);
			float run = floor(s / 11.0);
			vec2 hc = vec2(mod(run, 256.0) + seed, 41.0);
			float torn = 0.0;
			if (h21(hc) < 0.42) {
				float at = s - (run + 0.3 + 0.4 * h21(hc + 1.0)) * 11.0 + (vnoise(vec2(x * 0.8, run)) - 0.5) * 0.9 + (vnoise(vec2(x * 6.0, run + 9.0)) - 0.5) * 0.10;
				torn = (1.0 - smoothstep(0.03, 0.045 + wide_px, abs(at) + (vnoise(spot * 8.0) - 0.5) * 0.03)) * (1.0 - relaid);
			}
			float seam_at = max(thin(x + (vnoise(vec2(s * 0.4, 3.0)) - 0.5) * 0.08, 0.03, px), thin(fract(s / 74.0) * 74.0, 0.05, wide_px) * step(ax, half_w));
			vec3 lanes = mix(black, tar, max(torn, seam_at) * 0.85);
			rough = mix(rough, 0.55, max(torn, seam_at) * max(step(0.5, built.g), outside));
			lanes *= 1.0 - 0.12 * track;
			if (built.g < 0.5) {
				// Concrete: one lane at a time, joints sawn a little askew so that the wheels of an axle meet them one after the other.
				Mat p = mat_at(5.0, UV);
				float long = deck ? 32.0 : PLATE;
				float sk = s + (deck ? 0.0 : x * 0.16);
				float i = floor(sk / long);
				float f = (sk / long - i) * long;
				vec2 hs = vec2(mod(i, 256.0), lane + seed * 2.0);
				float h = h21(hs + 31.0);
				float fresh = deck ? 0.0 : step(h, 0.05);
				vec3 pale = p.color * (0.30 + 0.17 * blotch) * mix(0.90 + 0.16 * h21(hs + 32.0), 1.28, fresh);
				pale *= mix(1.0, 0.86 + 0.28 * vnoise(vec2(x * 3.1, s * 0.021)), 0.8);      // rain and dust run along it
				// Ground smooth with a hundred diamond blades side by side: fine lines all the way down the road. Decks are raked across.
				float blade = deck ? s / 0.04 : x / 0.022;
				float comb = abs(fract(blade) - 0.5) * 2.0;
				float close = fade(d, 1.6, 5.0) * (1.0 - fresh);
				pale *= 1.0 - 0.16 * (comb - 0.5) * close;
				m.bump = mix(m.bump, p.bump, 0.7) + (deck ? vec2(0.0, 1.0) : vec2(1.0, 0.0)) * (step(0.5, fract(blade)) - 0.5) * 0.22 * close;
				float edge = min(f, long - f);
				float ragged = (vnoise(spot * 7.0) - 0.5) * 0.03;
				float cut = (1.0 - smoothstep(0.008, 0.014 + wide_px, edge + ragged * 0.5)) * min(1.0, 0.022 / wide_px + 0.12);
				cut = max(cut, thin(x + ragged * 0.4, 0.016, px));
				float chip = (1.0 - smoothstep(0.02, 0.09, edge + (vnoise(spot * 9.0) - 0.5) * 0.17 + 0.03)) * (1.0 - fresh);
				if (deck) {
					// An expansion joint: steel, rubber, steel.
					float steel = 1.0 - smoothstep(0.11, 0.11 + wide_px, edge);
					pale = mix(pale, vec3(0.13, 0.12, 0.11), steel);
					metal = steel * step(0.035, edge);
					cut = 1.0 - smoothstep(0.03, 0.035 + wide_px, edge);
				} else {
					pale = mix(pale, vec3(0.10, 0.092, 0.08) * (0.4 + grain), chip * near * 0.7);
					// Old joints were pinned again later: three slots in each wheel track, filled with something darker.
					if (h21(vec2(floor(s / 230.0), seed + 7.0)) < 0.5) {
						float row = ax - half_w * 0.5;
						row = abs(abs(row) - 0.78);
						float slot = min(min(abs(row), abs(row - 0.30)), 9.0);
						float pin = (1.0 - smoothstep(0.032, 0.036 + px, slot)) * (1.0 - smoothstep(0.42, 0.44 + wide_px, edge));
						pale = mix(pale, vec3(0.115, 0.115, 0.118) * (0.8 + 0.4 * grain), pin * 0.75 * fade(d, 35.0, 90.0));
					}
					if (h21(hs + 33.0) < 0.10 && fresh < 0.5) {
						float bend = (vnoise(spot * 1.3) - 0.5) * 0.5 + (vnoise(spot * 9.0) - 0.5) * 0.05;
						float way = h21(hs + 34.0) < 0.6 ? f - PLATE * (0.35 + 0.3 * h) + bend : ax - half_w * (0.35 + 0.4 * h) + bend * 0.6;
						cut = max(cut, thin(way, h21(hs + 35.0) < 0.5 ? 0.014 : 0.05, wide_px));
					}
				}
				grain = mix(p.height, grain, outside);       // the pores rain collects in, not those of asphalt
				m.ao = mix(p.ao, m.ao, outside);
				pale *= 1.0 - 0.17 * track * (1.0 - 0.5 * fresh);
				lanes = mix(pale, tar, cut * 0.8 * fade(d, 70.0, 190.0));
			}
			lanes *= 1.0 - 0.30 * drip * middle;
			// Somebody stood on the brakes here.
			float si = floor(s / 88.0);
			vec2 hk = vec2(mod(si, 256.0) + seed, 77.0);
			if (h21(hk) < 0.30) {
				float from = (si + 0.05 + 0.4 * h21(hk + 1.0)) * 88.0;
				float t = (s - from) / (14.0 + 30.0 * h21(hk + 2.0));
				if (t > 0.0 && t < 1.0) {
					float mid = half_w * (h21(hk + 3.0) < 0.5 ? -0.5 : 0.5) + (h21(hk + 4.0) - 0.5) * 3.4 * t * t;
					float tread = 1.0 - smoothstep(0.075, 0.10 + px, abs(abs(x - mid) - 0.76));
					lanes *= 1.0 - tread * (0.25 + 0.35 * t) * smoothstep(0.0, 0.25, t) * (0.7 + 0.5 * vnoise(vec2(x * 30.0, s * 0.4)));
				}
			}
			// What the wind of the trucks sweeps aside ends up here: grit, and more of it the further out.
			float out_ = ax - half_w;
			float grit = smoothstep(0.15, 0.95, out_ / 2.6 + (vnoise(vec2(x * 1.5, s * 0.22)) - 0.5) * 0.9 + (vnoise(spot * 6.0) - 0.5) * 0.35);
			vec3 side_ = mix(black * 1.05, tar, torn * 0.6);
			side_ = mix(side_, vec3(0.145, 0.128, 0.105) * (0.5 + 0.8 * grain), grit * 0.65);
			side_ = mix(side_, tar, (1.0 - smoothstep(0.02, 0.035 + px, out_ + (vnoise(spot * 6.0) - 0.5) * 0.02)) * 0.8);
			if (rumble > 0.5) {
				float g = abs(fract(s / GROOVE) - 0.5) * 2.0;          // 1 in the ridge, 0 where the drum went deepest
				float dip = 1.0 - smoothstep(0.45, 0.62 + wide_px * 3.0, g);
				side_ = mix(side_, side_ * mix(0.45, 0.75, g), dip * mix(1.0, 0.55, smoothstep(40.0, 120.0, d)));
				m.bump.y += (fract(s / GROOVE) - 0.5) * 3.0 * dip * near;
				low = max(low, dip * 0.8);
			}
			c = mix(lanes, side_, outside);
		}
		if (built.r < 0.5 || slabs) {
			float off = half_w - abs(x);
			float wide_px = max(px, fwidth(s));
			float block = bad_at(spot);
			float track = exp(-pow((abs(abs(x) - half_w * 0.5) - 0.75) / 0.38, 2.0));
			if (slabs) {
				// Poured in slabs, one lane at a time. Every joint is filled with tar, and where it leaks the corners break off.
				Mat p = mat_at(5.0, spot);
				float across = spot.x / SLAB;
				float i = floor(across);
				float f = (across - i) * SLAB;
				float lane = sign(x) + (off < half_w * 0.45 ? 10.0 : 0.0);
				vec2 hs = vec2(mod(i, 256.0) + floor(built.b * 97.0), lane);
				float h = h21(hs + 31.0);
				float fresh = step(h, 0.10);
				c = p.color * (0.30 + 0.20 * blotch) * mix(0.82 + 0.26 * h21(hs + 32.0), 1.3, fresh);
				m.bump = mix(m.bump, p.bump, 0.7);
				c *= 1.0 - 0.16 * track;
				float to_joint = min(f, SLAB - f);
				float to_lane = min(abs(x), abs(off - half_w * 0.45));
				float ragged = (vnoise(spot * 5.0) - 0.5) * 0.05;
				float tar = max(1.0 - smoothstep(0.012 + 0.03 * h, 0.02 + 0.03 * h + px, to_joint + ragged * 0.4), 1.0 - smoothstep(0.010, 0.018 + px, to_lane + ragged * 0.2));
				float spall = 1.0 - smoothstep(0.02, 0.10, to_joint + (vnoise(spot * 9.0) - 0.5) * 0.16 + 0.10 * (1.0 - block));
				c = mix(c, vec3(0.11, 0.10, 0.088) * (0.4 + grain), spall * near * 0.8);
				if (h21(hs + 33.0) < 0.16 + 0.35 * block && fresh < 0.5) {
					float bend = (vnoise(spot * 1.9) - 0.5) * 0.5 + (vnoise(spot * 11.0) - 0.5) * 0.05;
					float lead = h21(hs + 34.0) < 0.5 ? f - SLAB * (0.3 + 0.4 * h) + bend : min(to_joint, f) + to_lane - 0.7 + bend;
					tar = max(tar, thin(lead, h21(hs + 35.0) < 0.5 ? 0.012 : 0.05, px));
				}
				c = mix(c, vec3(0.016, 0.015, 0.015), tar * 0.88 * fade(d, 60.0, 180.0));
				c *= 1.0 - 0.3 * smoothstep(0.35, 0.8, vnoise(vec2(x * 1.4, s * 0.13) + 40.0)) * exp(-pow((abs(x) - half_w * 0.5) / 0.4, 2.0));
			} else {
				// Asphalt goes down one lane at a time: a seam where two passes meet, and it is the first thing to open.
				float wander = (vnoise(vec2(s * 0.5, built.b * 40.0)) - 0.5) * 0.10;
				float seam_at = thin(abs(x) - half_w * 0.46 + wander, 0.02, px);
				seam_at *= smoothstep(0.35, 0.6, vnoise(vec2(s * 0.17, x > 0.0 ? 3.0 : 8.0) + built.b * 30.0));
				// It shrinks in the cold and tears straight across every so often. Some crews pour tar in, some don't.
				float ci = floor(s / 7.6);
				vec2 hc = vec2(mod(ci, 256.0), floor(built.b * 97.0));
				float ch = h21(hc + 41.0);
				float torn = 0.0;
				float sealed = 0.0;
				if (ch < 0.30 + 0.45 * block) {
					float at = s - (ci + 0.3 + 0.4 * h21(hc + 42.0)) * 7.6 + (vnoise(vec2(x * 0.9, ci)) - 0.5) * 0.9 + (vnoise(vec2(x * 7.0, ci + 9.0)) - 0.5) * 0.10;
					float reach = step(h21(hc + 43.0) * half_w * -1.6, x * (h21(hc + 44.0) < 0.5 ? 1.0 : -1.0));
					if (h21(hc + 45.0) < 0.5) {
						sealed = (1.0 - smoothstep(0.035, 0.045 + wide_px, abs(at) + (vnoise(spot * 8.0) - 0.5) * 0.03)) * reach;
					} else {
						torn = thin(at, 0.014, wide_px) * reach;
					}
				}
				torn = max(torn, seam_at);
				// Where the wheels run it gives way from below: first a crack, then a net like the skin of an alligator.
				float tired = track * smoothstep(0.50, 0.72, vnoise(vec2(x * 0.3, s * 0.16) + built.b * 70.0) * 0.72 + block * 0.42);
				if (tired > 0.02 && d < 40.0) {
					float mesh = net(spot * 9.0 + (vnoise(spot * 6.0) - 0.5) * 0.7);
					float gap = (1.0 - smoothstep(0.0, 0.05 + px * 7.0, mesh)) * fade(d, 14.0, 40.0);
					gap *= smoothstep(0.02, 0.6, tired) * (0.35 + 0.65 * vnoise(spot * 2.2));
					c = mix(c, vec3(0.014), gap * 0.55);
					c *= 1.0 - 0.15 * tired;
				}
				// The binder wears off and shows the stones, but where cars drip it stays black.
				c *= 1.0 + 0.22 * smoothstep(0.45, 0.85, vnoise(spot * 0.23 + 11.0)) * (0.5 + grain);
				float drips = smoothstep(0.30, 0.85, vnoise(vec2(x * 1.6, s * 0.11) + 50.0) * 0.7 + vnoise(spot * 3.0) * 0.3);
				c *= 1.0 - 0.30 * drips * exp(-pow((abs(x) - half_w * 0.5) / 0.34, 2.0));
				// Trenches for pipes: along the street, and across to the houses. Newer asphalt, newer still at each repair.
				float cut = -1.0;
				float ti = floor(s / 26.0);
				if (built.b < 0.7 && h21(vec2(ti, 51.0 + floor(built.b * 97.0))) < 0.55) {
					cut = 0.36 - abs(x - (fract(built.b * 13.0) - 0.5) * half_w * 1.2);
				}
				float li = floor(s / 13.0);
				vec2 hl = vec2(mod(li, 256.0), 52.0 + floor(built.b * 97.0));
				if (h21(hl) < 0.24) {
					float way = h21(hl + 1.0) < 0.5 ? 1.0 : -1.0;
					cut = max(cut, min(0.30 - abs(s - (li + 0.2 + 0.6 * h21(hl + 2.0)) * 13.0), x * way - (fract(built.b * 13.0) - 0.5) * half_w * 1.2 * way));
				}
				cut += (vnoise(spot * 6.0) - 0.5) * 0.025;
				float filled = smoothstep(0.0, 0.02 + wide_px, cut);
				c = mix(c, vec3(0.030, 0.030, 0.032) * (0.65 + 0.75 * grain) * (0.8 + 0.5 * h21(vec2(ti, 53.0))), filled * 0.8);
				sealed = max(sealed, smoothstep(-0.045 - wide_px, -0.02, cut) * (1.0 - smoothstep(0.02, 0.045 + wide_px, cut)) * step(0.4, vnoise(spot * 0.8)));
				torn *= 1.0 - filled;
				c = mix(c, vec3(0.010, 0.010, 0.009), torn * 0.85 * fade(d, 25.0, 70.0));
				c = mix(c, vec3(0.013, 0.013, 0.014), sealed * 0.85);
				rough = mix(rough, 0.55, sealed);
				m.bump *= 1.0 - 0.8 * sealed;
			}
			if (built.r < 0.5) {
				// The gutter was there before the asphalt, and the curb came out of the same mold.
				float pan = 1.0 - smoothstep(PAN, PAN + px, off);
				Mat p = mat_at(5.0, UV);
				float lip = thin(off - PAN, 0.022, px);
				float ends = thin(fract(s / 3.0) * 3.0 - 1.5, 0.010, wide_px) * near;
				vec3 stone = mix(vec3(0.45, 0.435, 0.405), p.color, 0.6) * (0.40 + 0.18 * blotch);
				stone *= mix(0.55, 1.0, smoothstep(0.0, 0.20, off + (vnoise(spot * 4.0) - 0.5) * 0.12));      // silt and leaf mold
				stone = mix(stone, vec3(0.02), ends * 0.8);
				c = mix(c, stone, pan);
				float weeds = smoothstep(0.62, 0.80, vnoise(vec2(s * 0.6, x > 0.0 ? 20.0 : 30.0)) * 0.7 + vnoise(spot * 9.0) * 0.3);
				float tuft = (1.0 - smoothstep(0.02, 0.05, abs(off - PAN) + (vnoise(spot * 26.0) - 0.5) * 0.05)) * weeds * near;
				c = mix(c, vec3(0.012, 0.012, 0.011), lip * 0.8 * near);
				c = mix(c, vec3(0.045, 0.070, 0.018), tuft * 0.8);
			}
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
				c = mix(c, mix(vec3(0.038, 0.039, 0.041), vec3(0.066, 0.065, 0.062), fresh) * (0.75 + 0.6 * grain), smoothstep(0.0, 0.05 + pw, e) * 0.85);
				seam = smoothstep(-0.05 - pw, 0.0, e) * (1.0 - smoothstep(0.05, 0.10 + pw, e));
				c = mix(c, vec3(0.012), seam * 0.8);
				low = max(low, step(h21(ph + 67.0), 0.35) * smoothstep(0.1, 0.5, e) * 0.35);
			}
		}
		// cracks: thin lines where a warped noise crosses its middle
		float cr = vnoise(UV * 0.9 + vnoise(UV * 2.6) * 1.4);
		float crack = slabs || highway ? 0.0 : (1.0 - smoothstep(0.0, 0.018 + px * 0.25, abs(cr - 0.5))) * near;
		crack *= smoothstep(0.42, 0.62, vnoise(UV * 0.55 + 23.0));      // pieces of it: whole, they are loops nobody has seen in a street
		c = mix(c, c * 0.35, crack * (0.25 + 0.75 * age) * (built.r < 0.5 ? 0.35 : 1.0));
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
			float dash = line(x, 0.0, 0.12, px) * step(fract(s / 12.2), 0.25) * oneway * step(3.0, half_w);
			float side = line(abs(x), half_w - 0.35, 0.11, px) * step(0.5, built.r);      // a curb needs no line
			c = mix(c, vec3(0.42, 0.27, 0.035), mid * wear * 0.85);
			side *= 1.0 - step(built.r, 0.7) * step(0.0, x) * step(0.33, fract(s / 3.0));
			// One way: yellow on the left, white on the right.
			c = mix(c, mix(vec3(0.42, 0.42, 0.40), vec3(0.42, 0.27, 0.035), oneway * step(x, 0.0) * step(0.2, side)), max(side, dash) * wear * 0.8);
			if (highway) {
				// Reflectors, one between every two dashes: a hand wide, and at night all one sees of the road ahead.
				float g = (fract(s / 24.4) - 0.625) * 24.4;
				float far = max(fwidth(s), 0.004);
				float dot_ = (1.0 - smoothstep(0.05, 0.05 + px, abs(x))) * (1.0 - smoothstep(0.05, 0.05 + far, abs(g))) * min(1.0, 0.1 / far + 0.25);
				c = mix(c, vec3(0.38, 0.38, 0.36), dot_);
				shine = vec3(0.85, 0.88, 0.95) * dot_ * night * smoothstep(3.0, 14.0, d) * (1.0 - smoothstep(90.0, 170.0, d)) * 1.6;
			}
		}
		c = mix(c, vec3(0.40, 0.40, 0.38), stripe * smoothstep(0.22, 0.42, vnoise(UV * 5.0) * 0.6 + blotch * 0.4 + grain * 0.15) * 0.85);
		if (stripe < 0.5 && even < 0.5) {
			vec4 sprayed = located(spot, px);
			c = mix(c, sprayed.rgb, sprayed.a * 0.75 * fade(d, 25.0, 60.0));
		}
		if (built.r < 0.5) {
			// Storm drains: an iron grate in the gutter under a mouth in the curb.
			vec2 q = vec2(half_w - abs(x) - 0.19, drain(s, sign(x), built.b));
			vec2 e2 = vec2(0.19, INLET_LONG * 0.5) - abs(q);
			float e = min(e2.x, e2.y);
			if (e > 0.0) {
				float bar = smoothstep(0.012, 0.020 + px * 0.5, abs(fract(q.y / 0.062) - 0.5) * 0.062);
				bar = max(bar, thin(q.x, 0.022, px));
				bar = max(bar, 1.0 - smoothstep(0.030, 0.036, e));
				c = mix(vec3(0.004), vec3(0.062, 0.050, 0.040) * (0.7 + 0.6 * grain), mix(0.45, bar, near));
				metal = bar;
			}
		}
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

	vec3 here = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float open = wetness > 0.03 ? open_sky(here, CAMERA_POSITION_WORLD, air.xy) : 1.0;
	float wet = wetness * (loose ? 0.4 : 1.0) * mix(0.12, 1.0, open);
	float puddle = max(low * smoothstep(0.0, 0.3, pools) * mix(0.25, 1.0, open), gutter * 0.85);
	// Water fills the hollows between the stones first: there it shines, their tops stay dull.
	float film = wet * smoothstep(0.75, 0.30, grain - 0.35 * air.w * open) * (loose ? 0.5 : 1.0) * (1.0 - metal);
	if (highway) {          // concrete is all fines: it goes dark evenly, and its crown sheds the water
		film = mix(film, wet * 0.35, 0.75 * near);
		puddle = smoothstep(0.38, 0.50, puddle) * 0.7;          // a hard edge: half wet, it would shine brighter than water
	}
	vec2 rings = vec2(0.0);
	float falling = air.w * open;
	if (falling > 0.02 && d < 22.0 && max(puddle, film) > 0.1) {
		rings = rain_rings(spot, TIME, falling) * fade(d, 9.0, 22.0);
	}
	c *= 1.0 - 0.35 * wet;
	rough = mix(mix(mix(rough, 0.45, metal), 0.55, wet), 0.32, film);
	m.bump *= 1.0 - 0.7 * film;
	c = mix(c, c * (highway ? 0.74 : 0.5), puddle);          // on a freeway it is a film, not a hole in the ground
	// Snow: two lanes of it driven flat and gray.
	float white = snowed(vec3(spot.x, high, spot.y), 1.0);
	float tracks = exp(-pow((abs(abs(x) - half_w * 0.5) - 0.75) / 0.28, 2.0));
	c = mix(c, snow_at(vec3(spot.x, high, spot.y), d) * mix(0.95, 0.48, tracks), white * mix(1.0, 0.8, tracks));
	puddle *= 1.0 - white;
	rings *= 1.0 - white;
	rough = mix(rough, 0.8, white);
	ALBEDO = c;
	ROUGHNESS = mix(rough, 0.05 + 0.18 * falling * smoothstep(6.0, 22.0, d), puddle);          // rain breaks the mirror: up close one sees its rings
	SPECULAR = mix(mix(0.35, 0.36, wet), 0.30, puddle);          // more, and an overcast sky turns every puddle white
	AO = m.ao;
	if (built.r < 0.5 && max(wet, puddle) > 0.15 && d < 160.0) {
		// Puddles in a street show its houses, not only the sky: where the ray that bounces off meets the fronts, it is dark.
		vec2 ax = dFdx(spot);
		vec2 ay = dFdy(spot);
		float det = ax.x * ay.y - ax.y * ay.x;
		det = abs(det) < 1e-9 ? 1e-9 : det;
		vec2 to_right = vec2(ay.y * dFdx(x) - ax.y * dFdy(x), ax.x * dFdy(x) - ay.x * dFdx(x)) / det;
		vec2 to_far = vec2(ay.y * dFdx(s) - ax.y * dFdy(s), ax.x * dFdy(s) - ay.x * dFdx(s)) / det;
		vec3 r = reflect(normalize(here - CAMERA_POSITION_WORLD), normalize(vec3(rings.x * 0.10, 1.0, rings.y * 0.10)));
		float out_ = dot(r.xz, to_right);
		float far = (half_w + 4.0 - x * sign(out_)) / max(abs(out_), 0.02);
		float at = s + far * dot(r.xz, to_far);
		// One roof runs into the next: a step between two houses would stand in the street as a hard edge.
		float house = floor(at / 13.0);
		float row = sign(out_) + 5.0 + floor(built.b * 97.0);
		float tall = 8.0 + 5.0 * mix(h21(vec2(house, row)), h21(vec2(house + 1.0, row)), smoothstep(0.15, 0.85, fract(at / 13.0)));
		float up = r.y * far;
		SPECULAR *= 1.0 - mix(0.55, 0.62, puddle) * smoothstep(tall + 1.0 + far * 0.10, tall - 1.0 - far * 0.10, up) * fade(far, 15.0, 70.0);
	}
	EMISSION = shine * (1.0 - white) + lamp_mirror(here, CAMERA_POSITION_WORLD, wet * (1.0 - white) * (0.4 + 0.9 * grain), puddle, mix(m.bump * 0.05, rings * 0.05, puddle), falling);
	NORMAL = bumped(NORMAL, m.bump * (1.0 - puddle * (1.0 - gutter)), VERTEX, UV, 0.8);
	NORMAL = bumped(NORMAL, rings * 0.20 * max(puddle, film * 0.35), VERTEX, spot, 1.0);
}
