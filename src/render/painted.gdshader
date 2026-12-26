shader_type spatial;
// Painted metal, signs, lamps, glass: COLOR = linear color, UV2.x = how brightly it shines at night (by day a fifth).
// UV2.y of 1 or more is a shop window: which room is behind it says pane() in src/render/window_rooms.gd.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/drops.gdshaderinc"
#include "res://src/render/bumped.gdshaderinc"
#include "res://src/render/rain_glass.gdshaderinc"
#include "res://src/render/window_rooms.gdshaderinc"

// UV2.y under 0 is something that does more than being painted: -1 a beacon that blinks, -2 a lamp that says itself how bright it is (COLOR),
// -3 a fan under its grille, -4 fins and louvers, -5 grease, -6 the vanes of a turbine vent, -7 a skylight with a room under it,
// -8 the iron round a street tree, -9 road signs and reflectors: at night they throw the light of headlamps back to where it came from.
// UV2.y between 0 and 0.5 is a shop's sign: UV = m from here to its middle. It hides all at once when the camera is near enough
// for src/view/brand_signs.gd to draw a better one: 0.15 the same with more to it, 0.35 a model.
uniform float night = 0.0;
global uniform vec4 signs_near;        // x and z of the camera, m to the one and the other kind
global uniform float wetness;
global uniform vec4 air;               // wind to x, wind to z, haze, rain
varying vec3 at;
varying vec3 look;
varying vec3 out_of_wall;
varying flat vec2 info;
varying vec3 wp;

void vertex() {
	at = VERTEX;
	look = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	out_of_wall = NORMAL;
	info = UV2;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (UV2.y > 0.05 && UV2.y < 0.5 && distance(wp.xz + UV, signs_near.xy) < (UV2.y > 0.25 ? signs_near.w : signs_near.z)) {
		VERTEX = vec3(0.0);            // all of it in one point: nothing to draw
	}
}

void fragment() {
	float d = length(VERTEX);
	if (info.y > 0.5) {
		// UV = m from the middle of the room and over its floor, COLOR = how wide, tall it is / 32, 8 (pane() in window_rooms.gd).
		float what = info.y - 1.0;
		float turned = floor(what / 1024.0);
		float shades = floor((what - turned * 1024.0) / 128.0);
		int set = int(what - turned * 1024.0 - shades * 128.0 + 0.5);
		vec2 size = COLOR.rg * vec2(32.0, 8.0);
		vec3 n = normalize(out_of_wall);
		vec3 dir = normalize(look);
		vec3 in_dir = vec3(dir.x * n.z - dir.z * n.x, dir.y, max(-dot(dir, n), 0.02));
		// rain on the glass
		vec3 drop = vec3(0.0);
		vec2 on = UV + vec2(fract(info.y * 0.137) * 40.0, 0.0);
		if (wetness > 0.03 && d < 14.0) {
			drop = rain_on_glass(on, wetness, air.w, TIME, d) * vec3(1.0, 1.0, fade(d, 7.0, 14.0) * open_sky(wp + n * 1.3, CAMERA_POSITION_WORLD, air.xy));
			in_dir = normalize(in_dir + vec3(-drop.xy * 1.1, 0.0) * drop.z);
			in_dir.z = max(in_dir.z, 0.02);
		}
		vec4 seen = look_in(set, shades, turned > 0.5, vec2(UV.x + size.x * 0.5, UV.y), in_dir, size, max(fwidth(UV.x) + fwidth(UV.y), 0.002) * 0.6, length(VERTEX));
		float lit = info.x > 0.5 ? mix(0.22, 1.25, night) : mix(0.10, 0.02, night);
		ALBEDO = vec3(0.012, 0.015, 0.018);
		ROUGHNESS = 0.06;
		SPECULAR = 0.6;
		EMISSION = seen.rgb * mix(vec3(0.9, 0.95, 1.0), vec3(1.0, 0.82, 0.60), night) * lit * (1.0 - 0.35 * seen.a * (1.0 - night)) * (1.0 - 0.7 * pow(1.0 - in_dir.z, 4.0)) * (1.0 - 0.45 * dot(drop.xy, drop.xy) * drop.z);
		NORMAL = bumped(NORMAL, drop.xy * 0.7 * drop.z, VERTEX, on, 1.0);
	} else if (info.y < -0.5) {
		int what = int(round(-info.y));
		float px = max(max(fwidth(UV.x), fwidth(UV.y)), 0.0005);
		vec3 c = COLOR.rgb;
		float gone = fade(d, 25.0, 70.0);
		ROUGHNESS = 0.5;
		SPECULAR = 0.4;
		if (what == 1) {                  // 30 a minute, all of a tower's at once
			float t = fract(TIME * 0.5);
			EMISSION = c * info.x * mix(0.35, 1.0, night) * smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.42, 0.62, t));
			ALBEDO = c * 0.3;
		} else if (what == 2) {
			ALBEDO = vec3(0.30, 0.30, 0.28);
			EMISSION = c * info.x;
			ROUGHNESS = 0.25;
		} else if (what == 3) {
			float r = length(UV);
			float full = 0.40;
			float turns = TIME * 9.0;
			float blade = smoothstep(0.35, 0.5, abs(fract((atan(UV.y, UV.x) + turns) * 0.6366) - 0.5) * 2.0);
			c = mix(vec3(0.012), vec3(0.11), blade * 0.55 * step(r, full * 0.92) * step(0.07, r));
			c = mix(c, vec3(0.05), 1.0 - step(0.07, r));
			float ring = 1.0 - smoothstep(0.003, 0.003 + px, abs(fract(r / 0.045) - 0.5) * 0.045);
			c = mix(c, vec3(0.20), ring * 0.8 * gone * step(r, full));
			ALBEDO = c;
		} else if (what == 4) {
			float f = abs(fract(UV.y / 0.045) - 0.5) * 2.0;
			ALBEDO = c * mix(0.8, 0.35 + 0.9 * f, gone) * (0.8 + 0.4 * vnoise(UV * 2.0 + at.xz));
		} else if (what == 5) {           // round, ragged, shiny when wet
			float r = length(UV) + (vnoise(UV * 3.0 + 3.0) - 0.5) * 0.6;
			if (r > 0.8 + 0.12 * vnoise(UV * 14.0)) {
				discard;
			}
			ALBEDO = c;
			ROUGHNESS = 0.25;
		} else if (what == 6) {
			float a = atan(out_of_wall.x, out_of_wall.z) + TIME * (0.6 + 0.35 * length(air.xy));
			ALBEDO = c * (0.35 + 0.8 * abs(fract(a * 3.183) - 0.5) * 2.0);
			ROUGHNESS = 0.35;
			SPECULAR = 0.6;
		} else if (what == 8) {           // two halves of cast iron with slots, and earth in the middle
			float r = length(UV);
			float square = max(abs(UV.x), abs(UV.y));
			float a = atan(UV.y, UV.x);
			float slot = smoothstep(0.30, 0.42, abs(fract(square / 0.075) - 0.5) * 1.0) * step(0.18, abs(fract(a * 1.2732 + 0.5) - 0.5) * 2.0);
			slot *= step(0.30, r) * step(square, 0.57);
			float split = 1.0 - smoothstep(0.006, 0.006 + px, abs(UV.x));
			float rust = vnoise(at.xz * 6.0) * 0.6 + vnoise(at.xz * 23.0) * 0.4;
			c = mix(c, vec3(0.105, 0.045, 0.018), smoothstep(0.45, 0.8, rust) * 0.75) * (0.75 + 0.5 * rust);
			c *= 1.0 + 0.5 * (1.0 - smoothstep(0.012, 0.012 + px, abs(square - 0.62)));
			vec3 earth = vec3(0.045, 0.031, 0.020) * (0.6 + 0.9 * vnoise(at.xz * 31.0));
			earth = mix(earth, vec3(0.16, 0.085, 0.022), smoothstep(0.72, 0.8, vnoise(at.xz * 17.0 + 9.0)));      // last year's leaves
			c = mix(c, vec3(0.010), max(slot, split) * gone);
			c = mix(c, earth, 1.0 - smoothstep(0.24, 0.24 + px, r));
			ALBEDO = abs(out_of_wall.y) > 0.5 ? c : COLOR.rgb * 0.8;
			ROUGHNESS = mix(0.95, 0.5, wetness);
			SPECULAR = mix(0.06, 0.3, wetness);
		} else if (what == 9) {
			float dirt = vnoise(at.xz * 1.7 + at.y * 2.3);
			ALBEDO = c * (0.85 + 0.25 * dirt);
			ROUGHNESS = 0.4;
			float to_eye = max(dot(NORMAL, VIEW), 0.0);
			EMISSION = c * info.x * night * smoothstep(0.35, 0.95, to_eye) * smoothstep(1.5, 12.0, d) * (1.0 - smoothstep(90.0, 330.0, d));
		} else {                          // milky with age, bright from below while somebody is in there
			ALBEDO = vec3(0.42, 0.44, 0.43) * (0.75 + 0.4 * vnoise(at.xz * 3.0));
			ROUGHNESS = 0.2;
			SPECULAR = 0.55;
			EMISSION = c * info.x * night * (0.7 + 0.3 * vnoise(UV * 2.0));
		}
	} else {
		float shine = info.x;
		float dirt = vnoise(at.xz * 1.7 + at.y * 2.3) * 0.6 + vnoise(vec2(at.x + at.z, at.y * 0.4) * 5.0) * 0.4;
		ALBEDO = COLOR.rgb * (shine > 0.05 ? 1.0 : 0.82 + 0.4 * dirt * fade(d, 20.0, 90.0));
		ROUGHNESS = shine > 0.05 ? 0.25 : mix(0.55, 0.3, wetness * dirt);
		SPECULAR = 0.4;
		EMISSION = COLOR.rgb * shine * mix(0.18, 1.0, night);
		if (wetness > 0.03 && d < 40.0) {
			// Paint and metal take no water: it stands on top in beads and runs down the sides.
			vec3 n = normalize(out_of_wall);
			float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
			float open = open_sky(wp, CAMERA_POSITION_WORLD, air.xy) * wetness * step(-0.3, up);
			vec2 on = abs(up) > 0.7 ? at.xz : vec2(abs(n.x) > abs(n.z) ? at.z : at.x, at.y);
			vec3 b = d < 7.0 ? bead(on, 0.022, 0.55 * wetness, 1.0) : vec3(0.0);
			if (d < 7.0 && abs(up) <= 0.7) {
				b = over(b, runner(on, 0.05, TIME, air.w * 0.8, 3.0));
			}
			b.z *= open * fade(d, 3.5, 7.0);
			ROUGHNESS = mix(mix(ROUGHNESS, 0.28, open * 0.8 * fade(d, 20.0, 40.0)), 0.06, b.z);
			ALBEDO *= 1.0 - 0.16 * open;
			NORMAL = bumped(NORMAL, clamp(b.xy, -1.0, 1.0) * 0.6 * b.z, VERTEX, on, 1.0);
		}
	}
}
