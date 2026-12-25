shader_type canvas_item;
render_mode unshaded;
// A camera's auto exposure (src/view/feeds.gd): a 1 px viewport that's never cleared, this drawn over it
// every frame at alpha k. So the pixel is an eased average of the picture: the sensor a beat behind the light.
// The middle counts for more (center-weighted metering); a blown sky counts as only so bright.

uniform sampler2D src : filter_linear;
uniform float k = 0.05;

void fragment() {
	float sum = 0.0;
	float wsum = 0.0;
	for (int y = 0; y < 6; y++) {
		for (int x = 0; x < 8; x++) {
			vec2 uv = (vec2(float(x), float(y)) + 0.5) / vec2(8.0, 6.0);
			vec3 c = texture(src, uv).rgb;
			float l = min(dot(c, vec3(0.299, 0.587, 0.114)), 0.92);
			float w = 1.0 - 0.7 * length((uv - 0.5) * vec2(1.6, 1.2));
			sum += l * w;
			wsum += w;
		}
	}
	COLOR = vec4(vec3(sum / wsum), k);
}
