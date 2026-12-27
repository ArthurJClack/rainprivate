// What every model in assets/ wears (docs/systems/models.md). UV2.x = layer of the kit set + how worn that edge is (0 .. 0.49),
// or 64 + layer of the prints + how glossy (0 .. 0.49). UV2.y = how brightly it shines. COLOR = tint, its alpha how much light
// gets there (0.15 .. 1; under 0.13 somebody switched it off, and it is a tenth of that).
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"
uniform sampler2DArray tex_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_n : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_p : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 room_color : source_color = vec4(1.0);     // the ones a room picks for itself
uniform float outside = 0.0;                              // rain and snow reach it
uniform float night = 0.0;
global uniform float wetness;

varying flat vec2 info;
varying vec3 wp;

#ifdef BENDS
uniform float bow = 0.0;                                  // m the tip is off, toward -z
uniform float long_ = 2.3;
#endif

void vertex() {
#ifdef BENDS
	float along = max(VERTEX.y, 0.0) / long_;
	VERTEX.z -= bow * along * along;
	VERTEX.y -= abs(bow) * 0.28 * along * along;
#endif
	info = UV2;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 kit_bumped(vec3 normal, vec2 slope, vec3 pos, vec2 uv) {
	vec3 dx = dFdx(pos);
	vec3 dy = dFdy(pos);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	vec3 a = cross(dy, normal);
	vec3 b = cross(normal, dx);
	vec3 t = a * ux.x + b * uy.x;
	vec3 u = a * ux.y + b * uy.y;
	float s = inversesqrt(max(max(dot(t, t), dot(u, u)), 1e-20));
	return normalize(normal * sqrt(max(1.0 - dot(slope, slope), 0.05)) + (t * slope.x + u * slope.y) * s);
}

void fragment() {
	float d = length(VERTEX);
	vec3 tint = COLOR.rgb * room_color.rgb;
	bool off = COLOR.a < 0.13;
	float light = off ? COLOR.a * 10.0 : COLOR.a;
	float shine = off ? 0.0 : info.y;
	float layer = floor(info.x + 0.004);
	float more = (info.x - layer) / 0.49;
	float metal = 0.0;
	vec3 c;
	if (layer > 63.5) {
		c = texture(tex_p, vec3(UV, layer - 64.0)).rgb * tint;
		ROUGHNESS = mix(0.8, 0.22, more);
		SPECULAR = mix(0.25, 0.5, more);
	} else {
		vec4 t = texture(tex_c, vec3(UV * 2.0, layer));
		vec4 n = texture(tex_n, vec3(UV * 2.0, layer));
		metal = layer == 4.0 ? 0.75 : (layer == 1.0 ? 0.4 : (layer == 18.0 ? 0.3 : 0.0));
		c = t.rgb * tint;
		ROUGHNESS = n.z;
		SPECULAR = 0.4;
		if (more > 0.02 && d < 14.0) {                      // edges rub down to something brighter
			float rub = smoothstep(0.62 - more * 0.3, 0.80, vnoise(UV * 90.0 + tint.xy * 40.0) * 0.65 + (1.0 - t.a) * 0.35);
			c = mix(c, (layer == 0.0 ? vec3(0.30, 0.29, 0.28) : c * 1.7 + 0.03), rub * more * fade(d, 6.0, 14.0));
		}
		if (d < 9.0) {
			NORMAL = kit_bumped(NORMAL, (n.xy * 2.0 - 1.0) * fade(d, 4.0, 9.0), VERTEX, UV);
		}
		light *= n.w;
	}
	metal *= 0.35 + 0.65 * smoothstep(0.03, 0.22, max(tint.r, max(tint.g, tint.b)));      // black lacquer and dark glass shine, but not like steel
	SPECULAR *= mix(0.4, 1.0, outside);                      // in a room there is no sky to mirror at a flat angle
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float wet = wetness * outside;
	c *= 1.0 - 0.3 * wet * (1.0 - metal);
	ROUGHNESS = mix(ROUGHNESS, 0.18, wet * (0.35 + 0.45 * max(up, 0.0)));
	if (outside > 0.5) {
		c = mix(c, SNOW, snowed(wp, up) * step(shine, 0.05));
	}
	ALBEDO = c * mix(1.0, light, 0.55);
	AO = light;
	AO_LIGHT_AFFECT = 0.35;
	METALLIC = metal;
	EMISSION = c * shine * mix(mix(0.6, 0.18, outside), 1.0, night);
}
