shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Where drops land: rings that open and fade. COLOR as in rain.gdshader. They lie on whatever `roofs` says is there.

const float SIZE = 16.0;
uniform sampler2D roofs : filter_nearest, repeat_enable;
uniform vec3 eye;
uniform float amount = 0.0;
uniform vec3 tone = vec3(0.6);
varying float age;

float h(float n) {
	return fract(sin(n * 91.345) * 4375.85);
}

void vertex() {
	float t = TIME * 3.2 + COLOR.a * 7.0;
	age = fract(t);
	float turn = mod(floor(t), 64.0);
	vec2 at = vec2(h(COLOR.r * 13.0 + turn), h(COLOR.g * 17.0 + turn * 1.7)) * SIZE;
	at = mod(at - eye.xz, SIZE) - SIZE * 0.5 + eye.xz;
	float ground = texelFetch(roofs, ivec2(mod(floor(at), 32.0)), 0).r;
	VERTEX = vec3(at.x, ground + 0.025, at.y) + vec3(UV.x * 2.0 - 1.0, 0.0, UV.y * 2.0 - 1.0) * (0.015 + 0.06 * age);
	if (COLOR.a > amount || ground < -500.0) {
		VERTEX = vec3(0.0, -9999.0, 0.0);
	}
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = tone;
	ALPHA = smoothstep(0.55, 0.8, r) * smoothstep(1.0, 0.85, r) * (1.0 - age) * 0.5;
}
