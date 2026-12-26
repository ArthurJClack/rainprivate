// The sea: waves, its color by depth, foam where it breaks, what lies under it and what stands over it.
// Numbers from src/view/sea_view.gd, which has them from src/world/sea.gd. docs/systems/water.md
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/waves.gdshaderinc"

global uniform vec4 air;               // wind to x, wind to z, haze, rain
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depths : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 murk : source_color = vec3(0.045, 0.115, 0.105);      // what the water itself scatters back
uniform vec3 takes = vec3(0.62, 0.24, 0.20);                       // of the light, per m
uniform float mirror = 1.0;            // 0: only the sky is reflected
uniform vec4 wakes[12];                // x, z, m wide, how strong
#ifdef BOATS
uniform int dry = 0;                   // boats near by: there is no sea in them. See hulls() in sea_view.gd
uniform vec4 dry_in[24];
uniform vec4 dry_size[8];
uniform vec4 dry_rail[8];
#endif
varying vec3 wp;
varying float flat_;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = distance(p, CAMERA_POSITION_WORLD);
	flat_ = open_sea(p.xz);
	p.y = level + waves(p.xz, max(d * 0.09, 0.5)).x * flat_ * (1.0 - smoothstep(500.0, 900.0, d));
	wp = p;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

vec3 view_at(vec2 uv, mat4 inv) {
	float z = texture(depths, uv).r;
	vec4 v = inv * vec4(vec3(uv, z) * 2.0 - 1.0, 1.0);
	return v.xyz / v.w;
}

float ripples(vec2 p) {
	float t = mod(TIME, 512.0);
	return vnoise(p * 1.9 + t * vec2(0.42, 0.31)) + vnoise(p * 1.7 - t * vec2(0.29, 0.38)) + 0.5 * vnoise(p * 5.1 + t * vec2(-0.7, 0.9));
}

// Rings where drops land.
vec2 rings(vec2 p, float much) {
	vec2 o = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 q = p * (k == 0 ? 1.7 : 2.6) + float(k) * 7.3;
		vec2 id = floor(q);
		float h = h21(id);
		float t = TIME * 1.5 + h * 9.0;
		vec2 c = vec2(h21(id + floor(t)), h21(id + floor(t) + 31.0)) * 0.6 + 0.2;
		vec2 to = fract(q) - c;
		float r = length(to);
		float age = fract(t);
		float ring = (r - age * 0.38) * 24.0;
		o += to / max(r, 0.01) * sin(clamp(ring, -3.14, 3.14)) * (1.0 - age) * step(h21(id + floor(t) + 3.0), much);
	}
	return o;
}

float froth(vec2 p) {
	float t = mod(TIME, 512.0);
	float a = vnoise(p * 1.3 + vec2(t * 0.10, 0.0)) * 0.6 + vnoise(p * 3.7 - vec2(0.0, t * 0.16)) * 0.4;
	float b = vnoise(p * 9.0 + t * 0.2);
	return smoothstep(0.28, 0.72, a * 0.75 + b * 0.35);
}

#ifdef BOATS
// The same lines as plan() and rail() and rake() in src/vehicles/boat/boat.gd.
bool aboard(vec3 p) {
	for (int i = 0; i < dry; i++) {
		vec4 q = vec4(p, 1.0);
		vec3 a = vec3(dot(dry_in[i * 3], q), dot(dry_in[i * 3 + 1], q), dot(dry_in[i * 3 + 2], q));
		vec4 s = dry_size[i];
		float t = (a.z - s.y) / (s.z - s.y);
		if (t < 0.0 || t > 0.995 || abs(a.x) > abs(s.x)) {
			continue;
		}
		bool blunt = s.x < 0.0;            // one with a ramp for a bow
		float w = blunt ? -s.x : s.x * (1.0 - pow(clamp((0.52 - t) / 0.52, 0.0, 1.0), 2.3) - 0.10 * smoothstep(0.6, 1.0, t));
		float keel = blunt ? s.w * 1.13 * pow(1.0 - min(t / 0.15, 1.0), 1.6) : s.w * 1.6 * pow(1.0 - min(t / 0.3, 1.0), 2.0);
		float top = mix(dry_rail[i].x, dry_rail[i].y, smoothstep(0.0, 0.6, t));
		float h = (a.y - keel) / s.w;       // 1: as high as the waterline
		vec2 g = dry_rail[i].zw;
		float share = h < 0.5 ? g.x * h * 2.0 : (h < 1.0 ? mix(g.x, g.y, h * 2.0 - 1.0) : mix(g.y, 1.0, clamp((a.y - keel - s.w) / max(top - keel - s.w, 0.01), 0.0, 1.0)));
		if (h > 0.0 && a.y < top && abs(a.x) < w * share * 0.98 - 0.015) {
			return true;
		}
	}
	return false;
}
#endif


void fragment() {
#ifdef BOATS
	if (dry > 0 && aboard(wp)) {
		discard;
	}
#endif
	float d = length(VERTEX);
	bool below = !FRONT_FACING;
	vec3 w = waves(wp.xz, max(d * 0.03, 0.4));
	vec2 slope = w.yz * flat_;
	float wind = length(air.xy);
	float near = 1.0 - smoothstep(18.0, 120.0, d);
	float e = 0.06 + d * 0.004;
	float r0 = ripples(wp.xz);
	float fuss = (0.045 + 0.010 * min(wind, 12.0)) * near;
	slope += vec2(ripples(wp.xz + vec2(e, 0.0)) - r0, ripples(wp.xz + vec2(0.0, e)) - r0) / e * fuss * 0.35;
	if (air.w > 0.02 && d < 30.0) {
		slope += rings(wp.xz, air.w) * 0.16 * (1.0 - smoothstep(10.0, 30.0, d));
	}
	float churn = 0.0;
	for (int i = 0; i < 12; i++) {
		vec4 k = wakes[i];
		if (k.w > 0.0) {
			vec2 to = wp.xz - k.xy;
			float r = length(to) / k.z;
			slope += to / max(length(to), 0.05) * cos(r * 14.0 - TIME * 7.0) * exp(-r * 2.2) * k.w * 0.22;
			churn = max(churn, k.w * (1.0 - smoothstep(0.1, 0.75, r)));
		}
	}
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 vn = normalize((VIEW_MATRIX * vec4(below ? -n : n, 0.0)).xyz);
	vec3 to_eye = normalize(-VERTEX);
	float facing = clamp(dot(vn, to_eye), 0.0, 1.0);

	// What lies behind it, bent, as far as the water lets it through.
	vec3 straight = view_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	float deep = max(length(straight) - d, 0.0);
	vec2 bend = vn.xy * 0.05 * clamp(deep, 0.0, 1.5) / (1.0 + d * 0.12);
	vec3 behind = view_at(SCREEN_UV + bend, INV_PROJECTION_MATRIX);
	vec2 uv = length(behind) > d ? SCREEN_UV + bend : SCREEN_UV;
	if (length(behind) > d) {
		deep = max(length(behind) - d, 0.0);
	}
	vec3 seen = texture(screen, uv).rgb;
	vec3 through = exp(-takes * (below ? 0.0 : deep));

	float shine = 0.02 + 0.98 * pow(1.0 - facing, 5.0);
	if (below) {                       // past 49 degrees one sees only the water's own underside
		shine = smoothstep(0.75, 0.6, facing);
	}

	// Foam: where it gets shallow, round what stands in it, and on crests that blow over.
	float bottom = level + w.x * flat_ - ground_at(wp.xz);
	float lace = froth(wp.xz);
	float surge = 0.5 + 0.5 * sin(TIME * 0.7 + vnoise(wp.xz * 0.15) * 9.0);
	float foam = (1.0 - smoothstep(0.02, 0.28 + 0.3 * surge, bottom)) * step(0.5, has_bed) * 0.85;
	foam = max(foam, (1.0 - smoothstep(0.0, 0.35, deep * max(facing, 0.25))) * 0.75);
	foam = max(foam, churn);
	float crest = smoothstep(0.06, 0.32, w.x * flat_ + (r0 - 1.2) * 0.12) * smoothstep(7.0, 14.0, wind);
	foam = max(foam, crest * 0.9);
	foam = below ? 0.0 : foam * mix(lace, 0.5, smoothstep(40.0, 160.0, d));

	// What stands over it: a walk along the reflected ray, on the screen.
	vec3 mirrored = vec3(0.0);
	float got = 0.0;
	if (mirror > 0.5 && !below && d < 400.0) {
		float still_ = mix(0.45, 0.14, smoothstep(8.0, 70.0, d));
		vec3 calmer = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x * still_, 1.0, -slope.y * still_)), 0.0)).xyz);
		vec3 dir = reflect(-to_eye, calmer);
		float s = 0.4 + d * 0.02;
		vec3 at = VERTEX;
		float last = 0.0;
		for (int i = 0; i < 18; i++) {
			vec3 q = VERTEX + dir * s;
			vec4 c = PROJECTION_MATRIX * vec4(q, 1.0);
			vec2 t = c.xy / c.w * 0.5 + 0.5;
			if (c.w <= 0.0) {
				break;
			}
			if (t.x < 0.0 || t.x > 1.0 || t.y < 0.0 || t.y > 1.0) {
				// Off the picture: more of what stands at its edge, a pier overhead or a wall, or else sky.
				t = clamp(t, vec2(0.004), vec2(0.996));
				if (length(view_at(t, INV_PROJECTION_MATRIX)) < 60.0) {
					mirrored = texture(screen, t).rgb;
					got = 1.0;
				}
				break;
			}
			vec3 there = view_at(t, INV_PROJECTION_MATRIX);
			float over = there.z - q.z;
			if (over > 0.0 && over < (s - last) * 2.5 + 1.0) {
				vec3 lo = VERTEX + dir * last;
				vec3 hi = q;
				for (int k = 0; k < 4; k++) {
					vec3 m = (lo + hi) * 0.5;
					vec4 mc = PROJECTION_MATRIX * vec4(m, 1.0);
					vec2 mt = mc.xy / mc.w * 0.5 + 0.5;
					if (view_at(mt, INV_PROJECTION_MATRIX).z > m.z) { hi = m; t = mt; } else { lo = m; }
				}
				if (length(view_at(t, INV_PROJECTION_MATRIX)) < 900.0) {
					mirrored = texture(screen, t).rgb;
					got = 1.0 - smoothstep(250.0, 400.0, d);
				}
				break;
			}
			last = s;
			s *= 1.42;
		}
	}

	NORMAL = below ? -vn : vn;
	vec3 clear_ = seen * through * (1.0 - shine) * (1.0 - foam);
	float body = (1.0 - dot(through, vec3(0.333))) * (1.0 - shine);
	ALBEDO = mix(murk * (below ? 1.0 : body) * (1.0 + 1.2 * max(w.x * flat_, 0.0)), vec3(0.62, 0.66, 0.65), foam);
	EMISSION = clear_ + mirrored * got * shine * (1.0 - foam);
	SPECULAR = below ? 0.0 : 0.5 * (1.0 - got) * (1.0 - foam);
	ROUGHNESS = mix(mix(0.07, 0.24, smoothstep(30.0, 600.0, d)) + 0.006 * wind, 0.9, foam);
}
