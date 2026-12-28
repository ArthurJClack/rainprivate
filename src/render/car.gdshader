shader_type spatial;
render_mode cull_disabled;
// A car's body, inside and out. COLOR = linear color of anything that isn't paint. UV2 = (what it is, roughness):
// 0 paint, 1 plain, 2 metal, 3 headlamp, 4 tail lamp and brake, 5 left and 6 right signal, 7 reversing lamp, 8 the dials
// (UV over both), 9 third brake lamp, 10 stripes: paint when `stripe` is black, 11 a mirror.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"
#include "res://src/render/dents.gdshaderinc"
#include "res://src/render/drops.gdshaderinc"
#include "res://src/render/bumped.gdshaderinc"
#include "res://src/render/rain_glass.gdshaderinc"

uniform vec3 paint = vec3(0.3);
uniform vec3 stripe = vec3(0.0);
uniform vec4 lamps = vec4(0.0);         // head, tail, left, right: 0 .. 1, brakes push the tail to 2
uniform vec4 more = vec4(0.0);          // reverse, dash light, brake, dirt
uniform vec4 dials = vec4(0.0);         // speed and revs as a share of the scale, where red starts, fuel
uniform sampler2D cluster : source_color, filter_linear, repeat_disable;      // the dash of whoever sits at the wheel: src/ui/dash/dash.gd
uniform float cluster_wide = 0.0;       // how much wider than high it is, 0 = there is none
global uniform float wetness;
global uniform vec4 air;               // wind to x, wind to z, haze, rain
varying vec3 wp;
uniform int dead = 0;                    // lamps that are broken: head left, right, tail left, right
uniform float blood = 0.0;               // on the front of it
uniform float nose = -2.2;
uniform bool many = false;              // one of a MultiMesh: INSTANCE_CUSTOM = paint, and lamps as bits
varying flat float what;
varying flat vec3 coat_;
varying flat vec4 lit;
varying flat vec4 extra;
varying vec3 rest;
varying float crumpled;

void vertex() {
	what = UV2.x;
	rest = VERTEX;
	crumpled = 0.0;
	if (dented) {
		crumpled = dent(VERTEX, NORMAL);
		// Sheet metal doesn't bend smoothly.
		vec3 p = rest + part_at;
		VERTEX += NORMAL * (vnoise(vec2(p.x * 6.0 + p.y * 5.0, p.z * 6.0 - p.y * 4.0)) - 0.5) * 0.13 * crumpled;
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	coat_ = paint;
	lit = lamps;
	extra = more;
	if (many) {
		coat_ = INSTANCE_CUSTOM.rgb;
		int b = int(INSTANCE_CUSTOM.a + 0.5);
		lit = vec4(float(b & 3) * 0.5, float((b >> 2) & 3) * 0.6, float((b >> 4) & 1), float((b >> 5) & 1));
		extra = vec4(float((b >> 6) & 1), 0.0, float((b >> 7) & 1), 0.3);
	}
}

float needle(vec2 p, float k) {
	float a = mix(2.36, -2.36, k);
	vec2 d = vec2(-sin(a), cos(a));
	float along = dot(p, d);
	return smoothstep(0.045, 0.02, abs(dot(p, vec2(d.y, -d.x)))) * step(-0.12, along) * step(along, 0.78);
}

vec3 dial(vec2 p, float k, float red, float marks) {
	float r = length(p);
	float a = atan(-p.x, p.y);                       // 0 up, + to the left
	float s = (2.36 - a) / 4.72;
	float on = step(0.0, s) * step(s, 1.0);
	float t = abs(fract(s * marks + 0.5) - 0.5) / marks * 4.72 * r;
	float big = smoothstep(0.03, 0.012, t) * step(0.72, r) * step(r, 0.92) * on;
	float small = smoothstep(0.018, 0.008, abs(fract(s * marks * 5.0 + 0.5) - 0.5) / marks / 5.0 * 4.72 * r) * step(0.84, r) * step(r, 0.92) * on;
	vec3 c = mix(vec3(0.85), vec3(0.9, 0.05, 0.02), step(red, s)) * max(big, small * 0.7);
	c += vec3(0.9, 0.05, 0.02) * step(red, s) * on * step(0.93, r) * step(r, 0.98);
	c = mix(c, vec3(1.0, 0.32, 0.05), needle(p, clamp(k, 0.0, 1.0)));
	return c * step(r, 1.0);
}

void fragment() {
	float d = length(VERTEX);
	vec3 c = COLOR.rgb;
	float rough = UV2.y;
	float shine = 0.0;
	METALLIC = 0.0;
	SPECULAR = 0.4;
	bool coat = what < 0.5 || what > 9.5 && what < 10.5;
	vec3 where = rest + part_at;
	if (crumpled > 0.02) {                               // creases
		vec3 f = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		f *= sign(dot(f, NORMAL) + 1e-6);
		NORMAL = normalize(mix(NORMAL, f, clamp(crumpled * 1.6, 0.0, 0.85)));
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		if (coat || what > 1.5) {                    // the inside of a panel: trim
			c = vec3(0.034, 0.034, 0.037);
			rough = 0.85;
			coat = false;
		}
	} else if (coat) {
		c = what > 9.5 && dot(stripe, vec3(1.0)) > 0.0 ? stripe : coat_;
		float top = max(c.r, max(c.g, c.b));         // white paint gives back less than it seems, or the sun wipes out its shape
		c *= top > 0.35 ? (0.35 + (top - 0.35) * 0.42) / top : 1.0;
		float dust = vnoise(rest.xz * 1.9 + rest.y * 2.7) * 0.6 + vnoise(rest.zy * 7.0) * 0.4;
		float low = smoothstep(0.35, -0.35, rest.y);
		float dirt = clamp(extra.w * (0.25 + low * 1.1) * (0.4 + dust), 0.0, 0.85) * fade(d, 40.0, 140.0);
		c = mix(c, vec3(0.075, 0.053, 0.032), dirt);
		// Drops standing on it.
		float open = wetness > 0.03 && d < 45.0 ? open_sky(wp, CAMERA_POSITION_WORLD, air.xy) * wetness : 0.0;
		dirt *= 1.0 - 0.5 * open;                    // it washes off, a little
		rough = mix(mix(0.22, 0.75, dirt), 0.13, open * 0.8);
		if (open > 0.02 && d < 9.0) {
			// Wax makes them round: beads on the hood and the roof, and on the doors they gather and run.
			vec3 n = normalize(NORMAL);
			vec3 side = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
			bool top = side.y > 0.72;
			float across = abs(dot(side, MODEL_MATRIX[0].xyz)) > 0.6 ? rest.z : rest.x;
			vec2 on = top ? rest.xz : vec2(across, rest.y);
			vec3 b = over(bead(on, 0.020, 0.75 * open, 1.0), bead(on + 3.7, 0.0095, 0.75 * open * step(d, 4.0), 2.0));
			if (!top) {
				b = over(b, runner(on, 0.055, TIME, air.w * 0.8, 3.0));
			}
			b.z *= fade(d, 4.0, 9.0);
			NORMAL = bumped(NORMAL, clamp(b.xy, -1.0, 1.0) * 0.5 * b.z, VERTEX, on, 1.0);
			rough = mix(rough, 0.15, b.z);                 // smoother ones sparkle like salt
			c *= 1.0 - 0.25 * b.z * dot(b.xy, b.xy);
		} else if (open > 0.02 && air.w > 0.02) {
			rough += 0.10 * air.w * vnoise(rest.xz * 30.0 + TIME * 3.0);
		}
		SPECULAR = 0.62;
		METALLIC = 0.12 * (1.0 - dirt);
		// Scraped to the primer, and to the steel where it folded.
		float along = where.x + where.z;                 // scratches run along, not in blots
		float marks = (vnoise(vec2(where.y * 42.0, along * 4.0)) - 0.5) * 0.65 + (vnoise(vec2(where.y * 140.0, along * 9.0)) - 0.5) * 0.45 + (vnoise(where.zx * 7.0 + where.y * 9.0) - 0.5) * 0.3;
		float worn = crumpled * 0.62 + marks * smoothstep(0.03, 0.3, crumpled);
		float primer = smoothstep(0.46, 0.56, worn);
		float steel = smoothstep(0.62, 0.72, worn + (vnoise(where.zy * 31.0 + where.x * 19.0) - 0.5) * 0.3);
		c = mix(c, vec3(0.16, 0.155, 0.15), primer);
		c = mix(c, vec3(0.30, 0.29, 0.28), steel);
		rough = mix(rough, 0.62, max(primer, steel));
		METALLIC = mix(METALLIC, 0.7, steel);
		// Snow stays on the roof, the hood and the trunk, ragged at the edges.
		float high = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y;
		if (high > snow_line - 30.0) {
			float white = snowed(vec3(rest.x, high, rest.z), (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y + (vnoise(rest.xz * 5.0) - 0.5) * 0.5);
			c = mix(c, snow_at(rest, d), white);
			rough = mix(rough, 0.85, white);
			METALLIC *= 1.0 - white;
			SPECULAR = mix(SPECULAR, 0.2, white);
		}
	} else if (what < 1.5) {                             // rubber and vinyl: never quite black, with a grain up close
		c = c * 0.92 + 0.012;
		c *= 1.0 + (vnoise(rest.xz * 420.0 + rest.y * 300.0) - 0.5) * 0.35 * fade(d, 0.8, 2.0);
	} else if (what > 1.5 && what < 2.5) {
		METALLIC = 0.75;
		SPECULAR = 0.6;
	} else if (what < 6.5 && what > 2.5 && ((dead >> ((where.z < 0.0 ? 0 : 2) + (where.x < 0.0 ? 0 : 1))) & 1) == 1) {
		// Nothing left of it but the bowl and some splinters.
		c = mix(vec3(0.02), COLOR.rgb * 0.6, step(0.72, vnoise(where.xy * 60.0)));
		rough = 0.5;
	} else if (what < 3.5 && what > 2.5) {
		// A bowl behind ribbed glass.
		float rib = 0.75 + 0.25 * sin(rest.x * 260.0) * fade(d, 3.0, 12.0);
		c *= rib;
		shine = lit.x * 9.0;
		METALLIC = 0.3;
	} else if (what > 3.5 && what < 4.5) {
		c *= 0.8 + 0.2 * sin(rest.x * 180.0) * sin(rest.y * 180.0) * fade(d, 3.0, 12.0);
		shine = lit.y * 3.0;
	} else if (what > 4.5 && what < 5.5) {
		shine = lit.z * 5.0;
	} else if (what > 5.5 && what < 6.5) {
		shine = lit.w * 5.0;
	} else if (what > 6.5 && what < 7.5) {
		shine = extra.x * 3.0;
	} else if (what > 7.5 && what < 8.5) {
		vec2 p = vec2(fract(UV.x * 2.0), 1.0 - UV.y) * 2.0 - 1.0;
		c = UV.x < 0.5 ? dial(p * 1.08, dials.x, 2.0, 8.0) : dial(p * 1.08, dials.y, dials.z, 9.0);
		EMISSION = c * mix(0.10, 0.9, extra.y);
		c = c * 0.6 + 0.006;
		if (cluster_wide > 0.0) {
			vec2 q = vec2(UV.x, (UV.y - 0.5) * cluster_wide / 2.54 + 0.5);
			vec4 seen = q.y >= 0.0 && q.y <= 1.0 ? textureLod(cluster, q, 0.0) : vec4(0.0);
			EMISSION = seen.rgb * seen.a * mix(0.16, 0.7, extra.y);
			c = mix(vec3(0.012), seen.rgb * 0.75, seen.a);
		}
		rough = 0.5;
	} else if (what > 10.5) {
		// Behind us: the street, what stands along it and the sky. Not the real ones, but where they would be. A mirror is set for
		// whoever drives and bulges a little, so what it shows goes by the place on the glass (UV, -0.5 .. 0.5).
		vec3 back = vec3(UV.x * 0.9, UV.y * 0.42 + 0.05, 1.0);
		vec3 r = normalize((MODEL_MATRIX * vec4(back, 0.0)).xyz);
		vec3 here = MODEL_MATRIX[3].xyz;
		float house = (atan(r.x, r.z) + (here.x + here.z) * 0.004) * 9.0;
		float top = 0.09 + 0.20 * h21(vec2(floor(house), 3.0)) + abs(back.x) * 0.35 - 0.10 * smoothstep(0.12, 0.0, abs(back.x + 0.05));
		if (back.y > top) {
			c = vec3(0.62);
			METALLIC = 1.0;
			rough = 0.04;
			NORMAL = normalize((VIEW_MATRIX * vec4(r, 0.0)).xyz + VIEW);
		} else if (back.y > 0.0) {
			float windows = step(0.35, fract(house * 5.0)) * step(0.4, fract(back.y * 30.0));
			c = mix(vec3(0.05, 0.047, 0.045), vec3(0.17, 0.12, 0.10), h21(vec2(floor(house), 8.0))) * (1.0 - 0.45 * windows);
			rough = 0.7;
		} else {
			float beside = back.x / max(-back.y, 0.004) * 1.2;      // m to the right on the ground
			c = vec3(0.055, 0.057, 0.06);
			c = mix(c, vec3(0.42, 0.27, 0.035), step(abs(beside + 1.9), 0.10));
			c = mix(c, vec3(0.19, 0.19, 0.18), step(3.0, beside) + step(beside, -7.0));
			rough = 0.8;
		}
	} else if (what > 8.5) {
		shine = extra.z * 4.0;
	}
	if (blood > 0.0 && FRONT_FACING) {
		float front = smoothstep(nose + 1.5, nose + 0.1, where.z);
		float spots = vnoise(where.xy * 9.0 + where.z * 6.0) * 0.6 + vnoise(where.xy * 31.0 + where.z * 27.0) * 0.4;
		float b = smoothstep(0.86 - 0.42 * blood * front, 0.92 - 0.42 * blood * front, spots) * step(0.02, front);
		c = mix(c, vec3(0.085, 0.004, 0.003), b * 0.92);
		rough = mix(rough, 0.3, b);
	}
	if (hole_count > 0) {
		float h = hole(where);
		float ring = 0.011 + 0.004 * vnoise(where.zy * 300.0 + where.x * 200.0);
		c = mix(c, vec3(0.36), step(h, ring) * step(what, 2.5));
		c = mix(c, vec3(0.0), step(h, 0.0065));
	}
	ALBEDO = min(c, vec3(0.62));            // the whitest paint there is: more burns out in the sun
	ROUGHNESS = rough;
	if (shine > 0.0) {
		EMISSION = COLOR.rgb * shine;
	}
}
