shader_type spatial;
// Sidewalks and curbs: concrete slabs 10 cm thick, poured in place, scored with a grid before they set, and thirty years of
// what happens to them after (docs/systems/streetlife.md, "Sidewalks and streets").
// UV = (m right of the middle of the road, m along it), UV2 = (half the road's width, width of the sidewalk).
//   UV2.y < 0: the upright face of the curb. UV2.x = 0: a street corner, UV in the world. UV2.x < 0: a ramp, UV = (m from the curb,
//   m from its middle). COLOR = (style / 8, how old 0 .. 1, a number of its own for each street).
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"
#include "res://src/render/materials.gdshaderinc"
#include "res://src/render/lamp_mirror.gdshaderinc"
#include "res://src/render/street_marks.gdshaderinc"
#include "res://src/render/drops.gdshaderinc"

global uniform float wetness;
global uniform float pools;
global uniform vec4 air;               // wind to x, wind to z, haze, rain
global uniform vec2 world_offset;
const float LAYER = 5.0;               // "poured" in data/materials/world.json

const float CAP = 0.15;                // m the curb is wide: src/bake/road_bake.gd
const float SCORE = 0.6;               // m between the lines pressed into it, two feet
const float PANEL = 1.8;               // m of sidewalk poured between two joints that go all the way through
const float DOME = 0.06;               // m between the bumps on a yellow pad

varying vec3 wp;
varying vec2 spot;
varying flat vec2 info;
varying flat vec3 street;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	spot = wp.xz + world_offset;
	info = UV2;
	street = COLOR.rgb;
}

// How much of a thin line `w` m wide shows at `at` m from its middle, when a pixel covers px m.
float thin(float at, float w, float px) {
	return (1.0 - smoothstep(w * 0.5, w * 0.5 + px, abs(at))) * min(1.0, w / px + 0.15);
}

void fragment() {
	float d = length(VERTEX);
	float px = max(max(fwidth(UV.x), fwidth(UV.y)), 0.0015);
	float near = fade(d, 10.0, 34.0);
	float close = fade(d, 3.0, 9.0);
	int style = int(street.r * 8.0 + 0.5);
	float age = street.g;
	bool face = info.y < 0.0;
	bool ramp = info.x < 0.0;
	bool corner = info.x == 0.0;
	float wide = abs(info.y);
	float u = ramp ? UV.x : (corner ? 9.0 : abs(UV.x) - info.x);       // m from the curb's face; on the face: m up
	vec2 g = corner ? UV : vec2(u, UV.y);
	vec2 on = face ? UV : spot;
	Mat m = with_grain(mat_at(LAYER, on), LAYER, on, d);
	float big = vnoise(spot * 0.31) * 0.6 + vnoise(spot * 0.09 + 4.0) * 0.4;
	float fine = vnoise(spot * 7.0);
	m.color = mix(vec3(0.45, 0.435, 0.405), m.color, 0.55);
	vec3 c = m.color * (0.32 + 0.22 * big);
	float rough = m.rough;
	float metal = 0.0;
	float low = 0.0;                    // where water stands
	float joint = 0.0;
	vec2 bump = m.bump * 0.6;
	float green = smoothstep(0.42, 0.8, vnoise(spot * 0.13 + 60.0) * 0.7 + vnoise(spot * 1.7) * 0.3);

	if (face || u < CAP) {
		// The curb, poured with the gutter and older than the walk behind it: chipped along its nose, scuffed by tires.
		float h = face ? u : 0.14;
		float nose = face ? 0.14 - u : u;
		joint = thin(fract(UV.y / 3.0) * 3.0 - 1.5, 0.008, px) * near;
		c *= 0.92 + 0.25 * vnoise(vec2(floor(UV.y / 3.0) * 7.3, 3.0));
		float chip = smoothstep(0.66, 0.8, vnoise(vec2(UV.y * 5.0, 9.0)) + 0.25 * vnoise(vec2(UV.y * 9.0, nose * 40.0)) - nose * 11.0);
		c = mix(c, vec3(0.13, 0.115, 0.10) * (0.5 + m.height), chip * 0.8 * near);
		float left = vnoise(vec2(UV.y * 0.21, street.b * 50.0));
		if (left > 0.80 && !corner) {     // fire lanes and loading zones, painted over and over
			vec3 paint = fract(street.b * 17.0) < 0.6 ? vec3(0.36, 0.035, 0.025) : vec3(0.50, 0.33, 0.03);
			c = mix(c, paint * (0.8 + 0.3 * big), smoothstep(0.35, 0.6, fine * 0.5 + 0.5 * vnoise(spot * 23.0) + 0.12) * smoothstep(0.80, 0.802 + px * 0.05, left) * (1.0 - chip));
		}
		if (face) {
			float scuff = smoothstep(0.55, 0.85, vnoise(vec2(UV.y * 1.3, 77.0))) * smoothstep(0.35, 0.7, vnoise(vec2(UV.y * 4.0, u * 60.0))) * smoothstep(0.02, 0.06, u);
			c *= 1.0 - 0.55 * scuff;
			c = mix(c * (0.55 + 0.45 * smoothstep(0.0, 0.09, u + 0.04 * fine)), vec3(0.035, 0.05, 0.018), green * (1.0 - smoothstep(0.01, 0.05 + 0.04 * fine, u)) * 0.8);
			float at = corner ? 99.0 : drain(UV.y, sign(UV.x), street.b);
			float mouth = step(abs(at), INLET_LONG * 0.5) * step(u, 0.10);
			c = mix(c, vec3(0.004), mouth);
		} else {
			joint = max(joint, thin(u - CAP, 0.012, px));
			c *= 1.05;
		}
	} else if (ramp) {
		// A ramp at a crossing: one slab of its own, with a pad of bumps that a foot or a cane finds.
		joint = max(thin(abs(UV.y) - 0.75, 0.008, px), thin(u - 1.55, 0.008, px)) * near;
		c *= 1.12;
		vec2 pad = vec2(abs(u - 0.47) - 0.30, abs(UV.y) - 0.74);
		float padded = 1.0 - smoothstep(0.0, px, max(pad.x, pad.y));
		if (padded > 0.0) {
			vec3 tone = street.b < 0.75 ? vec3(0.52, 0.33, 0.035) : vec3(0.21, 0.055, 0.035);
			vec2 q = (fract(vec2(u, UV.y) / DOME) - 0.5) * DOME;
			float r = length(q);
			float dome = (1.0 - smoothstep(0.008, 0.014, r)) * fade(d, 5.0, 16.0);
			bump += q / max(r, 0.001) * smoothstep(0.004, 0.010, r) * (1.0 - smoothstep(0.012, 0.016, r)) * padded * fade(d, 4.0, 12.0) * 0.9;
			float trodden = 1.0 - smoothstep(0.2, 0.65, abs(UV.y) + 0.25 * fine);
			c = mix(c, tone * (0.62 + 0.25 * big + 0.35 * dome) * (1.0 - (0.25 + 0.35 * age) * trodden * (1.0 - dome * 0.6)), padded * (0.93 - 0.25 * age * fine));
		}
	} else {
		float inner = wide - CAP;
		float cols = corner ? 1.0 : max(round(inner / SCORE), 1.0);
		float step_u = corner ? SCORE : inner / cols;
		vec2 at = corner ? g : vec2(u - CAP, UV.y);
		vec2 half_n = corner ? vec2(3.0) : vec2(cols > 4.5 ? floor(cols * 0.5) : cols, 3.0);      // squares in a panel
		vec2 size = vec2(step_u, SCORE);
		vec2 panel = size * half_n;
		if (style == 1) {
			size = panel;                  // newer streets: only the big slabs, each with a troweled frame
		}
		vec2 id = floor(at / panel);
		vec2 rel = at - id * panel;
		vec2 hid = mod(id, 256.0) + floor(street.b * 97.0);
		float h1 = h21(hid + 11.0);
		float h2 = h21(hid + 12.0);
		float h3 = h21(hid + 13.0);
		vec2 to = abs(fract(at / size + 0.5) - 0.5) * size;
		vec2 out_of = min(rel, panel - rel);
		float line = max(thin(to.x, 0.008, px), thin(to.y, 0.008, px));
		float deep = max(thin(out_of.x, 0.014, px), thin(out_of.y, 0.014, px));

		// Slabs get replaced one by one: pale and crisp beside gray ones that have lost their skin.
		float fresh = step(h1, 0.13);
		float worn = clamp(age * 0.75 + (h2 - 0.5) * 0.5, 0.0, 1.0) * (1.0 - fresh);
		c *= mix(0.84 + 0.30 * h2, 1.38, fresh);
		vec3 stones = mix(vec3(0.10, 0.093, 0.083), vec3(0.24, 0.22, 0.19), h21(floor(spot * 95.0)));
		c = mix(c, stones, smoothstep(0.35, 0.9, worn * 0.9 + (fine - 0.5) * 0.7 + (big - 0.5) * 0.4) * 0.4 * close);
		// Dragged with a broom across the way people walk, and smooth where the edging tool ran.
		float frame = smoothstep(0.035, 0.05, min(to.x, to.y));
		float broom = vnoise(vec2(at.x * 5.0, at.y * 260.0)) - 0.5;
		c *= 1.0 + broom * 0.30 * close * frame * (1.0 - 0.7 * worn);
		bump.y += broom * 0.25 * close * frame * (1.0 - worn);
		c *= mix(1.0 + 0.10 * near * (1.0 - worn), 1.0, frame);

		if (style == 3 && !corner && u < 1.1) {
			// Old streets have a band of brick along the curb, where the poles stand.
			vec2 b = vec2(UV.y, u - CAP) / vec2(0.205, 0.102);
			b.x += 0.5 * mod(floor(b.y), 2.0);
			vec2 bi = floor(b);
			vec2 bf = abs(fract(b) - 0.5) * vec2(0.205, 0.102);
			float mortar = max(thin(bf.x - 0.1025, 0.010, px), thin(bf.y - 0.051, 0.010, px));
			float bh = h21(mod(bi, 256.0) + 5.0);
			c = mix(vec3(0.17, 0.062, 0.040), vec3(0.10, 0.048, 0.038), bh) * (0.7 + 0.6 * big) * (0.8 + 0.4 * m.height) * mix(1.0, 0.94 + 0.12 * bh, near);
			line = mortar;
			deep = thin(u - 1.1, 0.02, px);
			fresh = 0.0;
			h3 = 1.0;                      // bricks shift, they don't crack across
		}
		joint = max(line * (1.0 - 0.4 * worn) * fade(d, 14.0, 60.0), deep * fade(d, 40.0, 120.0));

		// Cracks: from a heavy truck, a root or a winter. Across a whole slab, or a corner broken off.
		float broken = 0.10 + 0.32 * age;
		if (h3 < broken && fresh < 0.5 && d < 45.0) {
			float wob = (vnoise(at * 2.3 + 9.0) - 0.5) * 0.34 + (vnoise(at * 13.0) - 0.5) * 0.05;
			vec2 way = normalize(vec2(h1 - 0.5, h2 - 0.3) + 0.001);
			float a = dot(rel - panel * (0.35 + 0.3 * vec2(h2, h1)), way) + wob;
			float w = mix(0.003, 0.013, h21(hid + 14.0));
			float crack = thin(a, w, px);
			if (h3 < broken * 0.35) {        // a bad one: more of them run into the first
				vec2 other = vec2(-way.y, way.x);
				crack = max(crack, thin(dot(rel - panel * 0.5, other) - wob * 1.3, w * 0.8, px) * step(0.0, a));
				crack = max(crack, thin(dot(rel - panel * 0.4, normalize(way + other)) + wob, w * 0.6, px) * step(a, 0.0));
				c *= 0.9 + 0.2 * step(0.0, a);
			}
			if (h2 > 0.6) {
				crack = max(crack, thin(rel.x + rel.y - 0.35 - 0.3 * h1 + wob * 0.4, w, px));
			}
			c = mix(c, vec3(0.012, 0.011, 0.009), crack * 0.85 * fade(d, 15.0, 45.0));
			green = max(green, crack * 0.4);
		}

		// Patched with asphalt where a slab had come up and somebody fell over it.
		if (!corner && h21(hid + 15.0) < 0.05 + 0.06 * age && style != 3) {
			float e = 0.16 + 0.12 * vnoise(at * vec2(3.0, 9.0)) - rel.y;
			float tar = smoothstep(0.0, 0.015 + px, e) * near;
			c = mix(c, vec3(0.022, 0.022, 0.024) * (0.7 + 0.7 * m.height), tar);
			joint *= 1.0 - tar;
		}

		// Gum, trodden black. Stains. What rain washes to the foot of the walls.
		if (d < 22.0) {
			vec2 q = at / 0.31;
			vec2 qi = floor(q);
			vec2 hq = mod(qi, 256.0);
			vec2 o = fract(q) - 0.3 - 0.4 * vec2(h21(hq + 21.0), h21(hq + 22.0));
			float busy = smoothstep(0.35, 0.8, vnoise(spot * 0.17 + 21.0));
			float r = length(o) * 0.31 + (fine - 0.5) * 0.008;
			float gum = (1.0 - smoothstep(0.011, 0.014 + px, r)) * step(h21(hq + 23.0), 0.34 * busy) * fade(d, 8.0, 22.0);
			c = mix(c, vec3(0.028, 0.027, 0.028), gum * 0.75);
			vec2 si = floor(at / 2.7);
			vec2 hs = mod(si, 256.0);
			vec2 so = at - (si + 0.3 + 0.4 * vec2(h21(hs + 24.0), h21(hs + 25.0))) * 2.7;
			float spill = 1.0 - smoothstep(0.7, 1.0, length(so) / (0.12 + 0.5 * h21(hs + 26.0)) + (vnoise(at * 6.0) - 0.5) * 0.7);
			c *= 1.0 - 0.38 * spill * step(h21(hs + 27.0), 0.3) * fade(d, 12.0, 22.0);
		}
		if (!corner) {
			c *= mix(0.72, 1.0, smoothstep(0.0, 0.45, wide - u + (fine - 0.5) * 0.2));
			c *= 1.0 + 0.10 * exp(-pow((u - wide * 0.61) / 0.6, 2.0)) * (1.0 - fresh);      // rubbed clean where everybody walks
		}

		// Lids: water meters by the curb, steel plates over vaults, and in the oldest streets glass that lights a cellar.
		if (!corner && d < 60.0 && wide > 3.0) {
			float i = floor(UV.y / 7.4);
			vec2 hl = vec2(mod(i, 256.0) + floor(street.b * 61.0), sign(UV.x) * 2.0 + 60.0);
			vec2 q = vec2(u - 0.98, UV.y - (i + 0.2 + 0.6 * h21(hl + 2.0)) * 7.4);
			float kind = h21(hl);
			vec2 half_l = kind < 0.28 ? vec2(0.15, 0.22) : (kind < 0.34 ? vec2(0.40, 0.62) : vec2(-1.0));
			q.x -= kind < 0.28 ? 0.0 : 0.55;
			float e = min(half_l.x - abs(q.x), half_l.y - abs(q.y));
			if (e > -0.03) {
				float lid = smoothstep(0.0, px, e);
				vec3 iron;
				if (kind < 0.28) {
					float ring = 1.0 - smoothstep(0.012, 0.012 + px, abs(e - 0.045));
					float hole = 1.0 - smoothstep(0.016, 0.016 + px, length(q - vec2(0.0, 0.10)));
					iron = vec3(0.060, 0.052, 0.045) * (0.7 + 0.6 * fine) * (1.0 + 0.5 * ring) * (1.0 - 0.9 * hole);
				} else {
					vec2 k = q * 21.0;
					float turn = mod(floor(k.x) + floor(k.y), 2.0);
					vec2 f = fract(k) - 0.5;
					f = turn > 0.5 ? f.yx : f;
					float bar = (1.0 - smoothstep(0.8, 1.0, length(f / vec2(0.42, 0.13)))) * fade(d, 5.0, 18.0);
					float split = thin(q.y, 0.008, px);
					iron = vec3(0.115, 0.110, 0.105) * (0.65 + 0.5 * big) * (1.0 + 0.7 * bar) * (1.0 - 0.8 * split);
					iron = mix(iron, vec3(0.10, 0.045, 0.02), smoothstep(0.6, 0.8, vnoise(spot * 5.0)) * 0.5);
				}
				c = mix(mix(c, vec3(0.012), smoothstep(-0.03, -0.02, e) * near), iron, lid);
				metal = lid;
				joint *= 1.0 - lid;
			}
			if (style == 3 && u > wide - 1.5 && u < wide - 0.2) {
				float j = floor(UV.y / 26.0);
				vec2 p = vec2(u - wide + 0.85, UV.y - (j + 0.5) * 26.0);
				if (h21(vec2(j + 7.0, sign(UV.x) + 9.0 + floor(street.b * 31.0))) < 0.45 && abs(p.y) < 1.45 && abs(p.x) < 0.62) {
					vec2 f = fract(p / 0.105) - 0.5;
					float glass = 1.0 - smoothstep(0.36, 0.40 + px * 6.0, length(f));
					float gh = h21(floor(p / 0.105) + 80.0);
					vec3 violet = mix(vec3(0.085, 0.045, 0.13), vec3(0.05, 0.075, 0.09), gh) * (0.6 + 0.9 * gh);
					c = mix(vec3(0.05, 0.047, 0.043) * (0.6 + 0.7 * fine), gh < 0.08 ? vec3(0.10, 0.095, 0.085) : violet, glass);
					metal = glass * 0.9;
					joint = 0.0;
				}
			}
		}
		vec4 sprayed = located(spot, px);
		c = mix(c, sprayed.rgb, sprayed.a * 0.8 * fade(d, 25.0, 60.0));

		// A slab that sank holds a puddle long after the rest has dried.
		float sunk = step(h21(hid + 16.0), 0.05 + 0.10 * age) * (1.0 - fresh);
		low = (style == 3 && u < 1.1 ? 0.0 : sunk) * smoothstep(0.0, 0.22, min(out_of.x, out_of.y) + (vnoise(at * 4.0) - 0.5) * 0.36) * smoothstep(0.42, 0.62, vnoise(at * 1.4 + 3.0) * 0.5 + 0.32);
		low = max(low, joint * 0.3);
		c *= 1.0 - 0.12 * sunk * smoothstep(0.0, 0.2, min(out_of.x, out_of.y));       // silt
	}

	// Joints collect dirt, then moss, then weeds.
	c = mix(c, mix(vec3(0.030, 0.027, 0.022), vec3(0.040, 0.062, 0.016), green), joint * 0.82);
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	if (!face && !ramp && metal < 0.5) {
		float creep = green * smoothstep(0.62, 0.95, vnoise(spot * 2.1 + 30.0) * 0.6 + fine * 0.4 + 0.25 * age) * near;
		c = mix(c, vec3(0.045, 0.065, 0.020) * (0.7 + 0.6 * m.height), creep * 0.55);
	}

	// Concrete soaks: dark in blots at first, all of it after a while. Under an awning it stays pale.
	float open = wetness > 0.03 ? open_sky(wp, CAMERA_POSITION_WORLD, air.xy) : 1.0;
	float wet = smoothstep(0.0, 0.35, wetness * 1.35 - 0.7 * (1.0 - clamp(big + 0.25 * joint + 0.12 * fine, 0.0, 1.0))) * mix(0.08, 1.0, open);
	c *= 1.0 - 0.45 * wet;
	float falling = air.w * open;
	// While it pours a skin of water runs over it to the curb, thickest where the slab is low.
	float film = wet * smoothstep(0.35, 0.8, big * 0.6 + (1.0 - m.height) * 0.45 + 0.35 * falling + 0.12 * fine) * (face ? 0.4 : 0.85);
	float puddle = smoothstep(0.25, 0.6, low * smoothstep(0.0, 0.3, pools)) * mix(0.2, 1.0, open);
	vec2 rings = vec2(0.0);
	if (falling > 0.02 && d < 20.0 && !face) {
		rings = rain_rings(spot, TIME, falling) * fade(d, 8.0, 20.0);
	}
	c *= 1.0 - 0.35 * puddle;
	float white = snowed(wp, up);
	if (white > 0.0) {
		// Everybody walks in the same line, and there it goes gray and flat.
		float trodden = face || ramp || corner ? 0.0 : smoothstep(0.35, 0.65, exp(-pow((u - wide * 0.5) / 0.5, 2.0)) * 0.7 + (vnoise(wp.xz * 3.1) - 0.5) * 0.6);
		c = mix(c, snow_at(wp, d) * mix(1.0, 0.62, trodden), white * mix(1.0, 0.75, trodden));
		bump = mix(bump, snow_slope(wp, d) * mix(1.0, 1.6, trodden), white);
	}
	puddle *= 1.0 - white;
	film *= 1.0 - white;
	ALBEDO = c;
	EMISSION = lamp_mirror(wp, CAMERA_POSITION_WORLD, wet * step(0.85, up) * (1.0 - white) * (0.4 + 0.9 * m.height), puddle, mix(bump, rings, max(puddle, film * 0.6)) * 0.05, falling);
	ROUGHNESS = mix(mix(mix(mix(rough, 0.42, metal), 0.52, wet), 0.30, film), 0.05 + 0.18 * falling * smoothstep(6.0, 20.0, d), puddle);
	SPECULAR = mix(mix(0.3, 0.19, max(film, wet) * (1.0 - metal)), 0.27, puddle);
	AO = m.ao * (1.0 - 0.5 * joint);
	NORMAL = bumped(NORMAL, bump * (1.0 - max(puddle, film * 0.75)), VERTEX, UV, 1.0);
	NORMAL = bumped(NORMAL, rings * 0.20 * max(puddle, film * 0.5) * (1.0 - white), VERTEX, spot, 1.0);
}
