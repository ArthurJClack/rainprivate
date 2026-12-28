shader_type spatial;
// Walls, ceilings and floors indoors, where it never rains. COLOR = the paint. UV2.x = a style of data/interiors/walls.json,
// for a wall more than that, and UV2.y how big it is: `info` in src/interiors/walls.gd. Floors: 4 vinyl tiles, 5 the same in two colors, 6 small ceramic ones, 7 sealed concrete, 8 rubber mats,
// 9 carpet tiles, 10 boards, 11 parquet, 12 an arcade's carpet, 13 a hotel's.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/bump.gdshaderinc"
uniform sampler2DArray tex_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;      // a = how far the paint colors it
uniform sampler2DArray tex_n : filter_linear_mipmap, repeat_enable;      // just the slope
uniform vec4 looks[200];                // five for each style: src/interiors/walls.gd
varying vec3 at;
varying vec3 facing;
varying flat float kind;
varying flat vec3 reach;                // m of a wall: its middle over the floor, half its height, half its length
varying flat float baked;               // 1: the mesh is turned and moved, what counts is the box
varying flat vec4 look;                 // layer above, layer below or -1, m that one is high, how rough the upper one is
varying flat vec4 upper;                // its color (r < 0: the paint) and how many m it covers
varying flat vec4 lower;
varying flat vec4 trim;                 // color of the moldings, m of the skirting
varying flat vec4 rest;                 // how rough the lower one is, m of the rail on it, m under the ceiling

void vertex() {
	at = VERTEX;
	facing = NORMAL;
	kind = floor(UV2.x + 0.001);
	float big = abs(UV2.y);
	reach = vec3((UV2.x - kind) * 10.0, floor(big + 0.0005) * 0.01, fract(big + 0.0005) * 100.0);
	baked = UV2.y < 0.0 ? 1.0 : 0.0;
	int k = clamp(int(kind), 0, 39) * 5;
	look = looks[k];
	upper = looks[k + 1];
	lower = looks[k + 2];
	trim = looks[k + 3];
	rest = looks[k + 4];
}

void fragment() {
	float d = length(VERTEX);
	vec3 c = COLOR.rgb;
	float rough = 0.85;
	bool slab = reach.y == 0.0 && facing.y > -0.5;      // a piece of floor, also where a step shows its edge
	if (!slab && facing.y < 0.5) {
		bool wall = facing.y > -0.5;
		float y = reach.y > 0.0 ? UV.y + reach.x : 9.0;      // m over the floor
		vec2 p = wall ? vec2(abs(facing.x) > 0.5 ? at.z * -facing.x : at.x * facing.z, -y) : at.xz;
		p = mix(p, wall ? vec2(UV.x, -y) : UV, baked);
		bool under = wall && look.y > -0.5 && y < look.z;
		vec4 on = under ? lower : upper;
		// The derivatives must not see the jump from one material to the next.
		vec2 px = dFdx(p) / on.w;
		vec2 py = dFdy(p) / on.w;
		vec3 q = vec3(p / on.w, under ? look.y : look.x);
		vec4 t = textureGrad(tex_c, q, px, py);
		c = t.rgb * mix(vec3(1.0), on.r < 0.0 ? c : on.rgb, t.a);
		rough = mix(0.9, under ? rest.x : look.w, t.a);
		if (d < 8.0) {
			vec2 slope = textureGrad(tex_n, q, px, py).rg * 2.0 - 1.0;
			NORMAL = kit_bumped(NORMAL, slope * fade(d, 3.5, 8.0), VERTEX, p);
		}
		if (wall) {
			float top = reach.x + reach.y - y;           // m to the ceiling
			float lit = 1.0;
			if (y < trim.w) {                            // the skirting, rounded on top
				float e = trim.w - y;
				c = trim.rgb * (0.80 + 0.22 * smoothstep(0.0, 0.010, e) - 0.16 * smoothstep(0.026, 0.020, e) * smoothstep(0.014, 0.020, e));
				rough = 0.5;
			} else if (under && look.z - y < rest.y) {
				float e = (look.z - y) / rest.y;
				c = trim.rgb * (1.12 - 0.5 * e);
				rough = 0.4;
			} else if (reach.x + reach.y > 2.1 && top < rest.z) {  // the molding: a cove between two beads
				float e = top / rest.z;
				c = trim.rgb * (0.72 + 0.34 * smoothstep(0.0, 0.7, e) - 0.30 * smoothstep(0.80, 0.86, e) * smoothstep(0.96, 0.90, e));
				rough = 0.55;
			} else {
				// Hands, chairs and years, and dust above the skirting.
				float grime = vnoise(p * vec2(1.3, 1.7) + facing.xz * 7.0);
				lit = 0.92 + 0.11 * grime - 0.10 * (1.0 - smoothstep(trim.w, trim.w + 0.35, y)) * (0.4 + grime);
				lit *= 1.0 - 0.25 * smoothstep(0.05, 0.0, top - rest.z);
			}
			// Less light finds its way into the corners.
			if (reach.y > 0.5) {
				float side = reach.z - abs(UV.x);
				lit *= 1.0 - 0.16 * smoothstep(0.30, 0.0, side) * step(0.0, side) - 0.10 * smoothstep(0.40, 0.0, top);
			}
			c *= lit;
		} else {
			c *= 0.93 + 0.10 * vnoise(at.xz * 0.9);
		}
	} else if (kind > 11.5) {
		vec2 p = at.xz;
		float close = 1.0 - smoothstep(2.5, 9.0, d);
		float worn = vnoise(p * 0.55 + 3.0) * 0.65 + vnoise(p * 2.1) * 0.35;
		float px = max(fwidth(p.x) + fwidth(p.y), 0.0005);
		if (kind < 12.5) {                           // shapes thrown about, as bright as the machines
			for (int k = 0; k < 2; k++) {
				float size = k == 0 ? 0.62 : 0.31;
				vec2 q = p / size + float(k) * vec2(0.37, 0.71);
				vec2 id = floor(q);
				float h = h21(id + 31.0 + float(k) * 9.0);
				float turn = h * 40.0;
				vec2 f = (fract(q) - 0.5 + (vec2(h, fract(h * 7.0)) - 0.5) * 0.24) * mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * size;
				float s;
				float what = fract(h * 13.0);
				if (what < 0.3) {
					s = abs(length(f) - 0.20 * size) - 0.012;
				} else if (what < 0.6) {
					s = max(abs(f.y - 0.045 * (abs(fract(f.x / 0.09) - 0.5) * 4.0 - 1.0)) - 0.010, abs(f.x) - 0.30 * size);
				} else if (what < 0.85) {
					s = max(max(f.x * 0.866 + f.y * 0.5, -f.x * 0.866 + f.y * 0.5), -f.y) - 0.10 * size;
				} else {
					s = length(f) - 0.06 * size;
				}
				float g = fract(h * 29.0);
				vec3 ink = g < 0.25 ? vec3(0.02, 0.50, 0.62) : (g < 0.5 ? vec3(0.62, 0.05, 0.36) : (g < 0.75 ? vec3(0.62, 0.42, 0.03) : vec3(0.20, 0.55, 0.10)));
				c = mix(c, ink, (1.0 - smoothstep(-px * 0.5, px * 0.5, s)) * 0.85 * min(0.08 / px, 1.0));
			}
		} else {                                     // diamonds in a net, a dot in every other
			vec2 q = vec2(p.x + p.y, p.x - p.y) / 0.42;
			vec2 id = floor(q);
			vec2 f = (0.5 - abs(fract(q) - 0.5)) * 0.42;
			float e = min(f.x, f.y);
			float fine = min(0.12 / px, 1.0);
			c *= mix(1.0, 0.80, mod(id.x + id.y, 2.0) * fine);
			c = mix(c, c * 0.4 + vec3(0.30, 0.22, 0.10), (1.0 - smoothstep(0.012, 0.012 + px, abs(e - 0.018))) * 0.75 * fine);
			c = mix(c, vec3(0.42, 0.32, 0.16), (1.0 - smoothstep(0.026, 0.026 + px, abs(length(fract(q) * 0.42 - 0.21) - 0.03))) * mod(id.x, 2.0) * 0.7 * fine);
		}
		float loops = 0.5 + 0.5 * sin(p.x * 420.0) * sin(p.y * 420.0);
		c *= (0.90 + 0.16 * worn) * (1.0 + (loops - 0.5) * 0.30 * close);
		rough = 1.0;
	} else if (kind > 9.5) {                         // boards and parquet, layers 17 and 18
		bool laid = kind > 10.5;
		vec2 p = mix(at.xz, UV.yx, baked);
		float size = laid ? 1.0 : 1.5;
		vec4 t = texture(tex_c, vec3(p / size, laid ? 18.0 : 17.0));
		float worn = vnoise(p * 0.55 + 3.0) * 0.65 + vnoise(p * 2.1) * 0.35;
		c = t.rgb * mix(vec3(dot(COLOR.rgb, vec3(0.34))), COLOR.rgb, 0.55) * (0.62 + 0.24 * worn);
		rough = mix(0.80, 0.34, t.a * (1.0 - 0.6 * worn));
		if (d < 7.0) {
			vec2 slope = texture(tex_n, vec3(p / size, laid ? 18.0 : 17.0)).rg * 2.0 - 1.0;
			NORMAL = kit_bumped(NORMAL, slope * fade(d, 2.5, 7.0), VERTEX, p);
		}
	} else if (kind > 3.5) {
		float near = 1.0 - smoothstep(7.0, 26.0, d);
		float close = 1.0 - smoothstep(2.5, 9.0, d);
		vec2 p = at.xz;
		float worn = vnoise(p * 0.55 + 3.0) * 0.65 + vnoise(p * 2.1) * 0.35;
		float size = kind < 5.5 ? 0.305 : (kind < 6.5 ? 0.10 : (kind < 7.5 ? 3.2 : (kind < 8.5 ? 1.0 : 0.5)));
		vec2 id = floor(p / size);
		vec2 f = (0.5 - abs(fract(p / size) - 0.5)) * size;
		float h = h21(id + 17.0);
		float px = max(fwidth(p.x) + fwidth(p.y), 0.0005) * 0.5;
		float gap = kind < 5.5 ? 0.0012 : (kind < 6.5 ? 0.004 : (kind < 7.5 ? 0.004 : 0.002));
		float joint = (1.0 - smoothstep(gap, gap + px, min(f.x, f.y))) * min(gap * 2.0 / px, 1.0);
		float fleck = vnoise(p * 210.0) * 0.6 + vnoise(p * 83.0 + 9.0) * 0.4;
		if (kind < 5.5) {
			float dark = kind > 4.5 ? mod(id.x + id.y, 2.0) : 0.0;
			c *= mix(1.0, 0.22, dark * mix(0.45, 1.0, near));
			c *= 0.95 + 0.09 * h * near;
			c += (smoothstep(0.68, 0.76, fleck) * 0.10 - smoothstep(0.32, 0.24, fleck) * 0.07) * close;
			c *= 1.0 - 0.55 * joint * near;
			rough = mix(0.28, 0.6, worn);
		} else if (kind < 6.5) {
			c *= 0.90 + 0.16 * h * near;
			c = mix(c, vec3(0.16, 0.155, 0.14), joint * near);
			rough = mix(0.22, 0.7, joint);
		} else if (kind < 7.5) {
			c *= 0.72 + 0.42 * worn + (fleck - 0.5) * 0.16 * close;
			// Hairlines, only where the slab gave way, and gone further off.
			float weak = smoothstep(0.50, 0.68, vnoise(p * 0.31 + 5.0));
			if (weak * near > 0.01) {
				float split = cracks(p * 0.36 + 21.0) / 0.36;
				float wide = 0.0015 + 0.003 * vnoise(p * 2.3);
				c *= 1.0 - 0.55 * weak * near * (1.0 - smoothstep(wide, wide + px, split)) * min(wide * 2.0 / px, 1.0);
			}
			c *= 1.0 - 0.6 * joint * near;
			rough = mix(0.32, 0.7, worn);
		} else if (kind < 8.5) {
			c = c * 0.62 + smoothstep(0.74, 0.80, fleck) * vec3(0.20, 0.23, 0.28) * close;
			c *= 1.0 - 0.7 * joint * near;
			rough = 0.95;
		} else {
			float turned = mod(id.x + id.y, 2.0);
			float loops = 0.5 + 0.5 * sin((turned > 0.5 ? p.x : p.y) * 520.0);
			c *= 0.80 + 0.22 * h * near + 0.16 * (fleck - 0.5) + 0.12 * (loops - 0.5) * close;
			c *= 1.0 - 0.25 * joint * near;
			rough = 1.0;
		}
		// Where everybody walks it is duller, in the corners darker.
		c *= 0.88 + 0.16 * worn;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
}
