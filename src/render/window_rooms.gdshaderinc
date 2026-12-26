// Looking into rooms that are only pictures (src/render/window_rooms.gd). Needs noise.gdshaderinc before it.
// A picture was taken from BACK room depths before the window, its alpha is how deep in the room each spot lies: 0 = at the glass, 1 = the back wall.
// So the furniture can be walked along with the eye, and all windows of one room show the same one.
uniform sampler2DArray rooms : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 room_sets[128];           // [size: 0 wide, 1 narrow, 2 shop; the first picture; how many; m deep]
uniform vec4 room_shine[128];          // [light, 0 = who lives there decides, 1 = always on, 2 = never, 3 = a party]
uniform vec4 room_programs[128];       // per program: [mode, how many of the list, how many small ones, one tenant], 4 x the list, the small ones

const float BACK = 1.5;
const int PER_PROGRAM = 6;
const int LIVING = 0;                  // the order of data/interiors/window_rooms.json
const int LIVING_SMALL = 1;
const int BEDROOM = 2;
const int KITCHEN = 3;
const int DINING = 4;
const int BATHROOM = 5;
const int KIDS = 6;
const int STUDY = 7;

struct Seen {
	int set;                           // which room
	float pick;                        // which picture of it
	float from;                        // the windows it goes over: the first one, and how many
	float wide;
	bool mirrored;
	vec2 who;                          // whoever turns the light on: the flat or the tenant, and the room
	float hash;                        // of the flat or tenant
	bool office;
};

float half_up(float x) {
	return floor(x + 0.5);
}

// One of n pictures that all have the same look (0 .. 3).
float with_look(int set, float look, float h) {
	float n = room_sets[set].z;
	return n < 4.0 ? floor(h * n) : look + 4.0 * floor(h * floor(n / 4.0) * 0.999);
}

int listed(int program, int row, int i) {
	return int(room_programs[program * PER_PROGRAM + row + i / 4][i % 4] + 0.5);
}

// Which room is behind window i of `count` on that floor. m: how wide one window is, with the wall beside it.
Seen behind_window(float code, float i, float count, float floor_, float m, float seed) {
	Seen s;
	s.mirrored = false;
	s.office = false;
	float rest = floor(code / 32.0);
	int program = int(code - rest * 32.0 + 0.5);
	if (program == 31) {               // the bake knows
		float n = floor(rest / 2048.0);
		float from = floor((rest - n * 2048.0) / 128.0);
		s.set = int(rest - n * 2048.0 - from * 128.0 + 0.5);
		s.from = from;
		s.wide = n + 1.0;
		s.hash = h21(vec2(seed, s.from));
		s.pick = floor(s.hash * room_sets[s.set].z * 0.999);
		s.who = vec2(s.from, 0.0);
		s.office = s.set > STUDY;
		return s;
	}
	int at = program * PER_PROGRAM;
	vec4 p = room_programs[at];
	float per = m < 2.0 ? 2.0 : 1.0;   // windows to one small room
	float slots = max(floor(count / per), 1.0);
	float slot = min(floor(i / per), slots - 1.0);
	float house = h21(vec2(seed, 71.0));
	if (p.x < 0.5) {
		// Flats side by side, the same ones on every floor, every other one the other way round.
		float flats = max(half_up(slots / (3.0 + floor(house * 2.99))), 1.0);
		float flat_ = floor((slot + 0.5) * flats / slots);
		float a = half_up(flat_ * slots / flats);
		float b = half_up((flat_ + 1.0) * slots / flats);
		float len = b - a;
		bool turned = mod(flat_, 2.0) > 0.5;
		float l = turned ? b - 1.0 - slot : slot - a;
		float plan = h21(vec2(seed + 3.0, flat_));
		float h = h21(vec2(seed + floor_ * 7.13, flat_ * 3.7 + 1.0));
		float look = floor(fract(h * 7.0) * 3.999);
		float big = len > 2.5 || (len > 1.5 && plan < 0.5) ? 2.0 : 1.0;      // the living room, 2 wide if it can be
		float first = l < big ? 0.0 : l;
		float n = l < big ? big : 1.0;
		int set = first < 0.5 ? (big > 1.5 ? (plan > 0.85 && len > 3.5 ? DINING : LIVING) : LIVING_SMALL)
			: (l < 1.5 ? BEDROOM : (l < 2.5 ? (plan < 0.6 ? KITCHEN : BEDROOM) : (l < 3.5 ? (plan < 0.6 ? BEDROOM : KITCHEN) : (h < 0.3 ? KIDS : (h < 0.6 ? STUDY : BEDROOM)))));
		float odd = fract(h * 31.0);
		if (odd < 0.14) {              // somebody else lives there
			int which = listed(program, 1, int(odd / 0.14 * p.y * 0.999));
			if (first < 0.5 || room_shine[which].w > 1.5) {
				set = which;
			}
		}
		s.set = set;
		s.mirrored = turned;
		s.from = (turned ? b - first - n : a + first) * per;
		s.wide = n * per;
		if (s.from + s.wide > (slots - 1.0) * per + 0.5) {
			s.wide = count - s.from;   // a window left over
		}
		s.hash = h;
		s.pick = with_look(set, look, h21(vec2(h * 91.0, first)));
		s.who = vec2(flat_ + 0.5, first);
		return s;
	}
	if (p.x > 1.5) {
		// Like one another: a hotel in one style, now and then a room over two windows.
		float pair = floor(slot * 0.5);
		float h = h21(vec2(seed + 5.0, pair));
		bool two = h < 0.45 && pair * 2.0 + 1.5 < slots;
		float first = two ? pair * 2.0 : slot;
		s.set = listed(program, 5, two ? (h < 0.15 ? 2 : 1) : 0);
		s.from = first * per;
		s.wide = two ? 2.0 * per : per;
		if (s.from + s.wide > (slots - 1.0) * per + 0.5) {
			s.wide = count - s.from;
		}
		s.mirrored = mod(first, 2.0) > 0.5;
		s.hash = house;
		s.pick = with_look(s.set, floor(house * 3.999), h21(vec2(first + floor_ * 13.7, seed)));
		s.who = vec2(first + 0.5, 0.0);
		return s;
	}
	// One tenant to a floor or two: everything they have looks the same.
	float tenant = p.w > 0.5 ? 0.0 : floor((floor_ + floor(house * 2.99)) / (1.0 + floor(fract(house * 9.0) * 2.99))) + 1.0;
	float t = h21(vec2(seed * 1.3 + 11.0, tenant));
	float f = p.w > 0.5 ? h21(vec2(floor_, seed)) : t;
	int main_ = listed(program, 1, int(f * p.y * 0.999));
	float look = floor(fract(t * 13.0) * 3.999);
	float bays = max(half_up(count * m / 6.6), 1.0);
	float bay = floor((i + 0.5) * bays / count);
	float a = half_up(bay * count / bays);
	float b = half_up((bay + 1.0) * count / bays);
	float h = h21(vec2(seed + floor_ * 3.3, bay + 0.5));
	s.set = main_;
	s.from = a;
	s.wide = b - a;
	s.mirrored = h > 0.5;
	if (p.z > 0.5 && h < 0.3 && bays > 1.5 && room_shine[main_].w < 1.5) {
		int small = listed(program, 5, int(h / 0.3 * p.z * 0.999));
		if (room_sets[small].x < 0.5) {
			s.set = small;
		} else if (s.wide > 1.5) {     // two of them
			float mid = half_up((a + b) * 0.5);
			s.set = small;
			s.from = i < mid ? a : mid;
			s.wide = i < mid ? mid - a : b - mid;
		}
	}
	s.hash = t;
	s.pick = with_look(s.set, look, h21(vec2(t * 57.0, s.set == main_ ? 1.0 : bay)));
	s.who = vec2(s.from, floor_);
	s.office = true;
	return s;
}

vec4 picture(vec3 where, vec2 size, vec2 uv, float lod) {
	vec2 edge = 0.6 * exp2(lod) / (size * vec2(1024.0, 512.0));
	return textureLod(rooms, vec3(where.xy + clamp(vec2(uv.x, 1.0 - uv.y), edge, 1.0 - edge) * size, where.z), lod);
}

// What one sees from `at` (m along the room from its left, m over its floor) on the glass into in_dir (right, up, in), in a room of size
// (wide, tall). px = m on the glass that one pixel is, d = how far away one stands. Alpha: how deep in the room that is.
vec4 look_in(int set, float pick, bool mirrored, vec2 at, vec3 in_dir, vec2 size, float px, float d) {
	vec4 r = room_sets[set];
	float n = r.y + clamp(pick, 0.0, r.z - 1.0);
	vec3 where;
	vec2 part;
	float cell = n;
	if (r.x < 0.5) {
		part = vec2(0.5);
		where.xy = vec2(0.0);
	} else if (r.x < 1.5) {
		cell = floor(n / 2.0);
		part = vec2(0.25, 0.5);
		where.xy = vec2((n - cell * 2.0) * 0.25, 0.0);
	} else {
		cell = floor(n / 4.0);
		float k = n - cell * 4.0;
		part = vec2(0.25, 0.25);
		where.xy = vec2(mod(k, 2.0), floor(k / 2.0)) * 0.25;
	}
	where.z = floor(cell / 4.0);
	float q = cell - where.z * 4.0;
	where.xy += vec2(mod(q, 2.0), floor(q / 2.0)) * 0.5;

	vec3 box = vec3(size, r.w);
	vec3 p = vec3(clamp(at / size, 0.002, 0.998), 0.0);
	vec3 v = in_dir / box;
	if (mirrored) {
		p.x = 1.0 - p.x;
		v.x = -v.x;
	}
	v.z = max(v.z, 0.0001);
	vec2 to = mix(p.xy, 1.0 - p.xy, step(0.0, v.xy)) / max(abs(v.xy), vec2(0.0001));
	float out_ = min(min(to.x, to.y), 1.0 / v.z);
	float lod = clamp(log2(max(px * part.y * 512.0 / size.y, 0.001)), 0.0, 5.5);
	vec3 e = p + v * out_;
	vec4 c = picture(where, part, 0.5 + (e.xy - 0.5) * BACK / (BACK + e.z), lod);
	if (d < 60.0) {                    // from close by: what is in the way of that
		int steps = d < 22.0 ? 14 : 7;
		float was = 0.0;
		float gap = 0.0;
		for (int k = 1; k <= steps; k++) {
			float t = float(k) / float(steps);
			e = p + v * out_ * t;
			c = picture(where, part, 0.5 + (e.xy - 0.5) * BACK / (BACK + e.z), lod);
			float now = e.z - c.a;
			if (now > 0.0) {
				// Halve the last step until the furniture has edges instead of terraces.
				float far_ = t;
				float over = now;
				for (int j = 0; j < (d < 22.0 ? 4 : 1); j++) {
					t = mix(was, far_, clamp(gap / max(gap + over, 0.0001), 0.15, 0.85));
					e = p + v * out_ * t;
					c = picture(where, part, 0.5 + (e.xy - 0.5) * BACK / (BACK + e.z), lod);
					now = e.z - c.a;
					if (now > 0.0) {
						far_ = t;
						over = now;
					} else {
						was = t;
						gap = -now;
					}
				}
				break;
			}
			was = t;
			gap = -now;
		}
	}
	c.a = e.z;
	return c;
}
