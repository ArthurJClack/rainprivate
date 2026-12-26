shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Rain and snow: a box of drops that wraps round the camera, and every fourth in one three times as wide, for depth. COLOR = where
// in the box each one starts, and its number (a: 0 .. 1). `roofs` holds how high the ground or the roof is over every square meter,
// so nothing falls indoors. At night one sees them where a lamp or a headlight shines through them.

const vec3 BOX = vec3(32.0, 16.0, 32.0);
const int LAMPS = 12;                  // MIRRORED in lamp_mirror.gdshaderinc: src/view/materials.gd gives us the same lists
uniform vec4 lamps[LAMPS];
uniform vec3 lamp_colors[LAMPS];
uniform int lamps_lit = 0;
uniform vec4 movers[LAMPS];
uniform vec3 mover_colors[LAMPS];
uniform int movers_lit = 0;
uniform sampler2D roofs : filter_nearest, repeat_enable;
uniform vec3 eye;                      // the camera, local
uniform vec3 fallen;                   // how far they have come, wrapped at three times BOX, which fits both boxes
uniform vec3 speed = vec3(0.0, -9.0, 0.0);
uniform float amount = 0.0;            // share of them that is there
uniform float snow = 0.0;              // 1: flakes
uniform vec3 tone = vec3(0.6);
uniform mat4 car_inv;                  // the car we sit in: nothing falls inside it
uniform vec3 car_half = vec3(0.0);
varying float strength;
varying vec3 lit;

void vertex() {
	float n = COLOR.a;
	bool far = snow < 0.5 && fract(COLOR.r * 57.3 + COLOR.b * 13.7) < 0.25;
	vec3 box = far ? BOX * 3.0 : BOX;
	vec3 p = mod(COLOR.rgb * box + fallen - eye, box) - box * 0.5 + eye;
	if (snow > 0.5) {
		p.xz += vec2(sin(TIME * 1.3 + n * 90.0), cos(TIME * 1.1 + n * 70.0)) * 0.25;
	}
	vec3 to = p - eye;
	float d = length(to);
	float roof = max(abs(to.x), abs(to.z)) < 15.5 ? texelFetch(roofs, ivec2(mod(floor(p.xz), 32.0)), 0).r : -1000.0;
	bool out_ = n > amount || p.y < roof || d < 0.35 || (far && d < 11.0);
	if (car_half.x > 0.0) {
		vec3 q = abs((car_inv * vec4(p, 1.0)).xyz);
		out_ = out_ || all(lessThan(q, car_half));
	}
	// Big drops and small ones: the big ones are faster streaks, seen better.
	float big = 0.55 + 0.9 * fract(COLOR.g * 91.7) * fract(COLOR.g * 91.7);
	vec3 along = snow > 0.5 ? vec3(0.0, 0.026, 0.0) : speed * 0.040 * (0.6 + 0.5 * big) * (far ? 1.8 : 1.0);
	vec3 side = snow > 0.5 ? normalize(cross(to, vec3(0.0, 1.0, 0.0))) * 0.026 : normalize(cross(to, speed)) * (0.0032 + d * 0.0010) * big;
	VERTEX = p + side * (UV.x * 2.0 - 1.0) + along * (UV.y * 2.0 - 1.0) * 0.5 * (snow > 0.5 ? 2.0 : 1.0);
	strength = smoothstep(0.35, 1.5, d) * (far ? smoothstep(11.0, 15.0, d) * (1.0 - smoothstep(30.0, 45.0, d)) * 0.45 : 1.0 - smoothstep(10.0, 15.5, d));
	strength *= snow > 0.5 ? 1.0 : 0.45 + 0.55 * big;
	lit = vec3(0.0);
	if (!out_) {
		for (int i = 0; i < lamps_lit; i++) {      // a street lamp: a cone below it
			vec3 l = p - lamps[i].xyz;
			float r = length(l);
			lit += lamp_colors[i] * lamps[i].w * smoothstep(0.30, 0.75, -l.y / max(r, 0.1)) / (1.0 + 0.05 * r * r);
		}
		for (int i = 0; i < movers_lit; i++) {     // headlights and signals: a glow round them
			vec3 l = p - movers[i].xyz;
			lit += mover_colors[i] * movers[i].w * 0.8 / (1.0 + 0.9 * dot(l, l));
		}
	}
	if (out_) {
		VERTEX = vec3(0.0, -9999.0, 0.0);
	}
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float a = snow > 0.5 ? smoothstep(1.0, 0.4, length(c)) * 0.85 : (1.0 - c.x * c.x) * (1.0 - abs(c.y)) * 0.62;
	float bright = max(lit.r, max(lit.g, lit.b));
	ALBEDO = min(tone + lit * 0.7, vec3(1.0));
	ALPHA = clamp(a * strength * (1.0 + min(bright, 1.5)), 0.0, 1.0);
}
