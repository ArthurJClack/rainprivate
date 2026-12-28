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

// For pictures that show something laid, bricks or planks: the same again and smaller would be bricks on bricks. Just grit.
Mat with_grit(Mat m, vec2 meters, float dist) {
	if (dist < 5.0) {
		float k = 1.0 - smoothstep(1.2, 5.0, dist);
		float a = vnoise(meters * 190.0);
		float b = vnoise(meters * vec2(47.0, 61.0) + 3.0);
		m.bump += vec2(vnoise(meters * 190.0 + vec2(0.4, 0.0)) - a, vnoise(meters * 190.0 + vec2(0.0, 0.4)) - a) * 0.55 * k;
		m.color *= 1.0 + ((a - 0.5) * 0.30 + (b - 0.5) * 0.22) * k;
	}
	return m;
}

Mat mix_mat(Mat a, Mat b, float t) {
	return Mat(mix(a.color, b.color, t), mix(a.height, b.height, t), mix(a.bump, b.bump, t), mix(a.rough, b.rough, t), mix(a.ao, b.ao, t));
}

#include "res://src/render/bumped.gdshaderinc"
