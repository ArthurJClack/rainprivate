shader_type spatial;
// Walls and ceilings indoors, where it never rains. COLOR = the paint. UV2.x: 0 plain, 1 striped paper, 2 panels up to the
// hip, 3 tiles up to the shoulder. The mesh stands with its floor at y = 0 (src/view/interior_view.gd).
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
	} else {
		c *= 0.95 + 0.07 * vnoise(at.xz * 0.9);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
}
