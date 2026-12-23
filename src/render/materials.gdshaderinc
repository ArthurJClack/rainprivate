// Reading the tiling material arrays (src/render/texture_sets.gd). Layers: data/materials/world.json.
uniform sampler2DArray tex_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_n : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

const float TILE = 0.5;                // tiles per meter

struct Mat {
	vec3 color;
	float height;
	vec2 bump;                         // slope to the right and up
	float rough;
	float ao;
};

Mat mat_at(float layer, vec2 meters) {
	vec4 c = texture(tex_c, vec3(meters * TILE, layer));
	vec4 n = texture(tex_n, vec3(meters * TILE, layer));
	return Mat(c.rgb, c.a, n.xy * 2.0 - 1.0, n.z, n.w);
}

// Up close the same bumps again, much smaller: grain where the texture itself runs out of pixels.
Mat with_grain(Mat m, float layer, vec2 meters, float dist) {
	if (dist < 5.0) {
		float k = 1.0 - smoothstep(1.5, 5.0, dist);
		vec4 n = texture(tex_n, vec3(meters * TILE * 7.0, layer));
		m.bump += (n.xy * 2.0 - 1.0) * 0.5 * k;
		m.color *= 1.0 + (n.w - 0.85) * 0.8 * k;
	}
	return m;
}

Mat mix_mat(Mat a, Mat b, float t) {
	return Mat(mix(a.color, b.color, t), mix(a.height, b.height, t), mix(a.bump, b.bump, t), mix(a.rough, b.rough, t), mix(a.ao, b.ao, t));
}

// Turns a slope in UV space into a view-space normal, without needing tangents in the mesh.
vec3 bumped(vec3 normal, vec2 slope, vec3 pos, vec2 uv, float strength) {
	vec3 dx = dFdx(pos);
	vec3 dy = dFdy(pos);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	vec3 a = cross(dy, normal);
	vec3 b = cross(normal, dx);
	vec3 t = a * ux.x + b * uy.x;
	vec3 u = a * ux.y + b * uy.y;
	float s = inversesqrt(max(max(dot(t, t), dot(u, u)), 1e-20));
	return normalize(normal * sqrt(max(1.0 - dot(slope, slope), 0.05)) + (t * slope.x + u * slope.y) * s * strength);
}
