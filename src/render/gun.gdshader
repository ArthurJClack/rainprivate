shader_type spatial;
// What guns are made of (src/view/gun_mesh.gd): the space of the gun itself gives the marks, so they stay where they are when
// it turns. COLOR.r: an edge that is cut off, where the finish wears through first.

#include "noise.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.1);
uniform float rough = 0.5;
uniform float metal = 0.0;
uniform int kind = 0;              // 0 machined, 1 molded, 2 wood, 3 plain
uniform vec3 under : source_color = vec3(0.5, 0.5, 0.52);  // what shows where it is worn

varying vec3 at;
varying vec3 side;

void vertex() {
	at = VERTEX;
	side = NORMAL;
}

void fragment() {
	vec3 n = abs(normalize(side));
	vec2 p = n.x > max(n.y, n.z) ? at.zy : (n.y > n.z ? at.zx : at.xy);
	float near = fade(length(VERTEX), 0.9, 3.0);
	vec3 c = tint;
	float r = rough;
	float m = metal;
	if (near > 0.0) {
		if (kind == 0) {
			float grain = vnoise(vec2(p.x * 90.0, p.y * 1900.0)) - 0.5;
			float smudge = vnoise(p * 55.0) * 0.6 + vnoise(p * 140.0) * 0.4;
			float slant = COLOR.r;
			float worn = slant * smoothstep(0.50, 0.78, vnoise(vec2(at.z * 70.0, 3.0)) * 0.6 + vnoise(vec2(at.z * 330.0, (at.y - at.x) * 700.0)) * 0.4);
			float nick = smoothstep(0.80, 1.0, vnoise(p * vec2(160.0, 900.0) + 17.0)) * smoothstep(0.62, 0.85, vnoise(p * 28.0 + 5.0));
			float bare = clamp(worn * 0.55 + nick * 0.25, 0.0, 1.0) * near;
			c = mix(c * (1.0 + near * (grain * 0.3 + (smudge - 0.5) * 0.45)), under, bare);
			r = clamp(r + near * ((smudge - 0.5) * 0.34 + grain * 0.12), 0.08, 1.0) - bare * 0.1;
			m = mix(m, 0.85, bare);
			c += slant * near * 0.05;                          // an edge catches the light, so the shape reads
		} else if (kind == 1) {
			// Molded grain, and shiny where hands have been.
			float dots = vnoise(p * 1500.0);
			float held = smoothstep(0.45, 0.8, vnoise(p * 32.0 + 9.0));
			c *= 1.0 + near * ((dots - 0.5) * 0.9 + held * 0.35);
			r = clamp(r - near * held * 0.22 + near * (dots - 0.5) * 0.2, 0.1, 1.0);
		} else if (kind == 2) {
			float wave = vnoise(vec2(p.x * 5.0, p.y * 45.0)) * 1.3;
			float ring = 0.5 + 0.5 * sin((p.y * 420.0 + wave * 6.0));
			float pore = vnoise(vec2(p.x * 120.0, p.y * 2400.0));
			c *= mix(1.0, 0.55 + 0.75 * ring * (0.7 + 0.3 * pore), near);
			r = clamp(r + near * (pore - 0.5) * 0.2, 0.1, 1.0);
		}
	}
	ALBEDO = c;
	ROUGHNESS = r;
	METALLIC = m;
	SPECULAR = 0.4;
}
