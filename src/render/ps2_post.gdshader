shader_type canvas_item;
// Full-screen PS2 output pass (ported from FOR/AGAINST). Works in internal-resolution pixels.

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float halation = 0.42;
uniform float bleed = 0.55;
uniform float comb = 0.07;
uniform float vignette = 0.38;
uniform float dither_levels = 40.0;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;
	vec3 c = texture(screen, uv).rgb;

	// Composite video: color smears sideways while brightness stays sharp.
	vec3 side = (texture(screen, uv - vec2(px.x * 1.5, 0.0)).rgb + texture(screen, uv + vec2(px.x * 1.5, 0.0)).rgb) * 0.5;
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 chroma = mix(c - luma, side - dot(side, vec3(0.299, 0.587, 0.114)), bleed);
	c = luma + chroma;

	// Halation: bright things glow into their neighbors, the usual PS2 frame-buffer blur.
	vec3 glow = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7854;
		vec3 s = texture(screen, uv + vec2(cos(a), sin(a)) * px * 3.5).rgb;
		glow += max(s - 0.55, vec3(0.0));
	}
	c += glow / 8.0 * halation * 2.2;

	// 16-bit frame buffer with ordered dither.
	ivec2 p = ivec2(FRAGCOORD.xy);
	float d = (BAYER[(p.x & 3) + (p.y & 3) * 4] + 0.5) / 16.0 - 0.5;
	c = floor(c * dither_levels + d + 0.5) / dither_levels;

	// Field lines and a soft tube edge.
	c *= 1.0 - comb * float(p.y & 1);
	vec2 q = uv * 2.0 - 1.0;
	c *= 1.0 - vignette * smoothstep(0.55, 1.5, dot(q, q));

	COLOR = vec4(c, 1.0);
}
