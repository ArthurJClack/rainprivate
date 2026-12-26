// What lies above the snow line is white: 0 .. 1 at world point p, `up` = how flat it lies.
global uniform float snow_line;

float snowed(vec3 p, float up) {
	float ragged = (vnoise(mod(p.xz, 512.0) * 0.11) - 0.5) * 26.0 + (vnoise(mod(p.xz, 512.0) * 1.3) - 0.5) * 7.0;
	return smoothstep(-9.0, 9.0, p.y + ragged - snow_line) * smoothstep(0.35, 0.7, up);
}

// Darker than real snow is: under a gray sky the picture is lit so that anything brighter comes out as a white hole.
const vec3 SNOW = vec3(0.50, 0.52, 0.555);

// The wind's drifts, and the grain of it close by. d = m from the eye.
vec3 snow_at(vec3 p, float d) {
	vec2 q = mod(p.xz, 512.0);
	float drift = vnoise(q * vec2(0.9, 0.35)) * 0.6 + vnoise(q * 2.7 + 7.0) * 0.4;
	float grain = vnoise(q * 34.0) * fade(d, 6.0, 25.0);
	float spark = step(0.993, h21(floor(q * 70.0))) * fade(d, 3.0, 9.0);
	return SNOW * (0.76 + 0.34 * drift + 0.10 * grain) + 0.14 * spark;
}

// How it is heaped, for bumped(): along the same two ways as p.xz.
vec2 snow_slope(vec3 p, float d) {
	vec2 q = mod(p.xz, 512.0);
	vec2 a = vec2(vnoise(q * 1.4), vnoise(q * 1.4 + 31.0)) - 0.5;
	vec2 b = vec2(vnoise(q * 9.0), vnoise(q * 9.0 + 31.0)) - 0.5;
	return a * 0.42 + b * 0.30 * fade(d, 8.0, 30.0);
}
