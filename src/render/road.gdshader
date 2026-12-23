shader_type spatial;
// Every road. UV = (m right of the center line, m along), UV2 = (half width, look).
// Looks: 0 painted tarmac, 1 plain old tarmac, 2 broken tarmac, 3 gravel, 4 junction patch, 5 white paint (crosswalks),
// 6 painted, all lanes one way.
#include "res://src/render/noise.gdshaderinc"
#include "res://src/render/materials.gdshaderinc"

uniform float wetness = 0.45;
global uniform vec2 world_offset;
varying vec2 spot;                     // world, for what the wheels feel: src/world/underfoot.gd has the same formulas
varying flat float look;
varying flat float oneway;
varying flat float stripe;
varying float half_w;

void vertex() {
	oneway = step(5.5, UV2.y);
	stripe = step(4.5, UV2.y) - oneway;
	look = oneway > 0.5 ? 0.0 : (stripe > 0.5 ? 4.0 : UV2.y);
	half_w = UV2.x;
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz + world_offset;
}

float line(float x, float at, float w, float px) {
	return 1.0 - smoothstep(w * 0.5, w * 0.5 + px, abs(x - at));
}

void fragment() {
	float d = length(VERTEX);
	float x = UV.x;
	float s = UV.y;
	float px = max(fwidth(x), 0.01);
	float near = fade(d, 12.0, 50.0);
	bool loose = look > 2.5 && look < 3.5;
	float layer = loose ? 2.0 : (look > 0.5 && look < 2.5 ? 1.0 : 0.0);
	Mat m = with_grain(mat_at(layer, UV), layer, UV, d);
	float grain = m.height;
	float blotch = vnoise(UV * vec2(0.35, 0.12)) * 0.6 + vnoise(UV * 1.1 + 7.0) * 0.4;
	vec3 c;
	float rough = 0.9;
	float low = 0.0;                    // where water lies
	if (loose) {
		float ruts = exp(-pow((abs(x) - half_w * 0.42) / 0.35, 2.0));
		c = m.color * mix(1.0, 0.62, ruts * 0.8) * (0.55 + 0.5 * blotch);
		m.bump *= 1.0 - 0.6 * ruts;
		low = ruts * smoothstep(0.55, 0.8, blotch);
	} else {
		float age = look < 0.5 ? 0.25 : (look < 1.5 ? 0.6 : (look < 2.5 ? 1.0 : 0.35));
		c = m.color * mix(1.15, 0.85, age) * (0.78 + 0.35 * blotch);
		// darker wheel tracks
		if (look < 3.5) {
			c *= 1.0 - 0.13 * exp(-pow((abs(abs(x) - half_w * 0.5) - 0.75) / 0.3, 2.0));
		}
		// patches: squared-off repairs, one chance per 9 m a side
		vec2 pc = vec2(step(0.0, x), floor(s / 9.0));
		float ph = h21(pc + 3.0);
		vec2 pp = vec2(abs(x) - half_w * (0.3 + 0.4 * h21(pc + 9.0)), fract(s / 9.0) * 9.0 - 4.5);
		if (ph < 0.12 + age * 0.3 && look < 3.5) {
			vec2 e = vec2(0.5 + ph * 2.0, 0.8 + h21(pc + 5.0) * 2.5) - abs(pp);
			float in_patch = smoothstep(0.0, 0.05 + px, min(e.x, e.y));
			c = mix(c, vec3(0.022, 0.023, 0.025) * (0.8 + 0.5 * grain), in_patch * 0.8);
		}
		// cracks: thin lines where a warped noise crosses its middle
		float cr = vnoise(UV * 0.9 + vnoise(UV * 2.6) * 1.4);
		float crack = (1.0 - smoothstep(0.0, 0.018 + px * 0.25, abs(cr - 0.5))) * near;
		c = mix(c, c * 0.35, crack * (0.25 + 0.75 * age));
		// potholes in the old stuff
		if (age > 0.55) {
			vec2 hc = mod(floor(spot / 3.2), 256.0);
			float hh = h21(hc + 21.0);
			vec2 hp = fract(spot / 3.2) - 0.5 - (vec2(h21(hc + 1.0), h21(hc + 2.0)) - 0.5) * 0.4;
			float hole = (1.0 - smoothstep(0.08, 0.17, length(hp) + (wnoise(spot * 5.0) - 0.5) * 0.07)) * step(hh, age * 0.16);
			c = mix(c, vec3(0.05, 0.043, 0.035) * (0.6 + grain), hole);
			low = max(low, hole);
		}
		if (look < 0.5) {
			// worn paint: yellow in the middle, white at the sides
			float wear = smoothstep(0.18, 0.5, vnoise(UV * 6.0) * 0.5 + blotch * 0.5 + 0.12);
			float mid = max(line(x, 0.13, 0.11, px), line(x, -0.13, 0.11, px)) * (1.0 - oneway);
			float dash = line(x, 0.0, 0.12, px) * step(fract(s / 9.0), 0.34) * oneway;
			float side = line(abs(x), half_w - 0.35, 0.11, px);
			c = mix(c, vec3(0.42, 0.27, 0.035), mid * wear * 0.85);
			c = mix(c, vec3(0.42, 0.42, 0.40), max(side, dash) * wear * 0.8);
		}
		c = mix(c, vec3(0.40, 0.40, 0.38), stripe * smoothstep(0.22, 0.42, vnoise(UV * 5.0) * 0.6 + blotch * 0.4 + grain * 0.15) * 0.85);
		low = max(low, smoothstep(0.66, 0.80, wnoise(spot * 0.31 + 31.0)));
	}
	
	float wet = wetness * (loose ? 0.4 : 1.0);
	float puddle = low * smoothstep(0.1, 0.5, wetness);
	c *= 1.0 - 0.35 * wet;
	rough = mix(rough, 0.55, wet);
	c = mix(c, c * 0.5, puddle);
	ALBEDO = c;
	ROUGHNESS = mix(rough, 0.06, puddle);
	SPECULAR = mix(0.35, 0.5, max(wet, puddle));
	AO = m.ao;
	NORMAL = bumped(NORMAL, m.bump * (1.0 - puddle), VERTEX, UV, 0.8);
}
