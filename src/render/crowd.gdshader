shader_type spatial;
render_mode shadows_disabled;
// People too far off to be posed one by one (src/view/crowd.gd). bones: a row per baked frame, three texels a bone.
// looks: a row per person, a texel per piece of clothing. COLOR = (which piece / 8, shade), CUSTOM0 = (bone, other bone,
// its share), INSTANCE_CUSTOM = (row now, row next, between them, person).

uniform sampler2D bones : filter_nearest, repeat_disable;
uniform sampler2D looks : filter_nearest, repeat_disable;

mat4 bone(int b, int row) {
	vec4 x = texelFetch(bones, ivec2(b * 3, row), 0);
	vec4 y = texelFetch(bones, ivec2(b * 3 + 1, row), 0);
	vec4 z = texelFetch(bones, ivec2(b * 3 + 2, row), 0);
	return transpose(mat4(x, y, z, vec4(0.0, 0.0, 0.0, 1.0)));
}

mat4 posed(vec4 who, int row) {
	return bone(int(who.x + 0.5), row) * (1.0 - who.z) + bone(int(who.y + 0.5), row) * who.z;
}

void vertex() {
	mat4 m = posed(CUSTOM0, int(INSTANCE_CUSTOM.x + 0.5)) * (1.0 - INSTANCE_CUSTOM.z) + posed(CUSTOM0, int(INSTANCE_CUSTOM.y + 0.5)) * INSTANCE_CUSTOM.z;
	VERTEX = (m * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(mat3(m) * NORMAL);
	COLOR.rgb = texelFetch(looks, ivec2(int(COLOR.r * 8.0 + 0.5), int(INSTANCE_CUSTOM.w + 0.5)), 0).rgb * COLOR.g;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}
