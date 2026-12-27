shader_type canvas_item;
render_mode unshaded;
// What is between our eyes and the room while we hide (src/view/hide_view.gd): the slats of a door, the gap under a bed, the one
// under the lid of a dumpster, two hems of cloth. Dark wood close to the eye, so its edges are soft.

uniform int kind = 0;              // 0 slats, 1 gap, 2 lid, 3 cloth
uniform float shut : hint_range(0.0, 1.0) = 0.0;       // 0 not there .. 1 all of it
uniform float beat : hint_range(0.0, 1.0) = 0.0;       // somebody who looks for us is close
uniform vec2 look = vec2(0.0);     // which way the head is turned, rad

float hash(float n) { return fract(sin(n * 91.17) * 4375.85); }

void fragment() {
	vec2 p = UV - 0.5;
	float dark = 0.0;
	vec3 color = vec3(0.012, 0.009, 0.007);
	float t = TIME;
	float breath = sin(t * 1.6) * 0.004;
	if (kind == 0) {
		float y = (p.y + breath + look.y * 0.35) * 7.0;
		float s = fract(y);
		dark = 1.0 - smoothstep(0.50, 0.58, s) * (1.0 - smoothstep(0.93, 1.0, s));
		float grain = hash(floor((p.x + look.x * 0.2) * 420.0) + floor(y) * 57.0);
		color += vec3(0.055, 0.034, 0.018) * (smoothstep(0.30, 0.5, s) * 0.8 + 0.1) * (0.75 + 0.25 * grain);
		dark = max(dark, smoothstep(0.40, 0.44, abs(p.x + look.x * 0.18)));
	} else if (kind == 1) {
		float hem = 0.012 * sin(p.x * 23.0 + 1.0) + 0.006 * sin(p.x * 61.0);
		dark = max(1.0 - smoothstep(-0.17, -0.13, p.y + breath + hem + look.y * 0.3), smoothstep(0.30, 0.42, p.y + look.y * 0.2));
		color += vec3(0.03, 0.03, 0.034) * smoothstep(-0.30, -0.15, p.y) * step(p.y, 0.0);
	} else if (kind == 2) {
		float lip = p.y + breath + look.y * 0.4 + p.x * 0.03;
		dark = max(1.0 - smoothstep(-0.115, -0.095, lip), smoothstep(0.10, 0.12, lip));
		color += vec3(0.006, 0.022, 0.016) * (0.5 + 0.5 * hash(floor(p.x * 160.0)));
	} else {
		float fold = 0.016 * sin(p.y * 13.0 + 0.8) + 0.007 * sin(p.y * 37.0);
		float open = 0.17 * (1.0 - smoothstep(0.1, 0.62, abs(p.y + 0.12))) + 0.02;
		dark = smoothstep(open - 0.01, open + 0.05, abs(p.x + fold + breath + look.x * 0.15));
		color += vec3(0.075, 0.068, 0.055) * (0.55 + 0.45 * sin((p.x + fold) * 58.0)) * smoothstep(0.55, 0.1, abs(p.x));
	}
	float edge = smoothstep(0.35, 0.78, length(p * vec2(1.0, 1.1)));
	dark = max(dark, edge * 0.85);
	dark = max(dark, beat * smoothstep(0.12, 0.7, length(p)) * 0.55);
	COLOR = vec4(color, max(dark * shut, 0.0));
}
