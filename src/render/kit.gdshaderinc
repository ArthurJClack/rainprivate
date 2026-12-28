// What every model in assets/ wears (docs/systems/models.md). UV2.x = layer of the kit set + how worn that edge is (0 .. 0.49),
// or 64 + layer of the prints + how glossy (0 .. 0.49). UV2.y = how brightly it shines
// (under 16) + 16 * whose color it takes: 1 a, 2 b, 3 cloth, 4 wood. COLOR = tint, its alpha how much light
// gets there (0.15 .. 1; under 0.13 somebody switched it off, and it is a tenth of that).
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/snow.gdshaderinc"
uniform sampler2DArray tex_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_n : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_p : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 room_a : source_color = vec4(1.0);         // the ones a room picks for itself
uniform vec4 room_b : source_color = vec4(1.0);
uniform vec4 room_cloth : source_color = vec4(1.0);
uniform vec4 room_wood : source_color = vec4(1.0);
uniform float outside = 0.0;                              // rain and snow reach it
uniform float held = 0.0;                                 // a gun: black, and a hand's width from the eye, so its shape has to read
uniform float night = 0.0;
global uniform float wetness;

varying flat vec2 info;
varying flat vec3 room_color;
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
	float role = floor(UV2.y / 16.0 + 0.01);
	info = vec2(UV2.x, max(UV2.y - role * 16.0, 0.0));
	room_color = role < 0.5 ? vec3(1.0) : (role < 1.5 ? room_a.rgb : (role < 2.5 ? room_b.rgb : (role < 3.5 ? room_cloth.rgb : room_wood.rgb)));
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

#include "res://src/render/bump.gdshaderinc"

void fragment() {
	float d = length(VERTEX);
	vec3 tint = COLOR.rgb * room_color;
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
	if (outside < 0.5 && layer == 4.0 && max(tint.r, tint.b) > 0.1) {      // polished: a room to look into, dim where nothing lights it
		vec3 r = (INV_VIEW_MATRIX * vec4(reflect(normalize(VERTEX), NORMAL), 0.0)).xyz;
		float round_ = atan(r.x, r.z);
		vec3 room = mix(vec3(0.40, 0.37, 0.32), vec3(0.62, 0.60, 0.55), smoothstep(0.30, 0.42, r.y));
		room = mix(vec3(0.17, 0.12, 0.08), room, smoothstep(-0.26, -0.20, r.y));
		room *= 1.0 - 0.45 * smoothstep(0.55, 0.62, vnoise(vec2(round_ * 2.3 + 4.0, 1.0))) * step(r.y, 0.22) * step(-0.36, r.y);
		room *= 0.85 + 0.3 * vnoise(vec2(round_ * 1.1, r.y * 2.0 + 7.0));
		c *= room * 3.2;
		metal = 0.1;
	}
	metal *= 0.35 + 0.65 * smoothstep(0.03, 0.22, max(tint.r, max(tint.g, tint.b)));      // black lacquer and dark glass shine, but not like steel
	if (held > 0.5 && shine < 0.01) {
		float dark = 1.0 - smoothstep(0.02, 0.22, max(c.r, max(c.g, c.b)));
		c += dark * (vec3(0.015, 0.015, 0.016) + vec3(0.062, 0.064, 0.069) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5));
		ROUGHNESS = clamp(ROUGHNESS, 0.30, 0.62);
	}
	SPECULAR *= mix(0.4, 1.0, max(outside, held));                      // in a room there is no sky to mirror at a flat angle
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float wet = wetness * outside;
	c *= 1.0 - 0.3 * wet * (1.0 - metal);
	ROUGHNESS = mix(ROUGHNESS, 0.18, wet * (0.35 + 0.45 * max(up, 0.0)));
	bool leafy = layer == 0.0 && more < 0.02 && tint.g > tint.r * 1.1 && tint.g > tint.b * 1.4;      // bushes and ferns wear plain green paint
	if (layer == 20.0 || leafy) {                             // leaves lie every way: as wet as a table top they would mirror the sky, white all over
		ROUGHNESS = max(ROUGHNESS, 0.62);
		SPECULAR = 0.14;
		c *= leafy ? 1.8 : 1.6;                              // the sun comes through them
	}
	if (outside > 0.5) {
		c = mix(c, SNOW, snowed(wp, up) * step(shine, 0.05));
	}
	ALBEDO = c * mix(1.0, light, 0.55);
	AO = light;
	AO_LIGHT_AFFECT = 0.35;
	METALLIC = metal;
	EMISSION = c * shine * mix(mix(0.6, 0.18, outside), 1.0, night);
}
