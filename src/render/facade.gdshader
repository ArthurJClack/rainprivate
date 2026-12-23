shader_type spatial;
// Every building shell in one material. UV = (m along the wall, m up), UV2 = (style, +0.5 with windows; seed).
// Styles: 0 siding, 1 brick, 2 concrete, 3 sheet metal, 4 logs, 5 shop front, 6 roof. COLOR = linear tint.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/materials.gdshaderinc"

// [m between windows, floor height, half width, half height], in the order of data/building_styles.json `_windows`
const vec4 LAYOUTS[8] = {vec4(2.7, 3.0, 0.52, 0.68), vec4(2.4, 3.4, 0.5, 0.9), vec4(4.0, 4.0, 1.55, 1.2), vec4(2.6, 3.5, 0.85, 0.95),
	vec4(3.2, 3.6, 1.56, 0.8), vec4(1.6, 3.8, 0.76, 1.72), vec4(3.2, 3.1, 0.95, 0.72), vec4(3.0, 3.6, 0.62, 1.05)};
uniform float night = 0.0;             // 0 day .. 1 night: how many windows are lit
varying flat vec2 info;
varying flat float code;

void vertex() {
	info = UV2;
	code = COLOR.a;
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

	if (windows && code < 0.9) {
		// The city's buildings: a layout per style, frames with mullions, glass set back in the wall.
		int which = clamp(int(round(code * 32.0)) - 1, 0, 7);
		vec4 L = LAYOUTS[which];
		vec2 id = floor(UV / L.xy);
		vec2 f = (fract(UV / L.xy) - 0.5) * L.xy;
		float px = max(fwidth(UV.x), 0.004);
		float h = h21(id + info.y * 1.37);
		vec2 e = L.zw - abs(f);
		if (which == 7) {                 // round tops
			vec2 q = vec2(f.x, max(f.y - (L.w - L.z), 0.0));
			e = min(e, vec2(L.z - length(q)));
		}
		float edge = min(e.x, e.y);
		float frame = smoothstep(-px, px, edge + 0.10);
		float glass = smoothstep(-px, px, edge);
		// mullions: panes for lofts, a middle rail for sashes, posts for the rest
		vec2 bar = which == 2 ? vec2(0.52, 0.6) : (which == 5 ? vec2(9.0) : (which == 4 ? vec2(1.04, 9.0) : (which == 6 ? vec2(0.95, 9.0) : vec2(9.0, L.w))));
		vec2 g = abs(fract(f / bar + (which == 2 ? 0.5 : 0.0)) - 0.5) * bar;
		vec2 to_bar = bar * 0.5 - g;
		glass *= 1.0 - (1.0 - smoothstep(0.022, 0.022 + px, min(to_bar.x, to_bar.y))) * fade(d, 40.0, 140.0);
		vec3 trim = which == 2 || which == 5 ? vec3(0.05, 0.055, 0.055) : mix(vec3(0.36, 0.35, 0.31), vec3(0.09, 0.10, 0.09), step(0.6, h21(vec2(info.y, 3.0))));
		c = mix(c, trim * (0.75 + 0.3 * grime), frame);
		// a sill, and the shadow of the wall above
		float sill = step(abs(f.x), L.z + 0.16) * step(abs(f.y + L.w + 0.15), 0.07) * step(float(which == 5), 0.5);
		c = mix(c, vec3(0.30, 0.29, 0.26), sill);
		flat_glass = max(frame, sill);
		float curtain = which == 5 || which == 4 ? 0.35 * step(0.5, fract(h * 13.0)) * step(L.w * (0.9 - 1.6 * fract(h * 5.0)), f.y)
			: step(0.4, fract(h * 13.0)) * step(L.z * (0.35 + 0.4 * fract(h * 31.0)), abs(f.x));
		vec3 pane = mix(which == 5 ? COLOR.rgb * 0.22 : vec3(0.018, 0.022, 0.026), vec3(0.16, 0.145, 0.12), curtain * 0.7);
		float shade = smoothstep(0.0, 0.22, L.w - f.y);
		c = mix(c, pane * (0.4 + 0.6 * shade), glass);
		rough = mix(rough, 0.07, glass);
		spec = mix(spec, 0.62, glass);
		float share = which == 5 || which == 4 ? 0.34 : 0.45;
		float lit = step(h21(id * 1.7 + info.y), night * share) * glass;
		vec3 lamp = mix(vec3(1.0, 0.62, 0.30), vec3(0.85, 0.92, 1.0), which == 5 || which == 4 ? 0.7 : step(0.88, fract(h * 7.0)));
		emit = lamp * lit * (0.35 + 0.65 * fract(h * 17.0)) * (1.0 - 0.5 * curtain) * (0.7 + 0.3 * f.y / L.w);
	} else if (windows && UV.y > 0.0) {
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
