shader_type spatial;
// Every building shell in one material. UV = (m along the wall, m up), UV2 = (style, +0.5 with windows; seed).
// Styles: 0 siding, 1 brick, 2 concrete, 3 sheet metal, 4 logs, 5 shop front, 6 roof. COLOR = linear tint.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"
#include "res://src/render/materials.gdshaderinc"
#include "res://src/render/drops.gdshaderinc"
#include "res://src/render/rain_glass.gdshaderinc"

global uniform float wetness;
global uniform vec4 air;               // wind to x, wind to z, haze, rain
varying vec3 wp;
varying flat vec3 way;

// [m between windows, floor height, half width, half height], in the order of data/building_styles.json `_windows`
const vec4 LAYOUTS[8] = {vec4(2.7, 3.0, 0.52, 0.68), vec4(2.4, 3.4, 0.5, 0.9), vec4(4.0, 4.0, 1.55, 1.2), vec4(2.6, 3.5, 0.85, 0.95),
	vec4(3.2, 3.6, 1.56, 0.8), vec4(1.6, 3.8, 0.76, 1.72), vec4(3.2, 3.1, 0.95, 0.72), vec4(3.0, 3.6, 0.62, 1.05)};
uniform float night = 0.0;             // 0 day .. 1 night: how many windows are lit
uniform float hour = 20.0;             // of the day
varying flat vec2 info;
varying flat float code;

void vertex() {
	info = UV2;
	code = COLOR.a;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Is somebody in behind this window with the light on? 0 .. 1 in x; y: how white the light is; z: 1 = just a television.
// Homes come on one by one from dusk, move from room to room and go dark between nine and one. Offices empty out by floors, the
// cleaners light up one floor after the other, and a few floors never go dark.
vec3 behind(vec2 id, float seed, bool office) {
	float t = hour < 12.0 ? hour + 24.0 : hour;                  // 12 noon .. 36 noon
	float a = h21(id * 1.7 + seed);
	float b = h21(id * 2.3 + seed + 40.0);
	if (office) {
		float f = h21(vec2(id.y * 3.1, seed));
		float g = h21(vec2(id.y * 5.7, seed + 9.0));
		float late = step(t, 17.5 + 4.5 * a * a) * step(0.25, b);
		float cleaners = step(18.8 + 5.5 * f, t) * step(t, 19.7 + 5.5 * f) * step(0.12, b);
		float always = step(0.90, g) * step(0.35, b);
		float early = step(30.3 + 1.7 * a, t) * step(0.25, b);
		return vec3(max(max(late, cleaners), max(max(always, early), step(0.985, a))), 0.75, 0.0);
	}
	float on = step(16.5 + 3.5 * a, t) * step(t, b > 0.95 ? 28.5 : 21.0 + 4.0 * fract(b * 7.0)) * step(fract(a * 17.0), 0.66);
	float room = h21(id + vec2(floor(t * 1.3 + a * 9.0), seed));      // the light goes where they go
	on *= step(0.22, room);
	float early = step(29.3 + 2.2 * b, t) * step(t, 31.0 + 2.2 * b) * step(fract(a * 23.0), 0.42);
	return vec3(max(on, early), step(0.90, fract(b * 13.0)), on * step(0.88, fract(b * 29.0)));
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
		// A wall without windows shows what has been done to it: stretches laid anew, others painted over, soot from the top down.
		if (!windows && code < 0.9) {
			vec2 q = p + vec2(vnoise(p * 0.9), vnoise(p * 0.9 + 9.0)) * 0.5;
			vec2 bay = floor(q / vec2(6.5, 3.4));
			vec2 in_bay = abs(fract(q / vec2(6.5, 3.4)) - 0.5) * 2.0;
			float mended = step(h21(bay + info.y), 0.16) * step(in_bay.x, 0.75) * step(in_bay.y, 0.7);
			c = mix(c, c * mix(vec3(1.45, 1.35, 1.25), vec3(0.72, 0.76, 0.80), step(0.5, h21(bay + 3.0))), mended * 0.8);
			c *= 0.82 + 0.36 * vnoise(p * vec2(0.13, 0.09) + 7.0);
		}
		// The picture's curve swallows anything darker than this, and a dark wall would be a hole in the night.
		float much = dot(c, vec3(0.3, 0.6, 0.1));
		float least = 0.055 * (0.55 + 0.45 * smoothstep(0.0, 0.10, much));
		c = mix(c, vec3(much), 0.35 * (1.0 - smoothstep(0.03, 0.12, much))) * max(1.0, mix(1.0, least / max(much, 0.004), 0.75));
	}

	float pane_ = 0.0;                    // how much of this is glass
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
		pane_ = glass;
		bool office = which == 5 || which == 4 || which == 3;
		vec3 who = behind(id, info.y, office);
		float lit = who.x * step(0.12 + 0.3 * h, night) * glass;
		vec3 lamp = mix(vec3(1.0, 0.62, 0.30), vec3(0.85, 0.92, 1.0), who.y);
		lamp = mix(lamp, vec3(0.30, 0.45, 0.85) * (0.45 + 0.55 * vnoise(vec2(TIME * 2.3 + h * 90.0, h * 50.0))), who.z);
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
				pane_ = 1.0;
				vec3 who = behind(id, info.y, false);
				float lit = who.x * step(0.12 + 0.3 * h, night);
				emit = mix(mix(vec3(1.0, 0.62, 0.30), vec3(0.85, 0.92, 1.0), who.y), vec3(0.30, 0.45, 0.85) * (0.45 + 0.55 * vnoise(vec2(TIME * 2.3 + h * 90.0, h * 50.0))), who.z) * lit * (0.5 + 0.8 * fract(h * 17.0)) * (1.0 - 0.5 * curtain);
			}
		} else if (id.y < 0.5) {
			// a door now and then on the ground floor
			vec2 dp = vec2(abs((fract(UV.x / pitch.x) - 0.5) * pitch.x), UV.y);
			c = mix(c, vec3(0.10, 0.075, 0.055) + 0.05 * h21(id + 5.0), step(dp.x, 0.5) * step(dp.y, 2.1));
		}
	}
	if (!windows && code > 0.92 && code < 0.985) {
		// A parapet: a metal cap in lengths of 3 m, stains where it drips; inside, the roof's strip runs up to a bar.
		float px = max(fwidth(UV.x), 0.003);
		float cap = smoothstep(0.80 - px, 0.80, UV.y);
		float drip = smoothstep(0.55, 0.85, vnoise(vec2(UV.x * 4.0 + info.y, 1.0))) * smoothstep(0.2, 0.8, UV.y);
		c *= 1.0 - 0.45 * drip;
		if (code < 0.955) {
			c = mix(c, vec3(0.045), 1.0 - smoothstep(0.30, 0.30 + px, UV.y + 0.02 * vnoise(p * 3.0)));
			c = mix(c, vec3(0.30), step(abs(UV.y - 0.31), 0.018) * fade(d, 20.0, 60.0));
		}
		float pick = h21(vec2(info.y, 5.0));
		vec3 metal = pick < 0.45 ? vec3(0.27, 0.28, 0.28) : (pick < 0.75 ? vec3(0.055, 0.045, 0.036) : vec3(0.40, 0.39, 0.36));
		metal *= 0.85 + 0.3 * vnoise(p * vec2(1.2, 6.0));
		float joint = (1.0 - smoothstep(0.006, 0.006 + px, abs(fract(UV.x / 3.0) - 0.5) * 3.0)) * fade(d, 20.0, 80.0);
		c = mix(c, metal * (1.0 - 0.6 * joint), cap);
		c *= 1.0 - 0.5 * step(abs(UV.y - 0.785), 0.015) * fade(d, 15.0, 60.0);
		rough = mix(rough, 0.42, cap);
		spec = mix(spec, 0.5, cap);
		flat_glass = max(flat_glass, cap);
	}
	// Rain on the wall: most on the side the wind blows at, and splashed up from the ground. Brick, wood and concrete drink it and
	// go dark, sheet metal and trim let it run.
	vec2 run_slope = vec2(0.0);
	if (wetness > 0.03 && style < 5.5) {
		float wind = length(air.xy);
		float hit = 0.42 + 0.5 * smoothstep(-0.2, 0.7, -dot(way.xz, air.xy) / max(wind, 0.5)) * smoothstep(1.0, 7.0, wind);
		float foot = 1.0 - smoothstep(0.15, 0.75, UV.y + (vnoise(vec2(UV.x * 5.0, 3.0)) - 0.5) * 0.5);
		vec2 water = running(p, TIME, air.w * fade(d, 10.0, 30.0));
		float open = open_sky(wp + way * 1.3, CAMERA_POSITION_WORLD, air.xy);
		float wet = wetness * max(smoothstep(0.75 - hit, 1.15 - hit, water.x + 0.25 * wetness), foot) * mix(0.25, 1.0, open);
		float hard = max(flat_glass, float(style > 2.5 && style < 3.5));
		c *= 1.0 - wet * mix(0.40, 0.10, hard) * (1.0 - pane_);
		rough = mix(rough, mix(0.58, 0.24, hard), wet * (1.0 - pane_));
		spec = mix(spec, 0.40, wet * (1.0 - pane_));
		float bead_ = water.y * hit * open * (1.0 - pane_);
		rough = mix(rough, 0.12, bead_);
		run_slope = vec2(0.0, 0.35) * bead_;
	}
	// rain on the glass
	if (pane_ > 0.01 && wetness > 0.03 && d < 60.0) {
		vec3 o = vec3(0.0);
		if (d < 12.0) {
			o = rain_on_glass(UV * 0.8, wetness, air.w, TIME, d * 0.8 + 1.0) * vec3(1.0, 1.0, fade(d, 6.0, 12.0));
		}
		// From across the street it is only a pane that swims.
		float swim = vnoise(vec2(UV.x * 31.0, UV.y * 3.0 + TIME * 0.35 * air.w)) - 0.5;
		run_slope = mix(vec2(swim * 0.16, 0.0) * wetness * fade(d, 30.0, 60.0), o.xy * 0.7, o.z) * pane_;
		c = mix(c, c * 0.6 + vec3(0.012), o.z * pane_);
		emit *= 1.0 + (0.7 * o.y - 0.35 * dot(o.xy, o.xy)) * o.z + swim * 0.30 * wetness;
	}
	float white = snowed(wp, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y) * (1.0 - step(0.001, emit.r));
	c = mix(c, snow_at(wp, d), white);
	ALBEDO = c;
	ROUGHNESS = mix(rough, 0.85, white);
	SPECULAR = spec;
	AO = mix(m.ao, 1.0, flat_glass);
	NORMAL = bumped(NORMAL, m.bump * (1.0 - flat_glass) + run_slope * (1.0 - white), VERTEX, UV, 1.0);
	// At night the whole city shines back from the clouds, warm and from everywhere: red brick has nothing blue to show the sky.
	float gray = dot(c, vec3(0.3, 0.6, 0.1));
	EMISSION = emit + (mix(c, vec3(gray), 0.35) + 0.012) * vec3(0.52, 0.42, 0.36) * night * (1.0 - flat_glass) * (0.75 + 0.25 * exp(-max(UV.y, 0.0) * 0.12));
}
