// What a wooden house is dressed in. Every house has one kind and keeps it up its own way: laps with paint that holds or peels,
// cedar shingles, boards with battens over the gaps. Needs noise and materials before it. at: m along the wall and up.
const vec3 PAINTED = vec3(0.607, 0.591, 0.559);      // what layer 0 (siding) comes to on the whole

Mat siding(Mat m, vec2 at, float seed, float d, float dress) {
	float kind = h21(vec2(seed, 77.0));
	if (dress > 0.5) {                     // `dress` in data/homes.json: laps, shingles, boards
		kind = dress < 1.5 ? kind * 0.41 : (dress < 2.5 ? 0.5 : 0.7);
	}
	float care = h21(vec2(seed, 78.0));
	vec2 w = max(fwidth(at), vec2(0.0005));
	vec3 peel = (m.color - PAINTED) * 1.15 * smoothstep(0.35, 1.0, care);      // the picture is a wall that peels all over
	float weather = 0.94 + 0.12 * vnoise(at * vec2(0.7, 3.0) + seed);
	Mat o = m;
	if (kind < 0.42) {                     // laps, 15 to 21 cm of each to be seen
		float tall = kind < 0.14 ? 0.15 : (kind < 0.28 ? 0.18 : 0.21);
		float row = floor(at.y / tall);
		float y = fract(at.y / tall) * tall;
		float sharp = 1.0 - smoothstep(0.2, 0.7, w.y / tall);
		float under = smoothstep(tall - 0.030, tall - 0.004, y);                // in the shade of the one above
		float lip = 1.0 - smoothstep(0.004, 0.010 + w.y, y);
		float along = at.x + h21(vec2(row, seed)) * 4.9;
		float butt = 1.0 - smoothstep(0.002, 0.003 + w.x, abs(fract(along / 4.9) - 0.5) * 4.9);
		float board = 0.95 + 0.10 * h21(vec2(row, floor(along / 4.9 + 0.5) + seed));
		o.color = (PAINTED + peel) * weather * mix(1.0, board * (1.0 - 0.62 * under) * (1.0 + 0.10 * lip) * (1.0 - 0.45 * butt), sharp);
		o.bump = m.bump * 0.25 + vec2(0.0, 0.16 - 0.5 * lip) * sharp;
		o.ao = mix(1.0, 1.0 - 0.5 * under, sharp);
	} else if (kind < 0.64) {              // shingles in rows, no two as wide
		float tall = 0.19;
		float row = floor(at.y / tall);
		float x = at.x / 0.15 + h21(vec2(row, seed + 1.0)) * 7.0;
		float i = floor(x);
		float cut = 0.18 + 0.64 * h21(vec2(i, row + seed));                  // where in its cell the gap is
		float one = fract(x) < cut ? i : i + 1.0;
		float own = h21(vec2(one, row * 1.7 + seed));
		float y = at.y - row * tall - 0.012 * (own - 0.5);
		float sharp = 1.0 - smoothstep(0.15, 0.6, max(w.y / tall, w.x / 0.15));
		float gap = 1.0 - smoothstep(0.002, 0.004 + w.x, abs(fract(x) - cut) * 0.15);
		float under = smoothstep(tall - 0.028, tall - 0.006, y) + (1.0 - smoothstep(0.0, 0.006, y));
		float fiber = vnoise(vec2(at.x * 130.0, at.y * 6.0 + own * 40.0));
		vec3 stain = mix(vec3(0.60, 0.57, 0.53), vec3(0.66, 0.52, 0.39), care * 0.8);
		o.color = stain * weather * mix(1.0, (0.76 + 0.46 * own) * (0.88 + 0.24 * fiber * fade(d, 3.0, 12.0)) * (1.0 - 0.6 * min(under, 1.0)) * (1.0 - 0.7 * gap), sharp);
		o.bump = vec2((own - 0.5) * 0.25, 0.14) * sharp;
		o.ao = mix(1.0, 1.0 - 0.5 * min(under, 1.0), sharp);
	} else if (kind < 0.78) {              // boards up and down
		float wide = 0.38;
		float x = (fract(at.x / wide) - 0.5) * wide;
		float sharp = 1.0 - smoothstep(0.15, 0.6, w.x / 0.06);
		float on = 1.0 - smoothstep(0.028, 0.029 + w.x, abs(x));
		float beside = (1.0 - smoothstep(0.029, 0.050, abs(x))) * (1.0 - on);
		float board = 0.94 + 0.12 * h21(vec2(floor(at.x / wide + 0.5), seed));
		float streak = vnoise(vec2(at.x * 60.0, at.y * 1.3));
		o.color = (PAINTED + peel * 0.6) * weather * (0.95 + 0.10 * streak) * mix(1.0, mix(board, 1.06, on) * (1.0 - 0.5 * beside), sharp);
		o.bump = vec2(on * sign(x) * smoothstep(0.018, 0.028, abs(x)) * 0.5 + (streak - 0.5) * 0.10, 0.0) * sharp;
		o.ao = mix(1.0, 1.0 - 0.4 * beside, sharp);
	}
	o.rough = mix(m.rough, 0.72, 0.5);
	return o;
}
