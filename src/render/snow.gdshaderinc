// What lies above the snow line is white: 0 .. 1 at world point p, `up` = how flat it lies.
global uniform float snow_line;

float snowed(vec3 p, float up) {
	float ragged = (vnoise(mod(p.xz, 512.0) * 0.11) - 0.5) * 26.0 + (vnoise(mod(p.xz, 512.0) * 1.3) - 0.5) * 7.0;
	return smoothstep(-9.0, 9.0, p.y + ragged - snow_line) * smoothstep(0.35, 0.7, up);
}

const vec3 SNOW = vec3(0.72, 0.76, 0.82);
