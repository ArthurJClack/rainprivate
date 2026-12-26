shader_type spatial;
// Walls and ceilings indoors, where it never rains. COLOR = the paint. UV2.x: 0 plain, 1 striped paper, 2 panels up to the
// hip, 3 tiles up to the shoulder; floors: 4 vinyl tiles, 5 the same in two colors, 6 small ceramic ones, 7 sealed concrete,
// 8 rubber mats, 9 carpet tiles. The mesh stands with its floor at y = 0 (src/view/interior_view.gd).
#include "res://src/render/noise.gdshaderinc"
varying vec3 at;
varying vec3 facing;
varying flat float kind;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
	kind = UV2.x;
}

void fragment() {
	float d = length(VERTEX);
	float along = abs(facing.x) > 0.5 ? at.z : at.x;
	vec3 c = COLOR.rgb;
	float rough = 0.85;
	if (abs(facing.y) < 0.5) {
		float near = 1.0 - smoothstep(9.0, 22.0, d);
		if (kind > 2.5 && at.y < 1.35) {
			vec2 f = fract(vec2(along, at.y) / 0.15);
			float joint = max(step(f.x, 0.05), step(f.y, 0.05)) * near;
			c = mix(vec3(0.62, 0.66, 0.63), vec3(0.3), joint * 0.7);
			rough = 0.25;
		} else if (kind > 1.5 && kind < 2.5 && at.y < 1.0) {
			float f = abs(fract(along / 0.62) - 0.5) * 0.62;
			float line = (step(0.27, f) + step(abs(at.y - 0.22), 0.012) + step(abs(at.y - 0.82), 0.012) * step(f, 0.27)) * near;
			c = mix(c * 0.5 + vec3(0.2, 0.19, 0.17), c * 0.35, clamp(line, 0.0, 1.0) * 0.5);
			c = at.y > 0.95 ? c * 0.55 : c;
		} else if (kind > 0.5 && kind < 1.5) {
			c *= mix(1.0, 0.88 + 0.12 * step(0.5, fract(along / 0.17)), near);
		}
		if (at.y < 0.13) {
			c = vec3(0.34, 0.31, 0.27);
			c *= at.y > 0.115 ? 0.6 : 1.0;
		}
		// Hands, chairs and years.
		c *= 0.93 + 0.1 * vnoise(vec2(along, at.y) * 1.3) - 0.09 * (1.0 - smoothstep(0.13, 0.5, at.y));
	} else if (kind > 3.5 && facing.y > 0.5) {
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
			float split = vnoise(p * 0.7 + 21.0) + (vnoise(p * 5.0) - 0.5) * 0.06 - 0.5;
			float crack = 1.0 - smoothstep(0.6, 1.6, abs(split) / max(fwidth(split), 0.0015));
			c *= 1.0 - 0.35 * crack * near * step(0.55, vnoise(p * 0.31 + 5.0));
			c *= 1.0 - 0.6 * joint * near;
			rough = mix(0.32, 0.7, worn);
		} else if (kind < 8.5) {
			c = c * 0.35 + smoothstep(0.74, 0.80, fleck) * vec3(0.16, 0.18, 0.22) * close;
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
	} else {
		c *= 0.95 + 0.07 * vnoise(at.xz * 0.9);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
}
