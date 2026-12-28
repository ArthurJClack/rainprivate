shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;
// What a car's lamps do to the road. They shine along it so flat that the spot light of src/view/car_view.gd lights fences and
// cars but hardly the street. A box ahead of the car (src/view/headlight.gd): behind every pixel of it, what really lies there.

uniform float reach = 34.0;             // m, as long as the box
uniform float wide = 0.62;              // m each lamp sits off the middle
uniform float angle = 2.3;              // how fast it falls off to the sides
uniform vec2 lamps = vec2(1.0);         // left, right
uniform vec3 hue : source_color = vec3(1.0, 0.93, 0.80);
uniform float power = 0.0;
uniform sampler2D depths : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
global uniform vec4 air;               // wind to x, wind to z, haze, rain

varying mat4 home;                      // from what the eye sees to the car's own meters

void vertex() {
	home = inverse(MODELVIEW_MATRIX);
}

vec3 seen(vec2 uv, mat4 inv) {
	vec4 v = inv * vec4(vec3(uv, texture(depths, uv).r) * 2.0 - 1.0, 1.0);
	return v.xyz / v.w;
}

// One lamp: a fan that starts a step ahead of the bumper, is brightest a few meters out and thins from there on.
float lobe(vec2 p) {
	float a = p.x / max(p.y + 0.6, 0.3);
	float side = exp(-a * a * angle * angle);
	float hot = exp(-a * a * angle * angle * 7.0);         // the middle carries further
	float near = smoothstep(0.4, 4.5, p.y);
	float k = p.y / reach;
	return near * (side * exp(-k * 3.2) + hot * 0.6 * exp(-k * 1.8)) * (1.0 - smoothstep(0.6, 1.0, k));
}

void fragment() {
	vec3 v = seen(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 p = (home * vec4(v, 1.0)).xyz;
	float ahead = reach * 0.5 - p.z;
	float lies = smoothstep(-1.4, -0.9, p.y) * (1.0 - smoothstep(0.25 + ahead * 0.02, 0.6 + ahead * 0.03, p.y));
	if (ahead < 0.0 || lies <= 0.0) {
		discard;
	}
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 r = seen(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX) - v;
	vec3 l = v - seen(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 a = seen(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX) - v;
	vec3 b = v - seen(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	vec3 sky = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 up = normalize(cross(abs(r.z) < abs(l.z) ? r : l, abs(a.z) < abs(b.z) ? a : b));
	lies *= smoothstep(0.45, 0.8, abs(dot(up, sky)));
	float k = lobe(vec2(p.x + wide, ahead)) * lamps.x + lobe(vec2(p.x - wide, ahead)) * lamps.y;
	vec3 under = textureLod(screen, SCREEN_UV, 0.0).rgb;    // its own color comes out, the lines most of all
	ALBEDO = hue * k * lies * power * (0.022 + min(under, vec3(0.6)) * 1.7) * exp(-length(v) * (0.0012 + air.z));
}
