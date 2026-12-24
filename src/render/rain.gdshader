shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Rain and snow: a box of drops that wraps round the camera. COLOR = where in the box each one starts, and its number
// (a: 0 .. 1). `roofs` holds how high the ground or the roof is over every square meter, so nothing falls indoors.

const vec3 BOX = vec3(32.0, 16.0, 32.0);
uniform sampler2D roofs : filter_nearest, repeat_enable;
uniform vec3 eye;                      // the camera, local
uniform vec3 fallen;                   // how far they have come, wrapped
uniform vec3 speed = vec3(0.0, -9.0, 0.0);
uniform float amount = 0.0;            // share of them that is there
uniform float snow = 0.0;              // 1: flakes
uniform vec3 tone = vec3(0.6);
uniform mat4 car_inv;                  // the car we sit in: nothing falls inside it
uniform vec3 car_half = vec3(0.0);
varying float strength;

void vertex() {
	vec3 p = mod(COLOR.rgb * BOX + fallen - eye, BOX) - BOX * 0.5 + eye;
	float n = COLOR.a;
	if (snow > 0.5) {
		p.xz += vec2(sin(TIME * 1.3 + n * 90.0), cos(TIME * 1.1 + n * 70.0)) * 0.25;
	}
	float roof = texelFetch(roofs, ivec2(mod(floor(p.xz), 32.0)), 0).r;
	vec3 to = p - eye;
	float d = length(to);
	bool out_ = n > amount || p.y < roof || d < 0.35;
	if (car_half.x > 0.0) {
		vec3 q = abs((car_inv * vec4(p, 1.0)).xyz);
		out_ = out_ || all(lessThan(q, car_half));
	}
	vec3 along = snow > 0.5 ? vec3(0.0, 0.026, 0.0) : speed * 0.042;
	vec3 side = snow > 0.5 ? normalize(cross(to, vec3(0.0, 1.0, 0.0))) * 0.026 : normalize(cross(to, speed)) * (0.0045 + d * 0.0011);
	VERTEX = p + side * (UV.x * 2.0 - 1.0) + along * (UV.y * 2.0 - 1.0) * 0.5 * (snow > 0.5 ? 2.0 : 1.0);
	strength = smoothstep(0.35, 1.5, d) * (1.0 - smoothstep(10.0, 15.5, d));
	if (out_) {
		VERTEX = vec3(0.0, -9999.0, 0.0);
	}
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float a = snow > 0.5 ? smoothstep(1.0, 0.4, length(c)) * 0.85 : (1.0 - c.x * c.x) * (1.0 - abs(c.y)) * 0.8;
	ALBEDO = tone;
	ALPHA = a * strength;
}
