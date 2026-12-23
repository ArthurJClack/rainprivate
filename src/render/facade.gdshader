shader_type spatial;
// Every building shell in one material. UV = (m along the wall, m up), UV2 = (style, +0.5 with windows; seed).
// Styles: 0 siding, 1 brick, 2 concrete, 3 sheet metal, 4 logs, 5 shop front, 6 roof. COLOR = linear tint.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/materials.gdshaderinc"

uniform float night = 0.0;             // 0 day .. 1 night: how many windows are lit
varying flat vec2 info;

void vertex() {
	info = UV2;
}

void fragment() {
	float style = floor(info.x + 0.01);
	bool windows = fract(info.x + 0.01) > 0.25;
	float d = length(VERTEX);
	vec2 p = UV + vec2(info.y * 3.7, 0.0);
	vec3 c = mix(vec3(dot(COLOR.rgb, vec3(0.3, 0.6, 0.1))), COLOR.rgb, 0.72);
	float rough = 0.9;
	float spec = 0.25;
	vec3 emit = vec3(0.0);
	float grime = vnoise(p * vec2(0.5, 0.25)) * 0.6 + vnoise(p * vec2(4.0, 0.7)) * 0.4;

	// Which material: siding, brick, concrete, metal, logs, shop fronts are plaster, roofs are shingles.
	Mat m = with_grain(mat_at(style, UV + vec2(floor(info.y) * 0.75, 0.0)), style, UV, d);
	c *= m.color * (style > 5.5 ? 2.6 : 1.4);
	rough = m.rough;
	spec = style > 2.5 && style < 3.5 ? 0.45 : 0.25;
	float flat_glass = 0.0;
	// rain streaks and dirt near the ground
	if (style < 5.5) {
		c *= 0.80 + 0.28 * grime;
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
			flat_glass = frame;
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
	AO = mix(m.ao, 1.0, flat_glass);
	NORMAL = bumped(NORMAL, m.bump * (1.0 - flat_glass), VERTEX, UV, 1.0);
	EMISSION = emit;
}
