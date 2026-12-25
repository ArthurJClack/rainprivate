shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Rubber on the road and tracks in the dirt: a strip for every bit of the way. COLOR = what it leaves and how much,
// INSTANCE_CUSTOM.x = when, .y = seed, .z / .w = how much of it at the start and the end of the strip. src/view/tire_fx.gd
uniform float now = 0.0;
uniform float stays = 150.0;       // s
varying flat vec4 info;
varying flat vec4 tint;

void vertex() {
	info = INSTANCE_CUSTOM;
	tint = COLOR;
}

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	// Two darker shoulders and grooves in between.
	float tread = 0.72 + 0.28 * smoothstep(0.35, 0.8, across) - 0.22 * step(0.5, fract(UV.x * 4.0 + 0.25)) * (1.0 - smoothstep(0.6, 0.7, across));
	float edge = 1.0 - smoothstep(0.86, 1.0, across);
	ALPHA = tint.a * edge * tread * mix(info.z, info.w, UV.y) * (1.0 - smoothstep(0.7, 1.0, (now - info.x) / stays));
	ALBEDO = tint.rgb;
	ROUGHNESS = 0.75;
	SPECULAR = 0.3;
}
