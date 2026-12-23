shader_type spatial;
// Every building shell in one material. UV = (m along the wall, m up), UV2 = (style, +0.5 with windows; seed).
// Styles: 0 siding, 1 brick, 2 concrete, 3 sheet metal, 4 logs, 5 shop front, 6 roof. COLOR = linear tint.
#include "res://src/render/noise.gdshaderinc"

uniform float night = 0.0;             // 0 day .. 1 night: how many windows are lit
varying flat vec2 info;

void vertex() {
	info = UV2;
}

void fragment() {
	float style = floor(info.x + 0.01);
	bool windows = fract(info.x + 0.01) > 0.25;
	float d = length(VERTEX);
	// Boards and bricks blend into their average before they get smaller than a pixel.
	float texel = max(fwidth(UV.x), fwidth(UV.y));
	float near = 1.0 - smoothstep(0.012, 0.045, texel);
	vec2 p = UV + vec2(info.y * 3.7, 0.0);
	vec3 c = mix(vec3(dot(COLOR.rgb, vec3(0.3, 0.6, 0.1))), COLOR.rgb, 0.72);
	float rough = 0.9;
	float spec = 0.25;
	vec3 emit = vec3(0.0);
	float grime = vnoise(p * vec2(0.5, 0.25)) * 0.6 + vnoise(p * vec2(4.0, 0.7)) * 0.4;

	if (style < 0.5) {
		float b = fract(p.y / 0.16);
		c *= mix(0.95, 0.72 + 0.32 * smoothstep(0.0, 0.25, b), near);
	} else if (style < 1.5) {
		vec2 q = vec2(p.x / 0.24, p.y / 0.08);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 f = fract(q);
		float joint = max(1.0 - smoothstep(0.0, 0.07, min(f.x, 1.0 - f.x)), 1.0 - smoothstep(0.0, 0.16, min(f.y, 1.0 - f.y)));
		vec3 brick = c * (0.75 + 0.5 * h21(floor(q)));
		c = mix(c, mix(brick, vec3(0.30, 0.28, 0.25), joint * 0.75), near);
	} else if (style < 2.5) {
		vec2 f = abs(fract(p / vec2(2.4, 1.2)) - 0.5) * vec2(2.4, 1.2);
		float seam = max(smoothstep(1.17, 1.2, f.x), smoothstep(0.57, 0.6, f.y));
		c *= 1.0 - 0.3 * seam * near;
	} else if (style < 3.5) {
		c *= mix(0.9, 0.78 + 0.3 * abs(sin(p.x * 14.0)), near);
		float rust = smoothstep(0.62, 0.85, vnoise(p * vec2(1.6, 0.5)));
		c = mix(c, vec3(0.19, 0.085, 0.04), rust * 0.6);
		rough = 0.55;
		spec = 0.4;
	} else if (style < 4.5) {
		float b = abs(fract(p.y / 0.28) - 0.5) * 2.0;
		c *= mix(0.85, 1.05 - 0.6 * pow(b, 3.0), near) * (0.8 + 0.35 * vnoise(vec2(p.x * 0.7, floor(p.y / 0.28) * 5.0)));
	} else if (style > 5.5) {
		vec2 q = vec2(UV.x / 0.3, UV.y / 0.18);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		c *= mix(0.95, (0.75 + 0.45 * h21(floor(q) + info.y)) * (0.7 + 0.3 * smoothstep(0.0, 0.25, fract(q.y))), near);
		c = mix(c, vec3(0.045, 0.065, 0.025), smoothstep(0.62, 0.8, vnoise(p * 0.45 + 40.0)) * 0.6);   // moss
	}
	// rain streaks and dirt near the ground
	if (style < 5.5) {
		c *= 0.78 + 0.3 * grime;
		c *= mix(0.62, 1.0, smoothstep(-0.2, 1.1, UV.y + grime * 0.5));
	}

	if (windows && UV.y > 0.0) {
		vec2 pitch = style > 4.5 && style < 5.5 ? vec2(3.4, 3.6) : vec2(2.7, 3.0);
		vec2 id = floor(UV / pitch);
		vec2 f = (fract(UV / pitch) - 0.5) * pitch;
		vec2 half_size = style > 4.5 && style < 5.5 ? vec2(1.35, 1.15) : vec2(0.52, 0.68);
		f.y += style > 4.5 && style < 5.5 ? 0.1 : -0.15;
		float h = h21(id + info.y * 1.37);
		vec2 e = half_size - abs(f);
		float glass_e = min(e.x, e.y);
		float frame = step(-0.09, glass_e);
		float glass = step(0.0, glass_e) * step(0.03, abs(f.x)) * (style > 4.5 ? 1.0 : step(0.025, abs(f.y)));
		if (h > 0.14) {
			c = mix(c, vec3(0.42, 0.41, 0.38) * (0.7 + 0.3 * grime), frame);
			if (glass > 0.5) {
				float curtain = step(0.45, fract(h * 13.0)) * step(0.18 + 0.2 * fract(h * 31.0), abs(f.x));
				c = mix(vec3(0.018, 0.022, 0.026), vec3(0.20, 0.18, 0.15), curtain * 0.7);
				rough = 0.08;
				spec = 0.6;
				float lit = step(h21(id * 1.7 + info.y), night * 0.55);
				emit = mix(vec3(1.0, 0.62, 0.30), vec3(0.85, 0.92, 1.0), step(0.9, fract(h * 7.0))) * lit * (0.5 + 0.8 * fract(h * 17.0)) * (1.0 - 0.5 * curtain);
			}
		} else if (id.y < 0.5) {
			// a door now and then on the ground floor
			vec2 dp = vec2(abs((fract(UV.x / pitch.x) - 0.5) * pitch.x), UV.y);
			c = mix(c, vec3(0.10, 0.075, 0.055) + 0.05 * h21(id + 5.0), step(dp.x, 0.5) * step(dp.y, 2.1));
		}
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = emit;
}
