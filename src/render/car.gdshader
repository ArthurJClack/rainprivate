shader_type spatial;
render_mode cull_disabled;
// A car's body, inside and out. COLOR = linear color of anything that isn't paint. UV2 = (what it is, roughness):
// 0 paint, 1 plain, 2 metal, 3 headlamp, 4 tail lamp and brake, 5 left and 6 right signal, 7 reversing lamp, 8 the dials
// (UV over both), 9 third brake lamp, 10 stripes: paint when `stripe` is black.
#include "res://src/render/noise.gdshaderinc"

uniform vec3 paint = vec3(0.3);
uniform vec3 stripe = vec3(0.0);
uniform vec4 lamps = vec4(0.0);         // head, tail, left, right: 0 .. 1, brakes push the tail to 2
uniform vec4 more = vec4(0.0);          // reverse, dash light, brake, dirt
uniform vec4 dials = vec4(0.0);         // speed and revs as a share of the scale, where red starts, fuel
uniform float wetness = 0.45;
uniform bool many = false;              // one of a MultiMesh: INSTANCE_CUSTOM = paint, and lamps as bits
varying flat float what;
varying flat vec3 coat_;
varying flat vec4 lit;
varying flat vec4 extra;
varying vec3 rest;

void vertex() {
	what = UV2.x;
	rest = VERTEX;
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
	bool coat = what < 0.5 || what > 9.5;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		if (coat || what > 1.5) {                    // the inside of a panel: trim
			c = vec3(0.018, 0.018, 0.02);
			rough = 0.85;
			coat = false;
		}
	} else if (coat) {
		c = what > 9.5 && dot(stripe, vec3(1.0)) > 0.0 ? stripe : coat_;
		float dust = vnoise(rest.xz * 1.9 + rest.y * 2.7) * 0.6 + vnoise(rest.zy * 7.0) * 0.4;
		float low = smoothstep(0.35, -0.35, rest.y);
		float dirt = clamp(extra.w * (0.25 + low * 1.1) * (0.4 + dust), 0.0, 0.85) * fade(d, 40.0, 140.0);
		c = mix(c, vec3(0.055, 0.048, 0.04), dirt);
		// Drops standing on it.
		float drops = smoothstep(0.62, 0.75, vnoise(rest.xz * 90.0 + rest.y * 70.0)) * fade(d, 2.0, 9.0) * wetness;
		rough = mix(mix(0.22, 0.75, dirt), 0.05, drops * 0.6);
		SPECULAR = 0.62;
		METALLIC = 0.12 * (1.0 - dirt);
		c *= 1.0 - 0.2 * drops;
	} else if (what > 1.5 && what < 2.5) {
		METALLIC = 0.75;
		SPECULAR = 0.6;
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
		rough = 0.5;
	} else if (what > 8.5) {
		shine = extra.z * 4.0;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	if (shine > 0.0) {
		EMISSION = COLOR.rgb * shine;
	}
}
