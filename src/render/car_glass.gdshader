shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Car windows: darker and shinier the flatter you look along them, wet on the outside. UV2.x = which pane, UV = where in
// it: a windshield cracks and stays, the others are whole or crumbs.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/dents.gdshaderinc"
#include "res://src/render/drops.gdshaderinc"
#include "res://src/render/bumped.gdshaderinc"
#include "res://src/render/rain_glass.gdshaderinc"
global uniform float wetness;
global uniform vec4 air;                // wind to x, wind to z, haze, rain
uniform float tint = 0.5;
uniform int panes = 0;                  // 2 bits each: whole, cracked, gone
uniform vec2 wipe = vec2(-1.0, 1.0);    // the wipers: how far round (0 .. TAU, down again at TAU; less than 0: parked), s a round takes
uniform bool wipers = false;            // a car: shop windows are made of this too, and have none
uniform vec3 rush = vec3(-1.0, 0.0, 0.0);        // s the drops have run down, s they were blown along, how much the wind has the say (x < 0: a pane that stands still)
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
const vec2 SCREEN = vec2(1.34, 0.72);   // m, about, for every windshield
varying vec3 rest;
varying flat float which;
varying vec3 wp;
varying vec3 face;                      // the way the pane looks, on the car

void vertex() {
	rest = VERTEX;
	which = UV2.x;
	face = NORMAL;
	if (dented) {
		dent(VERTEX, NORMAL);
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Cracks run out from where it was hit, with a few rings across. thin: half a line, m: a hair from the seat, about a pixel
// from the street.
float web(vec2 p, float seed, float thin) {
	float r = length(p) + 0.0001;
	float a = atan(p.y, p.x) / 6.2832 + 0.5;
	float n = 17.0;
	float bend = (vnoise(vec2(a * 9.0, r * 7.0 + seed)) - 0.5) * 0.5;
	float s = a * n + bend;
	float ray = abs(fract(s) - 0.5) / n * 6.2832 * r;
	float ends = 0.25 + 1.1 * h21(vec2(floor(s), seed));
	float line = smoothstep(thin, thin * 0.35, ray) * step(r, ends);
	float ring = r * 11.0 + (h21(vec2(floor(s), floor(r * 11.0) + seed)) - 0.5) * 0.35;
	line = max(line, smoothstep(thin * 15.0, thin * 5.0, abs(fract(ring) - 0.5)) * step(r, ends * 0.55) * 0.8);
	return max(line, smoothstep(0.06, 0.0, r) * 0.9);
}

// The arm that reaches here: x = how far out along it (m), y = how far round it is (0 .. 1 of its swing).
vec2 arm(vec2 p, float at) {
	vec2 d = p - vec2(at * SCREEN.x, -0.045);
	return vec2(length(d), (atan(d.y, d.x) - 0.09) / 1.72);
}

void fragment() {
	int how = panes >> (int(which + 0.5) * 2) & 3;
	if (how == 2) {                                      // crumbs left in the frame
		vec2 e = min(UV, 1.0 - UV);
		if (min(e.x, e.y) > 0.035 + 0.075 * vnoise(rest.zy * 23.0 + rest.x * 17.0) * step(0.45, vnoise(rest.zy * 4.0 + rest.x * 5.0))) {
			discard;
		}
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	float d = length(VERTEX);
	// Where on the pane: across it and down it, in m, however it leans.
	vec3 n = normalize(face);
	vec2 on = vec2(abs(n.x) > 0.6 ? rest.z : rest.x, rest.y / max(length(n.xz), 0.75));
	float shows = fade(d, 5.0, 14.0) * smoothstep(0.02, 0.1, wetness);
	float open = 0.0;
	if (shows > 0.0 && rush.x < 0.0) {                   // set in a wall: is there rain on either side of it?
		vec3 out_ = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) * 1.3;
		open = max(open_sky(wp + out_, CAMERA_POSITION_WORLD, air.xy), open_sky(wp - out_, CAMERA_POSITION_WORLD, air.xy));
	} else if (shows > 0.0) {
		open = open_sky(wp, CAMERA_POSITION_WORLD, air.xy);
	}
	shows *= open;
	float rain = air.w * open;
	float full = wetness;
	float blade = 0.0;
	if (wipers && int(which + 0.5) == 0 && how == 0) {
		float swing = wipe.x < 0.0 ? 0.0 : 0.5 - 0.5 * cos(wipe.x);
		for (int i = 0; i < 2; i++) {
			vec2 a = arm(UV * SCREEN, i == 0 ? 0.17 : 0.55);
			float reach = step(0.10, a.x) * step(a.x, 0.60);
			float off = abs(a.y - swing) * 1.72 * a.x;
			blade = max(blade, reach * (1.0 - smoothstep(0.005, 0.005 + max(d * 0.0012, 0.002), off)));
			if (wipe.x >= 0.0 && a.y > 0.0 && a.y < 1.0) {
				// Wiped when it last came by, and the rain has had since then.
				float up = acos(1.0 - 2.0 * a.y);
				float last = wipe.x > 6.2832 - up ? 6.2832 - up : (wipe.x > up ? up : -up);
				float dry = 1.0 - smoothstep(0.0, 5.5, wipe.x - last);
				full *= 1.0 - reach * dry * 0.97;      // they come back one by one
			}
		}
	}
	ALBEDO = vec3(0.012, 0.016, 0.016);
	ROUGHNESS = 0.05;
	SPECULAR = 0.7;
	ALPHA = clamp(FRONT_FACING ? tint + rim * 0.5 : tint * 0.3 + rim * 0.12, 0.0, 0.95);
	if (!FRONT_FACING) {
		SPECULAR = 0.06;                                 // from the seat it mirrors the dark cabin, not the sky: that laid a gray veil over the street
	}
	if (shows > 0.0) {
		vec3 o = vec3(0.0);
		if (rush.z < 0.98) {
			o = rain_on_glass(on, full, rain * full / max(wetness, 0.01), rush.x < 0.0 ? TIME : rush.x, d);
		}
		if (rush.z > 0.02) {                             // at speed the wind takes them: up the windshield, back along the sides
			bool side = abs(n.x) > 0.6;
			vec2 q = side ? vec2(on.y + 0.22 * on.x, -on.x) : vec2(on.x, -on.y);
			float go = rush.z * full * (side || n.z < 0.0 ? 0.9 : 0.0);
			vec3 b = over(runner(q, 0.030, rush.y, go, 5.0), runner(q + 2.7, 0.047, rush.y * 1.3, go, 8.0));
			b = over(b, bead(on + 3.7, 0.016, 0.30 * full * rush.z, 2.0));
			o = over(vec3(o.xy, o.z * step(h21(floor(on / 0.034)), 1.0 - rush.z * 0.8)), side ? vec3(-b.y, b.x, b.z) : vec3(b.x, -b.y, b.z));
		}
		float drop = o.z * shows;
		if (drop > 0.0) {
			// Each one is a little lens: the street in it stands on its head, dark round the rim.
			vec3 leaned = bumped(NORMAL, clamp(o.xy, -1.0, 1.0) * 0.75, VERTEX, on, 1.0);
			vec2 off = leaned.xy - NORMAL.xy;
			vec3 seen = textureLod(screen, clamp(SCREEN_UV - off * 0.24, vec2(0.003), vec2(0.997)), 0.0).rgb;
			float edge = smoothstep(0.55, 1.0, length(o.xy));
			EMISSION = seen * mix(1.20, 0.62, smoothstep(-0.5, 0.8, o.y)) * (1.0 - 0.6 * edge) * drop;       // the sky is at its foot
			ALBEDO *= 1.0 - drop;
			ALPHA = mix(ALPHA, 1.0, drop * (0.94 - 0.25 * edge));
			SPECULAR = mix(SPECULAR, FRONT_FACING ? 0.3 : 0.05, drop);
			NORMAL = normalize(mix(NORMAL, leaned, drop * 0.8));
		}
	}
	ALBEDO = mix(ALBEDO, vec3(0.008), blade);
	EMISSION *= 1.0 - blade;
	ALPHA = max(ALPHA, blade);
	ROUGHNESS = mix(ROUGHNESS, 0.8, blade);
	if (how == 1) {
		vec3 p = rest + part_at;
		float line = 0.0;
		float thin = clamp(d * 0.0012, 0.0009, 0.0035);
		for (int i = 0; i < hole_count; i++) {
			line = max(line, web((p.xy - holes[i].xy) * vec2(1.0, 1.35), float(i) * 3.7, thin));
		}
		if (hole_count == 0) {
			line = max(web(p.xy - vec2(-0.28, 0.72), 2.0, thin), web((p.xy - vec2(0.36, 0.62)) * 1.15, 9.0, thin));
		}
		for (int i = 0; i < hole_count; i++) {
			if (length((p.xy - holes[i].xy) * vec2(1.0, 1.35)) < 0.007) {
				discard;
			}
		}
		line *= fade(d, 14.0, 45.0) * 0.8 + 0.2;
		float haze = 0.10 + 0.12 * vnoise(p.xy * 5.0);
		ALBEDO = mix(ALBEDO, vec3(0.55, 0.60, 0.60), max(line, haze));
		ALPHA = clamp(max(ALPHA + haze * 0.5, line * 0.9), 0.0, 0.97);
		ROUGHNESS = mix(0.05, 0.4, line);
	}
}
