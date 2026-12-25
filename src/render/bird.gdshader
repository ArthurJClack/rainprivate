shader_type spatial;
render_mode cull_disabled;
// A bird of src/view/birds.gd. UV: x = how far out along the wing, y = what it is (-1, 1: a wing on that side, 0: body, 2: a leg).
// INSTANCE_CUSTOM: x = where in the wing beat (rad), y = 0 folded .. 1 spread, z = how far it bows (rad), w = how hard it beats.

uniform float span = 0.32;
uniform float hip = -0.05;       // m, what it bows about
varying float shade;

void vertex() {
	float open = INSTANCE_CUSTOM.y;
	shade = 1.0;
	if (abs(abs(UV.y) - 1.0) < 0.1) {
		float side = UV.y;
		float out_ = UV.x;
		float a = sin(INSTANCE_CUSTOM.x - out_ * 0.9) * INSTANCE_CUSTOM.w * (0.55 + 0.6 * out_) + 0.12;
		vec3 wide = vec3(side * (0.18 * span + out_ * span * cos(a)), VERTEX.y + sin(a) * out_ * span, VERTEX.z + out_ * out_ * 0.12 * span);
		vec3 shut = vec3(side * span * (0.175 - 0.135 * out_ * out_ - 0.25 * abs(VERTEX.z)), VERTEX.y - 0.06 * span - out_ * 0.12 * span - VERTEX.z * 0.8, VERTEX.z * 0.3 - 0.24 * span + out_ * span * 0.72);
		VERTEX = mix(shut, wide, open);
		NORMAL = normalize(mix(vec3(side, 0.6, 0.0), vec3(-side * sin(a), 1.0, 0.0), open));
		shade = 0.92;
	} else if (UV.y > 1.5) {
		VERTEX = mix(VERTEX, vec3(0.0, hip, 0.05), open);      // tucked in
	}
	if (UV.y < 1.5) {
		float c = cos(INSTANCE_CUSTOM.z);
		float s = sin(INSTANCE_CUSTOM.z);
		float y = VERTEX.y - hip;
		VERTEX = vec3(VERTEX.x, hip + y * c + VERTEX.z * s, VERTEX.z * c - y * s);
	}
}

void fragment() {
	ALBEDO = COLOR.rgb * shade;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
