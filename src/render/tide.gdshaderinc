// What the tide has been over: dark and wet, green further down.
global uniform vec4 sea;               // m of the water, m it reached lately, how rough, s
vec3 tidal(vec3 c, float y, float blotch, out float wet) {
	float edge = (blotch - 0.5) * 0.35;
	wet = 1.0 - smoothstep(sea.y - 0.12, sea.y + 0.16, y + edge);
	float slime = 1.0 - smoothstep(-0.6, 1.15, y + edge * 2.5);
	c = mix(c, c * vec3(0.52, 0.62, 0.42) + vec3(0.002, 0.007, 0.002), slime * 0.8);
	return c * (1.0 - 0.42 * wet);
}
