shader_type canvas_item;
render_mode unshaded;
// The picture of a cheap camera (src/view/feeds.gd): body cams, city and shop cameras, phones. From FOR/AGAINST's helmet cams.
// The lens bows straight lines out toward the edges and goes soft and dark in the corners with color fringes; the auto
// exposure runs a beat behind the light (adapt_tex: the picture's own average, eased by feed_adapt.gdshader); highlights
// clip hard and bleed; the shutter smears and leans the picture on a fast turn (blur, skew); the encoder's blocks show in the
// shadows and through fast moves. Night: the low-light mode, mono and noisy.

uniform sampler2D adapt_tex : filter_linear;
uniform vec2 res = vec2(176.0, 132.0);   // the feed's pixels
uniform float barrel = 0.2;              // how hard the lens bows
uniform float chroma = 1.3;              // px of color fringe at the corners
uniform vec2 blur = vec2(0.0);           // px, the shutter's smear this frame
uniform float skew = 0.0;                // rolling shutter: x shift (uv) per uv of height
uniform float grain = 1.0;
uniform float blocks = 1.0;              // the encoder
uniform float bsize = 8.0;               // px, its blocks
uniform float motion = 0.0;              // 0..1 how hard the camera is moving (the encoder starves)
uniform float mono = 0.0;                // the low-light mode
uniform float nvg = 0.0;                 // his tubes are down: the camera's picture through them (the phosphor's colors)
uniform vec3 c_mid = vec3(0.10, 0.5, 0.21);
uniform vec3 c_hi = vec3(0.20, 1.0, 0.42);
uniform float glitch = 0.0;              // the picture tearing (relink, a knock to the head)
uniform float bias = 0.0;                // stops on top of the auto exposure
uniform float sharp = 0.55;
uniform float t = 0.0;
uniform float shown = 1.0;               // how much of it is there at all
uniform vec2 crop = vec2(1.0);
uniform float fade = 1.0;                // 0 black .. 1 the picture
uniform float wet = 0.0;                 // rain on the lens, 0..1 (out in it; dries off under a roof)

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

vec2 lens(vec2 uv, float k) {
	// Centered with the aspect, bowed, back to uv. Scaled so the corners land on the corners: the middle is
	// pulled in close, the edges squeezed.
	float asp = res.x / res.y;
	vec2 p = (uv - 0.5) * vec2(asp, 1.0);
	float r2 = dot(p, p);
	float rc2 = 0.25 * (asp * asp + 1.0);
	float f = (1.0 + k * r2 + k * 0.45 * r2 * r2) / (1.0 + k * rc2 + k * 0.45 * rc2 * rc2);
	return p * f / vec2(asp, 1.0) + 0.5;
}

#define tap(uv_) texture(TEXTURE, clamp(uv_, vec2(0.001), vec2(0.999))).rgb

// Drops on the lens: a few per cell of a coarse grid, each sitting a while then gone, a bead that bends the picture
// behind it (flipped, a little blurred) with a dark rim; now and then one runs down. xy: the uv shift, z: how much
// of a drop is here (for the rim and the blur).
vec3 drops(vec2 uv, float amount, float time) {
	vec3 o = vec3(0.0);
	float asp = res.x / res.y;
	vec2 g = vec2(uv.x * asp, uv.y) * 5.0;
	for (int k = 0; k < 2; k++) {
		vec2 gk = g + float(k) * vec2(0.37, 0.61);
		vec2 cell = floor(gk);
		vec2 f = fract(gk);
		float life = 3.0 + hash12(cell + float(k) * 17.0) * 5.0;
		float ph = time / life + hash12(cell + 3.1 + float(k));
		float gen = floor(ph);
		float age = fract(ph);
		float on = step(hash12(cell + gen * 1.7 + float(k) * 5.0), amount * (k == 0 ? 0.32 : 0.18));
		vec2 c = vec2(0.25, 0.25) + 0.5 * vec2(hash12(cell + gen), hash12(cell + gen + 9.0));
		float run = step(0.82, hash12(cell + gen + 4.0));
		c.y += run * age * 0.9;        // (a big one runs down)
		float rad = (0.05 + 0.2 * pow(hash12(cell + gen + 2.0), 2.0)) * (1.0 - 0.3 * age) * (k == 0 ? 1.0 : 0.6);
		vec2 d = (f - c) / rad;
		float m = 1.0 - smoothstep(0.45, 1.0, length(d));   // (out of focus that close: soft edged)
		m *= on * smoothstep(1.0, 0.85, age);
		o.xy -= d * m * rad / 5.0 * 2.2;
		o.z = max(o.z, m * (1.0 + 0.6 * clamp(-d.x - d.y, 0.0, 1.0)));   // (the lit side of the bead)
	}
	return o;
}

void fragment() {
	vec2 uv = UV;
	vec2 px = 1.0 / res;
	float fr = floor(t * 30.0);
	// Tearing: bands of rows slide sideways for a frame or two.
	if (glitch > 0.0) {
		float band = floor(uv.y * 18.0);
		float h = hash12(vec2(band, fr));
		if (h < glitch * 0.6) {
			uv.x += (hash12(vec2(band, fr + 7.0)) - 0.5) * 0.12 * glitch;
		}
	}
	// The rolling shutter: the bottom rows are read later than the top ones.
	uv.x += skew * (uv.y - 0.5);
	uv = (uv - 0.5) * crop + 0.5;      // the frame's shape may not be the picture's
	vec2 c = lens(uv, barrel);
	vec3 dr = vec3(0.0);
	if (wet > 0.01) {
		dr = drops(UV, wet, t);
		c += dr.xy / vec2(res.x / res.y, 1.0);
	}
	vec2 asp_p = (UV - 0.5) * vec2(res.x / res.y, 1.0);
	float r = length(asp_p) / length(vec2(res.x / res.y, 1.0) * 0.5);   // 0 middle .. 1 corner
	// Color fringes: red pushed out, blue pulled in, growing to the corners.
	vec2 ca = (c - 0.5) * px * chroma * r * r * 2.0;
	vec3 col = vec3(0.0);
	float n = 0.0;
	for (int i = -3; i <= 3; i++) {
		vec2 o = blur * px * (float(i) / 6.0);
		col.r += tap(c + o + ca).r;
		col.g += tap(c + o).g;
		col.b += tap(c + o - ca).b;
		n += 1.0;
	}
	col /= n;
	// The camera's sharpening: an overshoot halo round edges (on the luma, like the chip does it).
	vec3 nb = (tap(c + vec2(px.x, 0.0)) + tap(c - vec2(px.x, 0.0))
			+ tap(c + vec2(0.0, px.y)) + tap(c - vec2(0.0, px.y))) * 0.25;
	float edge = luma(col) - luma(nb);
	col += edge * sharp * (1.0 - r * 0.6);
	// Half-res chroma: the color from the 2x2 block, the brightness from the pixel.
	vec2 cb = (floor(UV * res / 2.0) * 2.0 + 1.0) / res;
	vec3 cc = tap(lens(cb, barrel));
	col = luma(col) + mix(col - luma(col), cc - luma(cc), 0.5);
	// The encoder: in flat dark patches and on fast moves a block goes to its own average.
	vec2 bc = (floor(UV * res / bsize) * bsize + bsize * 0.5) / res;
	vec2 bl = lens(bc, barrel);
	vec3 bavg = (tap(bl) * 2.0 + tap(bl + px * vec2(1.0, 1.0) * bsize * 0.3) + tap(bl + px * vec2(-1.0, 1.0) * bsize * 0.3)
			+ tap(bl + px * vec2(1.0, -1.0) * bsize * 0.3) + tap(bl + px * vec2(-1.0, -1.0) * bsize * 0.3)) / 6.0;
	float l0 = luma(col);
	float flat_ = 1.0 - smoothstep(0.008, 0.04 + motion * 0.05, abs(l0 - luma(bavg)));
	float starve = clamp(0.3 * (1.0 - smoothstep(0.04, 0.25, l0)) + motion * 0.35, 0.0, 0.6);
	col = mix(col, bavg, flat_ * starve * blocks);
	// The exposure: the picture's average, a beat behind (adapt_tex), brought to a mid grey, in linear light.
	float a = texture(adapt_tex, vec2(0.5)).r;
	float a_lin = max(pow(a, 2.2), 0.0025);
	float gain = clamp(0.15 / a_lin, 0.45, 3.6) * exp2(bias);   // (capped: a lit trunk under a dark canopy blew out)
	vec3 lin = pow(max(col, vec3(0.0)), vec3(2.2)) * gain;
	// The highlights bleed: what's over the top spreads into the pixels round it.
	vec3 halo = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		float an = float(i) * 1.047 + 0.4;
		vec3 s = tap(c + vec2(cos(an), sin(an)) * px * 4.0);
		halo += max(pow(s, vec3(2.2)) * gain - 0.85, vec3(0.0));
	}
	lin += halo / 6.0 * vec3(1.0, 0.97, 0.9) * 0.55;
	// The sensor's curve: a short shoulder, then it clips to white.
	lin = lin * (1.0 + lin * 0.35) / (1.0 + lin * 0.6);
	lin = min(lin * 1.12, vec3(1.0));
	vec3 o = pow(lin, vec3(1.0 / 2.2));
	// The look: a touch flat and cool in the shadows, a little warm up top, not quite all the color.
	float L = luma(o);
	o = mix(vec3(L), o, mix(0.74, 0.0, mono));
	o *= mix(vec3(0.95, 1.0, 1.03), vec3(1.03, 1.0, 0.95), smoothstep(0.25, 0.85, L));
	o = o * 0.96 + 0.018;
	if (mono > 0.0) {
		o = mix(o, vec3(L) * vec3(0.92, 0.97, 1.0), mono);
	}
	if (nvg > 0.0) {
		float v = clamp(L * 1.15, 0.0, 1.0);
		vec3 ph = mix(c_mid * v * 1.9, c_hi, smoothstep(0.55, 1.0, v));
		o = mix(o, ph, nvg);
		L = luma(o);
	}
	// Noise: worse the more gain it's running and the darker the pixel; blotchy color noise in the blacks.
	float gn = grain * (0.006 + 0.005 * clamp(gain, 0.0, 9.0) + mono * 0.045 + nvg * 0.05) * (1.0 - L * 0.6);
	o += (hash12(UV * res + fr * 13.1) - 0.5) * gn * 2.0;
	vec2 blot = floor(UV * res / 3.0);
	vec3 cn = vec3(hash12(blot + fr), hash12(blot + fr + 3.7), hash12(blot + fr + 9.1)) - 0.5;
	o += cn * gn * 0.6 * (1.0 - max(mono, nvg)) * (1.0 - smoothstep(0.0, 0.4, L));
	// Banding in the deep shadows (the encoder's few steps down there).
	float steps = mix(64.0, 26.0, blocks * (1.0 - smoothstep(0.02, 0.2, L)));
	o = floor(o * steps + hash12(UV * res) * 0.5) / steps;
	// Wet glass: a dark rim round each drop and a glint on its lit side, the whole picture a little hazier the wetter
	// it gets.
	o = mix(o, o * 0.7 + 0.03, smoothstep(0.2, 0.6, dr.z) * (1.0 - smoothstep(0.6, 0.95, dr.z)) * 0.9);
	o += vec3(0.16, 0.17, 0.18) * smoothstep(1.2, 1.5, dr.z);
	o = mix(o, vec3(luma(o)) * 0.9 + 0.06, wet * 0.12);
	// The lens housing: dark, soft corners, the vignette.
	float vig = 1.0 - 0.38 * pow(r, 2.4);
	vig *= smoothstep(1.06, 0.9, r);
	o *= vig;
	COLOR = vec4(clamp(o, 0.0, 1.0) * fade, shown);
}
