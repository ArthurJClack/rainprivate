shader_type spatial;
render_mode cull_disabled;
// What a storm drain is made of (src/view/sewer_view.gd). COLOR = tint. UV = m around the tunnel, m along it. UV2.x: 0 old brick,
// 1 concrete, 2 the bottom of the channel, 3 iron, 4 paint, 5 a manhole cover (UV = m from its middle). UV2.y: m over the walkway.
#include "res://src/render/noise.gdshaderinc"
uniform float water = 0.0;          // m over the walkway the water stands, less than 0 below it
varying flat float kind;
varying float high;

void vertex() {
	kind = UV2.x;
	high = UV2.y;
}

void fragment() {
	float d = length(VERTEX);
	vec2 p = UV;
	vec3 c = COLOR.rgb;
	float rough = 0.8;
	float shine = 0.3;
	float metal = 0.0;
	float near = 1.0 - smoothstep(9.0, 24.0, d);
	float close = 1.0 - smoothstep(2.5, 8.0, d);
	float big = vnoise(p * vec2(0.9, 0.35) + 7.0);
	float mid = vnoise(p * 2.3 + 31.0);
	float fine_ = vnoise(p * 47.0);
	// Old high water: a dark, slimy band, with an edge that wanders.
	float line = 0.32 + 0.12 * vnoise(vec2(p.y * 0.4, 3.0)) + 0.05 * mid;
	float slime = 1.0 - smoothstep(line - 0.05, line + 0.04, high);
	if (kind < 0.5) {
		vec2 b = p / vec2(0.075, 0.215);
		b.y += 0.5 * mod(floor(b.x), 2.0);
		vec2 id = floor(b);
		vec2 f = (0.5 - abs(fract(b) - 0.5)) * vec2(0.075, 0.215);
		float h = h21(id + 3.0);
		float px = max(fwidth(p.x) + fwidth(p.y), 0.0005) * 0.5;
		float joint = (1.0 - smoothstep(0.005, 0.005 + px, min(f.x, f.y))) * min(0.012 / px, 1.0);
		c *= mix(1.0, 0.62 + 0.7 * h, near);
		c = mix(c, c * vec3(0.5, 0.46, 0.44), step(0.9, h) * near);
		c *= 0.86 + 0.28 * fine_ * close + 0.12 * (1.0 - close);
		c = mix(c, vec3(0.17, 0.165, 0.15), joint * near * 0.85);
		// Lime that ran out of the joints, and roots of black where water keeps coming.
		float lime = smoothstep(0.62, 0.86, vnoise(vec2(p.y * 1.7, p.x * 0.35 + 11.0))) * smoothstep(0.45, 0.75, big);
		c = mix(c, vec3(0.42, 0.41, 0.36) * (0.8 + 0.4 * fine_), lime * 0.6);
		float wet = smoothstep(0.52, 0.72, vnoise(vec2(p.y * 2.6 + 50.0, p.x * 0.9)) * 0.7 + mid * 0.3);
		c *= 1.0 - 0.32 * wet;
		rough = mix(0.85, 0.28, max(wet, slime));
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, 0.0, (h - 0.5) * 0.12 * close, 0.0)).xyz);
	} else if (kind < 1.5) {
		float worn = big * 0.6 + mid * 0.4;
		c *= 0.7 + 0.5 * worn + (fine_ - 0.5) * 0.18 * close;
		float weak = near * step(0.5, vnoise(p * 0.4 + 60.0));
		if (weak > 0.01) {
			float split = cracks(p * 0.5 + 21.0) * 2.0;
			c *= 1.0 - 0.5 * weak * (1.0 - smoothstep(0.003, 0.004 + fwidth(p.x) + fwidth(p.y), split));
		}
		float every = abs(fract(p.y / 3.0) - 0.5) * 3.0;
		c *= 1.0 - 0.5 * step(1.49, every) * near;
		float pool = smoothstep(0.5, 0.62, vnoise(p * vec2(1.6, 0.8) + 90.0));
		c *= 1.0 - 0.3 * pool;
		rough = mix(0.8, 0.12, pool);
		slime *= 0.25;
	} else if (kind < 2.5) {
		c *= 0.6 + 0.5 * mid + (fine_ - 0.5) * 0.3 * close;
		rough = 0.35;
	} else if (kind < 3.5) {
		float rust = smoothstep(0.35, 0.65, vnoise(p * 9.0) * 0.6 + big * 0.4);
		c = mix(c, vec3(0.16, 0.065, 0.028) * (0.7 + 0.6 * fine_), rust * 0.8);
		rough = mix(0.45, 0.9, rust);
		metal = 0.5 * (1.0 - rust);
	} else if (kind > 4.5) {
		float r = length(p);
		vec2 g = abs(fract(p / 0.052) - 0.5);
		float stud = step(max(g.x, g.y), 0.3) * step(r, 0.285);
		float ring = step(0.3, r) * step(r, 0.318) + step(0.348, r);
		float hole = step(length(abs(p) - vec2(0.2, 0.0)), 0.016) + step(length(abs(p) - vec2(0.0, 0.2)), 0.016);
		c *= mix(1.0, 0.55 + 0.75 * max(stud, ring), 1.0 - smoothstep(14.0, 30.0, d));
		c *= 1.0 - 0.9 * min(hole, 1.0);
		c = mix(c, vec3(0.14, 0.07, 0.04), smoothstep(0.5, 0.8, vnoise(p * 14.0 + 5.0)) * 0.5);
		rough = 0.5 - 0.15 * stud;
		metal = 0.55;
	}
	if (kind < 3.5) {
		c = mix(c, vec3(0.045, 0.06, 0.03) * (0.6 + 0.8 * mid), slime * 0.7);
		rough = mix(rough, 0.25, slime * 0.8);
		c *= 1.0 - 0.4 * (1.0 - smoothstep(water, water + 0.06, high)) ;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = shine;
	METALLIC = metal;
}
