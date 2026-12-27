shader_type spatial;
render_mode cull_disabled;
// Grass, ferns, brambles and stones near the eye (src/view/undergrowth.gd). UV = (how far it gives, 0 at the root .. 1 at the tip),
// UV2 = (1 for what dries out where the ground under it does, 1 for stone). No pictures and nothing cut out: every blade is a triangle.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"

global uniform float wetness;
global uniform vec4 air;               // wind to x, wind to z, haze, rain
uniform float reach = 70.0;            // m from the eye where the last of it is gone
uniform vec4 feet[8];                  // local: who or what walks through it, w = how wide (0 = nobody)
varying vec3 wp;
varying float own;

float tiled(vec2 p, float per) {       // the same dry patches as in ground.gdshader
	vec2 q = mod(p / 128.0, 1.0) * per;
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(mod(i + vec2(1.0, 0.0), per)), f.x), mix(h21(mod(i + vec2(0.0, 1.0), per)), h21(mod(i + vec2(1.0, 1.0), per)), f.x), f.y);
}

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	own = h21(mod(floor(at.xz * 4.0), 512.0));
	// It sinks into the ground far off, one after the other, so nothing pops up.
	float away = length(at - CAMERA_POSITION_WORLD) / reach;
	float there = 1.0 - smoothstep(0.72 + 0.16 * own, 0.86 + 0.14 * own, away);
	VERTEX *= vec3(0.4 + 0.6 * there, there, 0.4 + 0.6 * there);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float give = UV.x * there;
	if (give > 0.0) {
		float wind = length(air.xy);
		vec2 q = mod(wp.xz, 512.0);
		// Gusts run over a field in waves.
		float gust = vnoise(q * 0.09 - air.xy * TIME * 0.05);
		vec2 push = air.xy * (0.012 + 0.030 * gust) + vec2(sin(TIME * 2.3 + q.x * 1.7 + q.y), cos(TIME * 1.9 + q.y * 1.9)) * (0.010 + 0.0035 * wind);
		float down = dot(push, push) * 0.6;
		for (int k = 0; k < 8; k++) {
			if (feet[k].w > 0.0) {
				vec2 to = wp.xz - feet[k].xz;
				float near = 1.0 - smoothstep(0.25, 1.0, length(to) / feet[k].w);
				near *= step(abs(wp.y - feet[k].y - 0.5), 1.6);
				push += normalize(to + vec2(0.001)) * near * 0.40;
				down += near * 0.55;
			}
		}
		wp.xz += push * give;
		wp.y -= down * give * 0.6;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	}
}

void fragment() {
	float big = tiled(wp.xz, 11.0) * 0.6 + tiled(wp.xz, 29.0) * 0.4;
	vec3 c = COLOR.rgb;
	float dry = UV2.x * smoothstep(0.42, 0.75, big + (own - 0.5) * 0.25);
	c = mix(c, dot(c, vec3(0.35, 0.55, 0.1)) * vec3(1.32, 1.08, 0.62), dry * 0.7);
	c *= mix(1.0, 1.55, own) * mix(0.9, 1.3, big);
	if (UV2.y > 0.5) {
		c *= 0.7 + 0.6 * vnoise(wp.xz * 21.0 + wp.y * 17.0);
		vec3 up = (INV_VIEW_MATRIX * vec4(FRONT_FACING ? NORMAL : -NORMAL, 0.0)).xyz;
		c = mix(c, vec3(0.055, 0.075, 0.028), smoothstep(0.55, 0.75, up.y * 0.5 + 0.5 * vnoise(wp.xz * 6.0)) * 0.55);
	}
	// Between the blades it is dark.
	float deep = mix(0.6, 1.0, smoothstep(0.0, 0.5, UV.y));
	c *= deep;
	float white = snowed(wp, 1.0) * smoothstep(0.1, 0.8, UV.y);
	ALBEDO = mix(c * (1.0 - 0.25 * wetness), SNOW, white * 0.85);
	ROUGHNESS = mix(0.95, 0.5, wetness);
	SPECULAR = mix(0.12, 0.3, wetness);
	AO = deep;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;              // the engine turned it round
	}
	if (UV2.y < 0.5) {
		BACKLIGHT = c * 0.7;
	}
}
