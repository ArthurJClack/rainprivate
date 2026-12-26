shader_type spatial;
// Every roof. UV2 = (kind + 0.9 x how worn it is, seed), UV in meters. Kinds, in the order of src/bake/roofs.gd:
// 0 tar and gravel, 1 rolled felt with grit on it, 2 white sheet welded at the seams, 3 black rubber, 4 shingles, 5 metal with standing seams.
// Flat ones: UV from the middle, the second one towards the street; COLOR = (half its width / 64, half its depth / 64, drains in a row / 16, tint).
// Pitched ones: UV = (along the eave, up the slope); COLOR = tint, its alpha = how long the slope is / 16.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"
#include "res://src/render/materials.gdshaderinc"

const vec3 MOSS = vec3(0.095, 0.130, 0.030);
const vec3 TAR = vec3(0.040, 0.038, 0.037);
#include "res://src/render/drops.gdshaderinc"
global uniform float wetness;
global uniform vec4 air;               // wind to x, wind to z, haze, rain
global uniform float pools;
varying flat vec2 info;
varying vec3 wp;
varying flat vec3 way;

void vertex() {
	info = UV2;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// A line w wide that gets fainter, not jagged, where a pixel is wider than that.
float line(float x, float w, float px) {
	float r = max(w, px);
	return (1.0 - smoothstep(r * 0.5, r * 0.5 + px, abs(x))) * min(w / r, 1.0);
}

void fragment() {
	int kind = int(floor(info.x + 0.001));
	float age = clamp(fract(info.x + 0.001) / 0.9, 0.0, 1.0);
	float seed = info.y;
	vec2 p = UV;
	float d = length(VERTEX);
	vec2 q = p + vec2(seed * 3.7, seed * 1.9);
	float big = vnoise(q * 0.17) * 0.6 + vnoise(q * 0.53 + 9.0) * 0.4;
	float mid = vnoise(q * 2.1) * 0.6 + vnoise(q * 5.3) * 0.4;
	float grit = mix(0.5, h21(floor(q * 70.0)), fade(d, 4.0, 16.0));
	float px = max(max(fwidth(p.x), fwidth(p.y)), 0.001);
	vec3 c = vec3(0.1);
	float rough = 0.93;
	float spec = 0.22;
	vec2 slope = vec2(0.0);
	float wet = wetness * 0.8;
	vec2 rings = vec2(0.0);

	if (kind < 4) {
		vec2 hs = COLOR.rg * 64.0;
		float tint = COLOR.a;
		float drains = round(COLOR.b * 16.0);
		// Where the water goes: to drains down the middle, or to the two back corners.
		vec2 to = drains > 0.5 ? vec2((fract((p.x + hs.x) * drains / (2.0 * hs.x)) - 0.5) * 2.0 * hs.x / drains, p.y) : vec2(hs.x - 0.5 - abs(p.x), p.y + hs.y - 0.5);
		float far = length(to);
		vec2 e = hs - 0.3 - abs(p);
		float edge = min(e.x, e.y);
		// Insulation sags with age: that is where it stands after the rain, and dirt is left behind when it dries.
		float sag = vnoise(q * 0.21 + 31.0) * 0.75 + vnoise(q * 0.8 + 5.0) * 0.25;
		float deep = sag - 0.80 + 0.22 * age - far * 0.012 + 0.10 * exp(-far * 0.9);
		float seam = 0.0;
		float worn = 0.0;
		if (kind == 0) {
			c = vec3(0.235, 0.222, 0.200) * (0.75 + 0.5 * tint) * (0.55 + 0.9 * grit) * (0.82 + 0.36 * mid);
			// The wind sweeps gravel out of the corners and off the edges; the tar under it dries and cracks.
			worn = smoothstep(0.62, 0.72, big + 0.30 * age - 0.05 * min(edge, 4.0) + 0.12 * mid);
			vec2 cr = q * 5.0 + mid;
			float crack = smoothstep(0.02, 0.0, abs(vnoise(cr) - 0.5)) * fade(d, 6.0, 22.0);
			c = mix(c, TAR * (1.5 + 0.8 * grit) * (1.0 - 0.6 * crack), worn);
			slope = (vec2(grit, h21(floor(q * 70.0) + 7.0)) - 0.5) * 0.9 * fade(d, 4.0, 16.0) * (1.0 - worn);
		} else {
			float wide = kind == 1 ? 1.0 : (kind == 2 ? 3.05 : 6.1);
			float row = floor(p.y / wide + 200.0);
			float v = fract(p.y / wide + 200.0) * wide;
			float long_ = kind == 1 ? 10.0 : 30.0;
			float u = (fract((p.x + h21(vec2(row, seed)) * long_) / long_)) * long_;
			float roll = h21(vec2(row, seed + floor((p.x + h21(vec2(row, seed)) * long_) / long_)));
			seam = max(line(v, kind == 1 ? 0.03 : 0.05, px), line(u, kind == 1 ? 0.03 : 0.05, px));
			float lap = smoothstep(0.0, 0.02, v) * (1.0 - smoothstep(0.02, 0.06, v));
			slope.y -= lap * 0.5 * fade(d, 5.0, 20.0);
			if (kind == 1) {
				float pick = h21(vec2(seed, 4.0));
				vec3 cap = pick < 0.4 ? vec3(0.170, 0.174, 0.180) : (pick < 0.6 ? vec3(0.30, 0.285, 0.26) : (pick < 0.8 ? vec3(0.105, 0.140, 0.112) : vec3(0.19, 0.105, 0.078)));
				c = cap * (0.80 + 0.40 * tint) * (0.88 + 0.24 * roll) * (0.72 + 0.56 * grit) * (0.88 + 0.24 * mid);
				worn = smoothstep(0.66, 0.80, big + 0.26 * age + 0.10 * mid);       // the grit washes off
				c = mix(c, TAR * 2.2, worn * 0.75);
				c = mix(c, TAR, seam * 0.85);
			} else if (kind == 2) {
				c = vec3(0.56, 0.565, 0.56) * (0.94 + 0.06 * roll);
				float dirt = clamp(age * (0.25 + 0.75 * big) + 0.20 * mid * age + 0.25 * age * exp(-far * 0.25), 0.0, 1.0);
				c = mix(c, vec3(0.20, 0.19, 0.165), dirt * 0.8);
				c *= 1.0 - 0.28 * seam;
				rough = 0.62;
			} else {
				c = vec3(0.070, 0.071, 0.074) * (0.9 + 0.2 * roll);
				c = mix(c, vec3(0.24, 0.232, 0.218), age * (0.15 + 0.45 * big));      // chalky with dust
				c = mix(c, vec3(0.03), seam * 0.6);
				rough = 0.7;
			}
			// Blisters where damp got under it.
			if (kind == 1) {
				vec2 b = fract(q * 0.45) - 0.5 + (h21(floor(q * 0.45) + 2.0) - 0.5) * 0.4;
				float r = length(b) / 0.13;
				float has = step(1.0 - 0.22 * age, h21(floor(q * 0.45) + 8.0));
				slope += has * step(r, 1.0) * normalize(b + 1e-4) * sin(r * 3.14) * 0.35;
			}
		}
		// Patches: a square of newer stuff in a rim of black mastic.
		vec2 cell = floor(p / 5.0);
		float luck = h21(cell + seed * 0.7);
		vec2 half_ = vec2(0.35 + 0.8 * h21(cell + 3.0 + seed), 0.3 + 0.5 * h21(cell + 6.0 + seed));
		vec2 off = abs(p - (cell + 0.5) * 5.0 - (vec2(h21(cell + 11.0), h21(cell + 17.0)) - 0.5) * 2.4) - half_;
		float in_ = max(off.x, off.y);
		if (luck < 0.10 + 0.24 * age && in_ < 0.10 && edge > 1.5) {
			float rim = 1.0 - smoothstep(0.05, 0.05 + px, abs(in_ - 0.03 + 0.03 * mid));
			vec3 new_ = kind == 2 ? vec3(0.50) : (kind == 0 ? TAR * 2.4 : vec3(0.085, 0.087, 0.09) * (0.7 + 0.6 * grit));
			c = mix(c, new_, step(in_, 0.0));
			c = mix(c, kind == 2 ? c * 0.7 : TAR * 1.2, rim);
			rough = mix(rough, 0.55, rim);
		}
		// The strip that runs up the parapet, and what the wind leaves along it.
		c = mix(c, kind == 2 ? c * 0.85 : TAR * 2.0, (1.0 - smoothstep(0.24, 0.24 + px, edge)) * (kind == 0 ? 1.0 : 0.5));
		float litter = smoothstep(0.55, 0.75, mid * 0.6 + big * 0.5 + 0.18 * age - edge * 0.35);
		c = mix(c, vec3(0.055, 0.042, 0.022) * (0.6 + 0.8 * grit), litter * 0.75 * age);
		// Moss likes the damp side: along the southern parapet, whose shadow never leaves.
		float shade = way.y > 0.5 ? smoothstep(0.78, 0.95, big * 0.8 + 0.30 * age - 0.16 * edge + 0.25 * mid) * (kind == 2 ? 0.6 : 1.0) : 0.0;
		c = mix(c, MOSS * (0.7 + 0.6 * grit), shade * 0.7);
		float silt = smoothstep(-0.05, 0.01, deep) * (0.55 + 0.45 * smoothstep(0.02, 0.0, abs(deep)));
		c = mix(c, vec3(0.115, 0.102, 0.078), silt * (kind == 2 ? 0.55 : 0.42));
		if (drains > 0.5) {               // a cast iron strainer in a sump
			float iron = 1.0 - smoothstep(0.15, 0.15 + px, far);
			c = mix(c, vec3(0.02), 1.0 - smoothstep(0.30, 0.30 + px, far) * 0.75 - 0.25);
			c = mix(c, vec3(0.055) * (0.4 + step(0.45, fract(atan(to.y, to.x) * 2.55))), iron);
		}
		float pool = smoothstep(0.0, 0.03, deep - 0.20 * (1.0 - pools)) * step(0.02, pools);
		wet = max(wet, pool);
		c *= 1.0 - 0.42 * wet * (kind == 2 ? 0.5 : 1.0);
		rough = mix(rough, 0.55, wet * 0.6);
		rough = mix(rough, 0.05, pool);
		slope *= 1.0 - pool;
		if (pool > 0.05 && air.w > 0.02 && d < 18.0) {
			rings = rain_rings(mod(wp.xz, 256.0), TIME, air.w) * pool * fade(d, 8.0, 18.0);
		}
		spec = mix(mix(spec, 0.4, wet), 0.30, pool);
	} else {
		float top = COLOR.a * 16.0;
		float north = clamp(-way.z * 1.7, 0.0, 1.0);
		float zinc = step(h21(vec2(seed, 9.0)), 0.25) * smoothstep(top - 2.2, top - 1.2, p.y);      // a strip at the ridge keeps what is under it clean
		c = COLOR.rgb * (kind == 4 ? 2.1 : 1.0);
		if (kind == 4) {
			const float H = 0.143;               // what shows of each course
			float near = fade(d, 14.0, 48.0);
			float row = floor(p.y / H);
			float v = fract(p.y / H);
			bool cut = h21(vec2(seed, 2.0)) < 0.4;                // three tabs to a strip, or laminated ones of any width
			float w = 0.305;
			float u = p.x / w + (cut ? 0.5 * mod(row, 2.0) : h21(vec2(row, seed)) * 7.0);
			float id = floor(u);
			float f = fract(u);
			float one = h21(vec2(id, row + seed));
			float thick = cut ? 1.0 : step(0.45, one);
			c *= mix(1.0, (0.80 + 0.40 * one) * (0.75 + 0.5 * grit), max(near, 0.25));
			float bald = smoothstep(0.66, 0.86, big * 0.7 + mid * 0.35 + 0.22 * age - 0.05);
			c = mix(c, TAR * 2.6, bald * 0.6);                       // the grit ends up in the gutter
			float butt = (1.0 - smoothstep(0.0, 0.13, v)) * thick;
			float slot = cut ? line(min(f, 1.0 - f) * w, 0.010, px) : line(min(f, 1.0 - f) * w, 0.005, px) * thick;
			c *= 1.0 - near * max(butt * 0.72, slot * 0.75);
			slope.y = near * (butt * 0.6 - 0.05);
			// Some have blown off: the felt shows until somebody comes up.
			float gone = step(1.0 - 0.007 * age * age, h21(vec2(floor(u * 0.5), floor(p.y / (H * 2.0)) + seed * 1.3)));
			c = mix(c, vec3(0.030, 0.029, 0.028), gone);
			vec2 cell = floor(p / vec2(4.0, 2.86));
			if (h21(cell + seed * 1.1) < 0.08 * age) {             // and somebody did
				vec2 o = abs(p - (cell + 0.5) * vec2(4.0, 2.86)) - vec2(0.9, 0.43);
				c = mix(c, c * 1.6 + 0.015, step(max(o.x, o.y), 0.0));
			}
			// Black streaks of algae running down, moss from the shaded edges of the courses.
			float streak = vnoise(vec2(p.x * 1.4 + seed, p.y * 0.10)) * 0.7 + vnoise(vec2(p.x * 5.0, p.y * 0.25 + seed)) * 0.3;
			c *= 1.0 - 0.55 * (1.0 - zinc) * smoothstep(0.45, 0.75, streak + 0.15 * north) * age;
			float grows = big * 0.5 + mid * 0.38 + 0.16 * north + 0.26 * age + 0.10 * (1.0 - v) * near - 0.14 * smoothstep(1.0, 5.0, p.y);
			float moss = smoothstep(0.80, 0.92, grows) * (1.0 - zinc);
			c = mix(c, MOSS * (0.6 + 0.9 * grit), moss * 0.9);
			slope += (vec2(mid, big) - 0.5) * moss * 0.8 * near;
			// The caps along the ridge.
			float cap = smoothstep(top - 0.16 - px, top - 0.16, p.y);
			c = mix(c, COLOR.rgb * 2.1 * (0.85 + 0.3 * h21(vec2(floor(p.x / 0.13), seed))) * (1.0 - 0.6 * near * step(fract(p.x / 0.13), 0.12)), cap);
			wet *= 0.9;
		} else {
			float x = (fract(p.x / 0.45) - 0.5) * 0.45;
			float rib = 1.0 - smoothstep(0.018, 0.018 + px, abs(x));
			c *= 0.92 + 0.16 * h21(vec2(floor(p.x / 0.45), seed));
			slope.x = clamp(x / 0.018, -1.0, 1.0) * rib * 0.8 * fade(d, 20.0, 60.0) + (vnoise(vec2(p.x * 2.2, p.y * 0.5) + seed) - 0.5) * 0.10;
			c *= 1.0 - 0.35 * line(x - 0.03, 0.02, px);
			float rust = smoothstep(0.80, 0.95, vnoise(vec2(p.x * 3.0, p.y * 0.4) + seed) * 0.6 + mid * 0.3 + 0.28 * age);
			c = mix(c, vec3(0.16, 0.062, 0.025), rust * 0.7);
			c = mix(c, MOSS, smoothstep(0.75, 0.9, big * 0.6 + 0.2 * north + 0.2 * age + mid * 0.2 - p.y * 0.12) * 0.6);
			c *= mix(1.0, 0.7, smoothstep(top - 0.18 - px, top - 0.18, p.y));
			rough = mix(0.42, 0.8, max(rust, age * 0.5));
			spec = 0.5;
		}
		c *= 1.0 - 0.38 * wet * (kind == 4 ? 1.0 : 0.4);
		rough = mix(rough, kind == 4 ? 0.55 : 0.22, wet);
		spec = mix(spec, 0.42, wet);
		if (air.w > 0.02 && d < 45.0) {         // it comes down the slope in a sheet that wrinkles, faster on metal
			float quick = kind == 4 ? 1.1 : 2.4;
			float sheet = vnoise(vec2(p.x * 7.0, p.y * 2.2 + TIME * quick)) * 0.6 + vnoise(vec2(p.x * 19.0, p.y * 5.0 + TIME * quick * 1.6)) * 0.4;
			slope += vec2(sheet - 0.5, 0.0) * 0.35 * air.w * fade(d, 15.0, 45.0);
			rough = mix(rough, 0.18, air.w * smoothstep(0.45, 0.7, sheet) * fade(d, 15.0, 45.0) * (kind == 4 ? 0.6 : 1.0));
		}
	}
	float white = snowed(wp, way.y);
	ALBEDO = mix(c, snow_at(wp, d), white);
	ROUGHNESS = mix(rough, 0.9, white);
	SPECULAR = spec;
	NORMAL = bumped(NORMAL, mix(slope, snow_slope(wp, d) * 0.7, white), VERTEX, UV, 1.0);
	NORMAL = bumped(NORMAL, rings * 0.2 * (1.0 - white), VERTEX, wp.xz, 1.0);
}
