shader_type canvas_item;
// The picture behind BUSTED: the color runs out of it, it comes closer, then it goes dark.

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float gray = 0.0;
uniform float near = 0.0;
uniform float flash = 0.0;
uniform float dark = 0.0;

void fragment() {
	vec2 q = SCREEN_UV * 2.0 - 1.0;
	vec3 c = texture(screen, 0.5 + q * 0.5 * (1.0 - near)).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(l * 0.94, l, l * 1.12), gray);
	c *= 1.0 - gray * 0.5 * smoothstep(0.25, 1.7, dot(q, q));
	c = mix(c, vec3(0.9, 0.93, 1.0), flash);
	COLOR = vec4(c * (1.0 - dark), 1.0);
}
