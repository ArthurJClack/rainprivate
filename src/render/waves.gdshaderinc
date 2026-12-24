// The sea's waves, the same sum as height() in src/world/sea.gd. Everything in the space physics runs in.
uniform vec4 bands[8];                 // radians per m to x and to z, m from trough to crest, phase
uniform int count = 6;
uniform float level = 0.0;             // m, the tide
uniform vec4 calm = vec4(0.0, 1.0, 1.0, 1.0);          // x here, share, x there, share
uniform sampler2D bed : filter_linear, repeat_disable; // m, the ground under it
uniform vec4 bed_rect = vec4(0.0, 0.0, 1.0, 1.0);      // where its corner lies, one over its size
uniform float has_bed = 0.0;
const float MEAN = 0.46576;
const float SPAN = 0.86466;

float ground_at(vec2 p) {
	vec2 uv = (p - bed_rect.xy) * bed_rect.zw;
	vec2 in_ = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	return mix(-40.0, texture(bed, uv).r, has_bed * in_.x * in_.y);
}

float open_sea(vec2 p) {
	float k = clamp((p.x - calm.x) / (calm.z - calm.x), 0.0, 1.0);
	return mix(calm.y, calm.w, k) * clamp((level - ground_at(p)) / 3.0, 0.0, 1.0);
}

// x = height, yz = its slope. Bands shorter than `least` m are left out, softly.
vec3 waves(vec2 p, float least) {
	vec3 o = vec3(0.0);
	for (int i = 0; i < count; i++) {
		vec4 b = bands[i];
		float a = b.x * p.x + b.y * p.y + b.w;
		float long_ = 6.2832 / length(b.xy);
		float h = b.z / SPAN * smoothstep(least * 0.6, least, long_);
		float e = exp(sin(a) - 1.0);
		o.x += h * (e - MEAN);
		o.yz += h * e * cos(a) * b.xy;
	}
	return o;
}
