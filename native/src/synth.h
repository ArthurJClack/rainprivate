// The sound sim's DSP, plain C++ (no Godot types): every generated sound in the game is one Voice.
// A Voice makes a mono signal from a handful of physical parameters (engine speed and load, tire
// slip, air speed...), then carries it to the listener: propagation delay (so doppler and arrival
// time are real), distance and air loss, occlusion / cabin low-pass, and a stereo or binaural
// (head model) output. Godot side: synth_register.cpp. Game side: res://src/audio/.
//
// The engine voice's signal chain (jitter filter, dc filter, derivative mix, air noise riding on
// the flow, convolution with a recorded exhaust impulse response, leveller) is ported from Engine
// Simulator's synthesizer (github.com/ange-yaghi/engine-sim, MIT, see native/THIRD_PARTY.md). What
// feeds it is ours: instead of that program's full gas simulation, each cylinder fires a blowdown
// pulse at its own crank angle down its own header length.
#pragma once

#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>

#include "ext_audio.h"

namespace sbr {

constexpr int SYNTH_ABI = 13;
constexpr int N_PARAMS = 64;
constexpr int MAX_CYL = 16;
constexpr int MAX_CONFIG = 8 + MAX_CYL * 4;
// Pulse tables (set_pulses): each cylinder's exhaust pulse over the cycle (or one for all of them),
// recorded out of Engine Simulator at a grid of rpm x throttle (tools/engine_sim_renderer --pulses).
constexpr int PT_BINS = 512;
constexpr int PT_MAX_RPM = 32;
constexpr int PT_MAX_THR = 4;

// Kinds of voice.
enum { K_ENGINE = 0, K_TIRE = 1, K_WIND = 2, K_TURBO = 3, K_GEAR = 4, K_HITS = 5, K_CHASSIS = 6, K_AMBIENT = 7 };

// Parameters every voice has (how it reaches the listener).
enum {
	P_GAIN = 0, // linear
	P_AZ = 1, // rad, 0 = ahead, + = to the right
	P_EL = 2, // rad, + = above
	P_DIST = 3, // m
	P_MODE = 4, // 0 = centre (no direction), 1 = stereo pan, 2 = binaural
	P_LP_HZ = 5, // occlusion / cabin low-pass; >= 20000 = open
	P_REF_DIST = 6, // m: full level inside this, 1/d outside
	P_WIDTH = 7, // 0 = a point, 1 = all round you (inside the car)
	P_DELAY = 8, // 1 = propagation delay on (doppler)
	P_LOWCUT = 9, // Hz, high-pass (what a wall doesn't carry is set with P_LP_HZ; this is thin sources)
	// The ground between the voice and the ears: the bounce off the road arrives a little later than
	// the straight line and combs with it (the phasey whoosh of a car going past). P_GROUND = how
	// much further the bounce travels, m (0 = none), P_GROUND_G = how much of it comes back.
	P_GROUND = 10,
	P_GROUND_G = 11,
	// The owner's dials on the generated effects (sound_mix.gd; not the engine): P_PITCH scales the
	// sizes that set a sound's pitches (a tire's carcass and tread, the gaps the wind blows over, a
	// turbo's wheel, a gear's teeth, a panel), P_TONE how much top end its source makes (x corner
	// frequencies / its hiss). Both multipliers; 0 = not set = 1.
	P_PITCH = 12,
	P_TONE = 13,
	P_KIND0 = 16, // first parameter of the kind's own
};

// Engine.
enum {
	// The exhaust's real pipe sizes (the car's own geometry, src/audio/exhaust_geo.gd), inside
	// diameters in m, 0 = not given (the old guesses from the engine's size). E_PIPE_D = the main
	// pipe, as one pipe with the area of all of them (a dual system: d x sqrt(2)): the gas goes
	// down it at flow / area, which is what the rush is made of. E_PRIM_D = one header primary.
	// Thin pipes lose more of the top end to their walls (the loss goes with 1 / diameter).
	E_PIPE_D = 14, E_PRIM_D = 15,
	E_RPM = 16, E_LOAD = 17, E_THROTTLE = 18, E_RUNNING = 19, E_CUT = 20, E_PART = 21, E_POP = 22, E_LUMPY = 23,
	E_REDLINE = 24, E_DYN = 25, E_MISFIRE = 26, E_TURBO = 27, E_JITTER = 28, E_AIRNOISE = 29, E_DFMIX = 30,
	E_CONV = 31, E_IDLE = 32, E_OPEN = 33,
	// Pipes (the engine tuner, src/tools/engine_tuner): the flow out of each bank goes down a header,
	// a collector, a muffler chamber and a tailpipe, each a delay line as long as the round trip of
	// sound in it, ringing back with its own reflection. E_PIPE = how much of it (0 = off: the
	// voice as it always was). Lengths in metres, reflections -0.95..0.95.
	E_PIPE = 34, E_HDR_LEN = 35, E_HDR_REFL = 36, E_COL_LEN = 37, E_COL_REFL = 38, E_CHAMBER_LEN = 39,
	E_CHAMBER_GAIN = 40, E_MUFFLE = 41, E_TAIL_LEN = 42, E_TAIL_REFL = 43, E_DRIFT = 44,
	// Heat (exhaust_heat.gd): how hot the gas in each length of pipe is, 0 = cold .. 1 = flat out,
	// 0.5 = where the lengths were tuned. Sound is faster in hot gas, so a hot pipe rings higher
	// and brighter than the same pipe cold.
	E_HEAT_HDR = 45, E_HEAT_COL = 46, E_HEAT_CHAMBER = 47, E_HEAT_TAIL = 48,
	// Pops (E_POP = how often, per firing on the overrun) come in sizes: 0 = all crackle, 1 = bangs.
	E_BANG = 49,
	// How hard the wave steepens on its way down an open pipe (0 = a quiet, muffled system): the
	// tearing top end of a loud exhaust at full load. Grows by itself with the load.
	E_STEEP = 50,
	// The rest of the system. E_RES_HZ / E_RES_DEPTH: the resonator the maker tuned to the cruise
	// drone (a notch; 0 = none, a "res delete"). E_CHAMBERED: a chambered box's hollow tone (the
	// expansion chamber cancels at odd multiples of c / 4L). E_XMIX / E_HMIX: duals joined by an
	// X-pipe (the banks mix: smoother, higher) or an H-pipe (only the low end balances).
	// E_BANG_AT: where the pops light, 0 = in the header (anti-lag: a crack through the whole
	// system) .. 1 = behind the muffler (a thud). E_BANG_TONE: 0 dull .. 1 sharp. E_CRACKLE: how
	// many little cracks trail each bang.
	E_RES_HZ = 51, E_RES_DEPTH = 52, E_CHAMBERED = 53, E_XMIX = 54, E_HMIX = 55, E_BANG_AT = 56, E_BANG_TONE = 57,
	E_CRACKLE = 58,
	// E_MODEL: which engine the voice is. 0 = the layered one (recorded pulses, recorded pipe
	// responses, the pipes on top). 1 = the simple one (gen_engine_k): nothing recorded, each
	// cylinder's pressure let out through its own header pipe, then collector, muffler, tailpipe.
	// E_HICAM: revs where the big cam lobe comes in (0 = no such cam). E_BODY: how much of the low
	// body under the exhaust (1 = normal).
	// E_LOD: 1 = the cheap version of the simple engine (one header a bank).
	E_MODEL = 59, E_HICAM = 60, E_BODY = 61, E_LOD = 62,
};
enum { PART_EXHAUST = 0, PART_INTAKE = 1, PART_BLOCK = 2 };
// Engine config (set_config): [0] cycle degrees (720, rotary 360... per shaft turn x fires), [1]
// cylinders, [2] litres per cylinder, [3] true duals 0/1, [4] impulse response index, [5] impulse
// response taps, [6] diesel 0/1, [7] spare, then per cylinder: fire angle (deg), bank, header
// delay (ms), gain.
enum { C_CYCLE = 0, C_NCYL = 1, C_LITRES = 2, C_DUAL = 3, C_IR = 4, C_IR_LEN = 5, C_DIESEL = 6, C_CYL0 = 8 };

// Tire.
enum { T_SPEED = 16, T_SLIP = 17, T_LOAD = 18, T_HARD = 19, T_GRAVEL = 20, T_SOFT = 21, T_WET = 22, T_PITCH = 23, T_ROUGH = 24, T_SNOW = 25, T_GRAIN = 26, T_SPIN = 27 };
// Wind.
enum { W_SPEED = 16, W_OPEN = 17, W_YAW = 18, W_WHISTLE = 19 };
// Turbo. Triggers: 0 = blow-off vent, 1 = compressor flutter.
// U_WG: exhaust going round the turbine through the wastegate (opening x exhaust flow, 0..1.5).
// U_DUMP: 0 = the gate's pipe rejoins the downpipe (internal / plumbed back), 1 = it dumps to the
// air (a screamer pipe).
enum { U_SHAFT = 16, U_BOOST = 17, U_FLOW = 18, U_SIZE = 19, U_WG = 20, U_DUMP = 21 };
// Gears.
// G_OUT_HZ: the box's output shaft, turns a second. G_PROP_HZ: the prop shaft's (0 = the car has none).
enum { G_MESH_HZ = 16, G_SHAFT_HZ = 17, G_LOAD = 18, G_STRAIGHT = 19, G_DIFF_HZ = 20, G_OUT_HZ = 21, G_PROP_HZ = 22 };
// Hits. Triggers: material (below), strength 0..1+, size (pitch divider, 1 = normal).
enum { H_STONE_RATE = 16, H_STONE_ENERGY = 17, H_RATTLE = 18 };
// Chassis: the rest of what a car does (one voice): brakes, water, the fuel pump, horn, siren, and
// things that stick and let go. Triggers: 0 = a splash (strength, size: deeper / wider = longer and
// lower), 1 = something sticking and letting go (strength, pitch: 1 = a bush creaking, lower = a
// tire twisting on the road).
// X_RUB: pad friction power 0..1 (brake torque x disc speed). X_ROTOR: the disc's rubbing speed,
// m/s. X_SQUEAL: 0..1, how much the pads stick-slip. X_SQ_HZ: the disc's mode they excite.
// X_CHURN: 0..1 tires ploughing water. X_PUMP: 0..1, X_PUMP_HZ: the fuel pump's vane rate.
// X_HORN: 0 / 1, X_HORN_HZ: its low note. X_SIREN: 0 / 1.
// X_PITCH0.. / X_TONE0..: the owner's dials per part (brakes, water, pump, creaks, horn + siren),
// multipliers, 0 = 1.
// X_ABS: 0..1 the ABS pump motor running (the modulator's valve ticks are hits, from the game).
enum { X_RUB = 16, X_ROTOR = 17, X_SQUEAL = 18, X_SQ_HZ = 19, X_CHURN = 20, X_PUMP = 21, X_PUMP_HZ = 22, X_HORN = 23, X_HORN_HZ = 24, X_SIREN = 25, X_PITCH0 = 26, X_TONE0 = 31, X_ABS = 36 };
// Ambience: the world round the listener (one voice, src/audio/ambience.gd). A_WIND: the wind
// where you are, m/s. A_TREES: 0..1 forest round you (leaves and branches in that wind). A_OPEN:
// 0..1 open grass / fields (a soft hiss in the wind). A_BIRDS: 0..1 birdsong (day, woods, dry).
// A_INSECTS: 0..1 crickets (warm dusk / night, grass). A_TEMP: air temperature, C (a cricket
// chirps faster in warm air: Dolbear's law).
enum { A_WIND = 16, A_TREES = 17, A_OPEN = 18, A_BIRDS = 19, A_INSECTS = 20, A_TEMP = 21 };
enum { M_PANEL = 0, M_PING = 1, M_PLASTIC = 2, M_GLASS = 3, M_WOOD = 4, M_ROCK = 5, M_DIRT = 6, M_CLUNK = 7, M_TICK = 8, M_SHUNT = 9, M_COUNT = 10 };

struct Event {
	float type, a, b;
};

// What the game thread writes and the audio thread reads. Floats are atomics; the engine's config
// and the trigger queue are handed over without locks (a version counter and a one-writer ring).
// Recorded tire sounds the tire voice can be built from (T_GRAIN): mono, the voice's own rate,
// levelled to GRAIN_RMS. One bank for the whole game, set before the tires play.
enum { GB_ROLL = 0, GB_SOFT = 1, GB_SQUEAL = 2, GB_SPIN = 3, GB_COUNT = 4 };
struct GrainData {
	std::vector<float> d;
	std::vector<int> start; // where each recording begins in d (a voice keeps to one of them)
};
typedef const GrainData *GrainSrc; // never freed once set (a voice may be reading it)
void set_grain_bank(int slot, const float *data, int n, const int *starts, int ns);
GrainSrc grain_bank(int slot);
struct GrainLayer {
	float pos[3], rate[3], ph[3];
	bool live;
};

struct Shared {
	std::atomic<float> p[N_PARAMS];
	std::atomic<int> config_version{ 0 };
	std::atomic<int> config_busy{ 0 };
	float config[MAX_CONFIG];
	int config_n = 0;
	// Engine Simulator itself, when it is running for this car (ext_audio.h): played instead of the
	// voice's own exhaust while it keeps up.
	std::atomic<ExtAudio *> ext{ nullptr };
	std::atomic<int> pulse_version{ 0 };
	std::atomic<int> pulse_busy{ 0 };
	std::vector<float> pulse; // [cylinder][rpm][throttle][PT_BINS]
	float pulse_rpm[PT_MAX_RPM];
	float pulse_thr[PT_MAX_THR];
	int pulse_nr = 0, pulse_nt = 0, pulse_nc = 0;
	Event events[32];
	std::atomic<unsigned> ev_w{ 0 };
	std::atomic<unsigned> ev_r{ 0 };

	Shared() {
		for (int i = 0; i < N_PARAMS; i++) {
			p[i].store(0.0f);
		}
		p[P_GAIN].store(1.0f);
		p[P_LP_HZ].store(22000.0f);
		p[P_REF_DIST].store(3.0f);
		for (int i = E_HEAT_HDR; i <= E_HEAT_TAIL; i++) {
			p[i].store(0.5f);
		}
		p[E_BANG_TONE].store(0.5f);
		memset(config, 0, sizeof(config));
	}
	void set_config(const float *c, int n) {
		config_busy.store(1);
		config_n = n < MAX_CONFIG ? n : MAX_CONFIG;
		memcpy(config, c, sizeof(float) * config_n);
		config_busy.store(0);
		config_version.fetch_add(1);
	}
	// Set once, before the voice plays (the audio thread takes its own copy).
	void set_pulses(const float *data, int n, const float *rpm, int nr, const float *thr, int nt) {
		const int per = nr * nt * PT_BINS;
		if (nr < 1 || nt < 1 || nr > PT_MAX_RPM || nt > PT_MAX_THR || n < per || n % per != 0 || n / per > MAX_CYL) {
			return;
		}
		pulse_busy.store(1);
		pulse.assign(data, data + n);
		memcpy(pulse_rpm, rpm, sizeof(float) * nr);
		memcpy(pulse_thr, thr, sizeof(float) * nt);
		pulse_nr = nr;
		pulse_nt = nt;
		pulse_nc = n / per;
		pulse_busy.store(0);
		pulse_version.fetch_add(1);
	}
	void trigger(float type, float a, float b) {
		unsigned w = ev_w.load();
		if (w - ev_r.load() >= 32) {
			return;
		}
		events[w & 31] = { type, a, b };
		ev_w.store(w + 1);
	}
};

struct Rng {
	uint32_t s = 0x1234567u;
	inline uint32_t next() {
		s ^= s << 13;
		s ^= s >> 17;
		s ^= s << 5;
		return s;
	}
	inline float uni() { return (next() >> 8) * (1.0f / 16777216.0f); } // 0..1
	inline float bi() { return uni() * 2.0f - 1.0f; } // -1..1
};

// Pink noise (Paul Kellet's filter): equal energy per octave, which is what wind and a rolling
// tire are made of. White noise through the same filters is the hiss that gives a synth away.
struct Pink {
	float b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0;
	inline float next(float w) {
		b0 = 0.99886f * b0 + 0.0555179f * w;
		b1 = 0.99332f * b1 + 0.0750759f * w;
		b2 = 0.96900f * b2 + 0.1538520f * w;
		b3 = 0.86650f * b3 + 0.3104856f * w;
		b4 = 0.55000f * b4 + 0.5329522f * w;
		b5 = -0.7616f * b5 - 0.0168980f * w;
		const float y = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + 0.5362f * w) * 0.11f;
		b6 = 0.115926f * w;
		return y;
	}
};

// A length of pipe: a pulse goes in, comes back off the far end (open end: inverted, a closed
// chamber: the same way up) a round trip later, a bit duller each time (wall loss). Fractional
// delay so a length can glide without zipper noise.
template <int TUBE_LEN> struct TubeT {
	float buf[TUBE_LEN];
	int w = 0;
	float d = 32.0f, d_t = 32.0f, r = 0.0f, lpk = 0.5f, lp = 0.0f;
	TubeT() { memset(buf, 0, sizeof(buf)); }
	inline void set(float delay, float refl, float k) {
		d_t = delay < 2.0f ? 2.0f : (delay > (float)(TUBE_LEN - 4) ? (float)(TUBE_LEN - 4) : delay);
		r = refl;
		lpk = k;
	}
	inline float process(float x, float stretch) {
		// (A long pipe, cold, stretched by the drift: never past the end of the line, where the
		// read would wrap round to a few samples.)
		float dd = d_t * stretch;
		dd = dd > (float)(TUBE_LEN - 4) ? (float)(TUBE_LEN - 4) : dd;
		d += (dd - d) * 0.0005f;
		float rd = (float)w - d;
		while (rd < 0.0f) {
			rd += (float)TUBE_LEN;
		}
		int i0 = (int)rd;
		float f = rd - (float)i0;
		float y = buf[i0 & (TUBE_LEN - 1)] * (1.0f - f) + buf[(i0 + 1) & (TUBE_LEN - 1)] * f;
		lp += (y - lp) * lpk;
		float o = x + r * lp;
		if (!(o > -1e6f && o < 1e6f)) {
			o = 0.0f; // (never let a ringing pipe blow up the voice)
			memset(buf, 0, sizeof(buf));
			lp = 0.0f;
		}
		buf[w] = o;
		w = (w + 1) & (TUBE_LEN - 1);
		return o;
	}
	// The same pipe heard at its far end, properly: the loop is the round trip (`d`), what comes out
	// of the far end left the near one half of that ago (one length of pipe), plus `extra` samples of
	// plain pipe before it (a runner that is longer than the others without ringing any lower).
	inline float far_end(float x, float stretch, float extra) {
		float dd = d_t * stretch;
		dd = dd > (float)(TUBE_LEN - 4) ? (float)(TUBE_LEN - 4) : dd;
		d += (dd - d) * 0.0005f;
		float rd = (float)w - d;
		while (rd < 0.0f) {
			rd += (float)TUBE_LEN;
		}
		int i0 = (int)rd;
		float f = rd - (float)i0;
		float y = buf[i0 & (TUBE_LEN - 1)] * (1.0f - f) + buf[(i0 + 1) & (TUBE_LEN - 1)] * f;
		lp += (y - lp) * lpk;
		float o = x + r * lp;
		if (!(o > -1e6f && o < 1e6f)) {
			o = 0.0f;
			memset(buf, 0, sizeof(buf));
			lp = 0.0f;
		}
		buf[w] = o;
		float t = d * 0.5f + extra;
		t = t > (float)(TUBE_LEN - 4) ? (float)(TUBE_LEN - 4) : t;
		float rt = (float)w - t;
		if (rt < 0.0f) {
			rt += (float)TUBE_LEN;
		}
		i0 = (int)rt;
		f = rt - (float)i0;
		const float out = buf[i0 & (TUBE_LEN - 1)] * (1.0f - f) + buf[(i0 + 1) & (TUBE_LEN - 1)] * f;
		w = (w + 1) & (TUBE_LEN - 1);
		return out;
	}
	// The same pipe heard at its far end: what went in, one trip later (with its echoes).
	inline float through(float x, float stretch) {
		// (A long pipe, cold, stretched by the drift: never past the end of the line, where the
		// read would wrap round to a few samples.)
		float dd = d_t * stretch;
		dd = dd > (float)(TUBE_LEN - 4) ? (float)(TUBE_LEN - 4) : dd;
		d += (dd - d) * 0.0005f;
		float rd = (float)w - d;
		while (rd < 0.0f) {
			rd += (float)TUBE_LEN;
		}
		int i0 = (int)rd;
		float f = rd - (float)i0;
		float y = buf[i0 & (TUBE_LEN - 1)] * (1.0f - f) + buf[(i0 + 1) & (TUBE_LEN - 1)] * f;
		lp += (y - lp) * lpk;
		float o = x + r * lp;
		if (!(o > -1e6f && o < 1e6f)) {
			o = 0.0f;
			y = 0.0f;
			memset(buf, 0, sizeof(buf));
			lp = 0.0f;
		}
		buf[w] = o;
		w = (w + 1) & (TUBE_LEN - 1);
		return y;
	}
};

typedef TubeT<2048> Tube;
typedef TubeT<512> ShortTube; // a header pipe: up to 1.8 m

// Fuel going off in the pipe (the simple engine): a handful of pressure bumps close together, each
// a fast rise and a slower fall with a little hiss on top.
struct KBang {
	bool on;
	int t, n, end, bank;
	int at[6];
	float amp[6], kr[6], kf[6], vr[6], vf[6], vh[6], kh[6], hiss[6];
	float lit, size;
};
constexpr int K_BANGS = 8;

struct OnePole {
	float z = 0.0f, a = 1.0f;
	inline void set(float hz, float sr) {
		float x = 1.0f - std::exp(-6.2831853f * hz / sr);
		a = x > 1.0f ? 1.0f : x;
	}
	inline float lp(float x) {
		z += a * (x - z);
		return z;
	}
	inline float hp(float x) { return x - lp(x); }
};

// Fourth order Butterworth low-pass, the one Engine Simulator puts on the exhaust signal before
// its audio chain (butterworth_low_pass_filter.h there).
struct Butter4 {
	float x[4] = { 0, 0, 0, 0 }, y[4] = { 0, 0, 0, 0 };
	float a0 = 1.0f, a1 = 0.0f, a2 = 0.0f, a3 = 0.0f, a4 = 0.0f, f4 = 0.0f;
	inline void set(float hz, float sr) {
		const float f = std::tan(3.14159265f * hz / sr);
		const float f2 = f * f, f3 = f2 * f;
		f4 = f2 * f2;
		const float m = -2.0f * std::cos(5.0f * 3.14159265f / 8.0f);
		const float n = -2.0f * std::cos(7.0f * 3.14159265f / 8.0f);
		a0 = 1.0f + (m + n) * f + (2.0f + n * m) * f2 + (m + n) * f3 + f4;
		a1 = (-4.0f - 2.0f * (n + m) * f + 2.0f * (m + n) * f3 + 4.0f * f4) / a0;
		a2 = (6.0f - 2.0f * (2.0f + m * n) * f2 + 6.0f * f4) / a0;
		a3 = (-4.0f + 2.0f * (m + n) * f - 2.0f * (m + n) * f3 + 4.0f * f4) / a0;
		a4 = (1.0f - (n + m) * f + (2.0f + m * n) * f2 - (m + n) * f3 + f4) / a0;
	}
	inline float lp(float s) {
		float v = f4 / a0 * (s + 4.0f * x[0] + 6.0f * x[1] + 4.0f * x[2] + x[3]) - a1 * y[0] - a2 * y[1] - a3 * y[2] - a4 * y[3];
		if (!(v > -1e15f && v < 1e15f)) {
			v = 0.0f;
		}
		x[3] = x[2]; x[2] = x[1]; x[1] = x[0]; x[0] = s;
		y[3] = y[2]; y[2] = y[1]; y[1] = y[0]; y[0] = v + 1e-20f;
		return v;
	}
};

// State-variable filter (Chamberlin, 2x oversampled): band / low / high out of one.
struct Svf {
	float lo = 0.0f, bd = 0.0f, f = 0.1f, q = 0.5f;
	inline void set(float hz, float Q, float sr) {
		float w = hz / (sr * 2.0f);
		if (w > 0.22f) {
			w = 0.22f;
		}
		f = 2.0f * std::sin(3.14159265f * w);
		q = 1.0f / (Q < 0.3f ? 0.3f : Q);
	}
	inline float band(float x) {
		float hi = 0.0f;
		for (int i = 0; i < 2; i++) {
			lo += f * bd;
			hi = x - lo - q * bd;
			bd += f * hi;
		}
		return bd;
	}
	inline float low(float x) {
		band(x);
		return lo;
	}
	inline float high(float x) {
		float hi = 0.0f;
		for (int i = 0; i < 2; i++) {
			lo += f * bd;
			hi = x - lo - q * bd;
			bd += f * hi;
		}
		return hi;
	}
};

// A struck resonance: a decaying sine.
struct Mode {
	float y1 = 0.0f, y2 = 0.0f, c = 0.0f, r2 = 0.0f, g = 0.0f;
	inline void set(float hz, float decay_s, float sr) {
		float r = std::exp(-1.0f / (decay_s * sr));
		c = 2.0f * r * std::cos(6.2831853f * hz / sr);
		r2 = r * r;
		g = std::sin(6.2831853f * hz / sr);
	}
	inline void hit(float a) { y1 += a * g; }
	inline float tick() {
		float y = c * y1 - r2 * y2;
		y2 = y1;
		y1 = y;
		return y;
	}
};

constexpr int FIR_MAX = 2048;
constexpr int PROP_LEN = 32768; // propagation delay line (0.74 s at 44.1 kHz = 255 m)
constexpr int SCHED_LEN = 1024;

struct Hit {
	Mode m[5];
	int n = 0;
	float noise = 0.0f, noise_d = 0.0f, life = 0.0f;
	Svf nf;
};

class Voice {
public:
	int kind = K_ENGINE;
	float sr = 44100.0f;
	Rng rng;

	void init(int p_kind, float p_sr, uint32_t seed);
	// Interleaved stereo out.
	void mix(Shared &sh, float *out, int frames);

private:
	// --- to the listener
	float prop[PROP_LEN];
	int prop_w = 0;
	float d_delay = 0.0f, d_gain = 0.0f, d_gl = 0.7f, d_gr = 0.7f, d_itd = 0.0f, d_shadow_l = 1.0f, d_shadow_r = 1.0f, d_ground = 0.0f, d_gz = 0.0f;
	OnePole occ1, occ2, ear_l, ear_r, lowcut;
	float itd_l[64], itd_r[64];
	int itd_w = 0;
	bool first = true;
	int cfg_seen = -1;

	// --- engine
	float e_cfg[MAX_CONFIG];
	int e_ncyl = 4;
	float e_cycle = 720.0f;
	float e_theta = 0.0f, e_rpm = 0.0f, e_load = 0.0f, e_thr = 0.0f;
	float e_sched[2][SCHED_LEN];
	int e_sw = 0;
	float e_blow[2] = { 0, 0 }, e_noise_env = 0.0f;
	float e_cyl_amp[MAX_CYL];
	// Recorded pulses: this voice's copy, and the one cycle blended for the revs and throttle now.
	std::vector<float> e_pulse;
	float e_prpm[PT_MAX_RPM], e_pthr[PT_MAX_THR];
	int e_pnr = 0, e_pnt = 0, e_pnc = 0, pulse_seen = 0;
	float e_pcur[MAX_CYL][PT_BINS + 1];
	float e_cyl_cur[MAX_CYL];
	void load_pulses(Shared &sh);
	float e_xmix = 0.0f, e_xpeak = 0.0f, e_xatt = 1.0f, e_xlast = 0.0f;
	// Level with recorded pulses: how loud each table is (so the gain follows what the engine is
	// asked to do, not what just came out), and a slow trim on top for the chain's own gain.
	float e_plev[PT_MAX_RPM * PT_MAX_THR];
	float e_plev_max = 1.0f, e_exp = 1.0f;
	bool e_plev_ok = false;
	struct Trim {
		float sq = 0.0f, att = 0.0f, sum = 0.0f;
		int age = 0;
		void reset() {
			sq = att = sum = 0.0f;
			age = 0;
		}
		// `n`: the signal over its expected level; `learn`: only while it is running clean.
		inline float step(float n, bool learn, int warm, float k_fast, float k_slow) {
			if (learn) {
				if (age < warm) {
					sum += n * n;
					if (++age == warm) {
						sq = sum / (float)warm;
						att = 0.19f / std::sqrt(sq + 1e-20f);
					}
					return 0.0f;
				}
				sq += (n * n - sq) * (age < warm * 7 ? k_fast : k_slow);
				if (age < warm * 7) {
					age++;
				}
				att += (0.19f / std::sqrt(sq + 1e-20f) - att) * 0.0005f;
			}
			return att;
		}
	} e_trim, e_xtrim;
	void pulse_levels();
	bool e_xstarved = true;
	OnePole e_aa[2], e_dc[2], e_air, e_jn[2];
	Butter4 e_bw[2], e_airbw;
	float e_hist[2][16];
	int e_hoff = 0;
	float e_prev[2] = { 0, 0 };
	float fir[FIR_MAX];
	int fir_n = 0;
	float fir_buf[2][FIR_MAX * 2];
	int fir_w = 0;
	float e_peak = 0.1f, e_att = 1.0f;
	float e_lope = 0.0f;
	bool e_skip_next = false;
	Svf e_plenum, e_runner, e_rush, e_blk1, e_blk2, e_blk3, e_tickf;
	Mode e_m1, e_m2, e_m3;
	float e_tick_env = 0.0f, e_alt_ph = 0.0f;
	float e_pop_env = 0.0f;
	OnePole e_pop_lp;
	// Pipes (E_PIPE): per bank header -> collector -> chamber -> tailpipe.
	Tube e_hdr[2], e_col[2], e_cham[2], e_tail[2];
	float e_mufz[2] = { 0, 0 }, e_mufz2[2] = { 0, 0 };
	float e_chh[2][1024];
	int e_chw = 0;
	float e_hlp[2] = { 0, 0 }, e_ck_left[2] = { 0, 0 }, e_ck_wait[2] = { 0, 0 };
	Svf e_res[2];
	float e_sthist[2][512];
	int e_stw = 0;
	float e_stpk[2] = { 1e-6f, 1e-6f }, e_stlp[2] = { 0, 0 }, e_dir[2] = { 0, 0 };
	float e_drift_a = 0.0f, e_drift_b = 0.0f;
	// Bangs: unburnt fuel going off in the pipe. Each one lands a few ms after its cylinder as a
	// pressure spike and a burst of noise in that bank's flow, so the pipes ring with it.
	float e_bsched[2][SCHED_LEN];
	float e_bspike[2] = { 0, 0 }, e_bnoise[2] = { 0, 0 }, e_bnd[2] = { 0.99f, 0.99f };
	OnePole e_blp[2];

	// The simple engine (E_MODEL 1, gen_engine_k).
	void gen_engine_k(Shared &sh, float *mono, int n);
	void k_bang(float size, float amp, int delay, float pitch, float crack, float bright);
	ShortTube k_hdr[MAX_CYL];
	Tube k_col[2], k_mt[2], k_tail[2], k_intube;
	float k_prev[MAX_CYL], k_p0[MAX_CYL], k_pe[MAX_CYL], k_crack[MAX_CYL], k_jit[MAX_CYL], k_wet[MAX_CYL];
	float k_muflp[2], k_cprev[2], k_air[2], k_rad[2], k_turbo[2], k_poplp[2];
	float k_charge, k_plenum, k_hunt, k_huff, k_tick, k_blk, k_inlp, k_cluster, k_thump, k_thump_f, k_thump_ph;
	float k_dcx, k_dcy, k_drift_ph;
	int k_refr;
	bool k_hi, k_live;
	Svf k_body1, k_body2;
	float k_bprev, k_fn_lo, k_fn_hi; // the body's radiation, the gas rush
	float k_mp[2], k_mpk[2]; // each bank's manifold: the pressure in it now, and what it peaks at
	// The rest of the system on the simple engine: resonator, chambered box, X / H pipe, pops that
	// light behind the muffler.
	Svf k_res[2];
	float k_chh[2][1024];
	int k_chw;
	float k_xlp[2], k_ptail[2];
	KBang k_bangs[K_BANGS];

	// --- tire
	Svf t_road, t_tread, t_scrub, t_sq1, t_sq2, t_grain, t_hiss;
	OnePole t_rumble, t_soft;
	Pink t_pink;
	Svf t_roll, t_crunch;
	float t_hum = 0.0f, t_cenv = 0.0f, t_cw = 0.0f, t_wk = 0.0f;
	float t_ph = 0.0f, t_wander = 0.0f, t_genv = 0.0f, t_gamp = 0.0f, t_sq = 0.0f, t_speed = 0.0f, t_slip = 0.0f, t_load = 0.0f;
	int t_block = 0;
	GrainSrc t_src[GB_COUNT];
	int t_lo[GB_COUNT], t_hi[GB_COUNT];
	GrainLayer t_gl[GB_COUNT];
	float t_gamp4[GB_COUNT] = { 0, 0, 0, 0 }, t_spin = 0.0f;
	float grain_layer(int slot, float rate, float len_s);
	void gen_tire_grains(Shared &sh, float *mono, int n);

	// --- wind
	Svf w_body, w_whistle, w_whistle2;
	OnePole w_low, w_gust;
	float w_speed = 0.0f, w_buf_ph = 0.0f;
	Pink w_pink;
	Svf w_lo, w_mid, w_hi, w_glass;
	float w_k0 = 0.0f, w_k1 = 0.0f, w_k2 = 0.0f, w_ka = 0.0f, w_gustv = 0.0f, w_rum = 0.0f, w_lp = 0.0f;
	int w_n = 0;

	// --- turbo
	Svf u_hiss, u_flut, u_vent, u_wgf;
	float u_ph = 0.0f, u_shaft = 0.0f, u_vent_env = 0.0f, u_flut_env = 0.0f, u_flut_ph = 0.0f, u_flut_rate = 22.0f, u_fm = 0.0f;
	float u_wgv, u_wg_am, u_wg_amt;
	OnePole u_wg_lp;

	// --- gears
	float g_ph = 0.0f, g_sh = 0.0f, g_dph = 0.0f, g_mesh = 0.0f, g_load = 0.0f, g_diff = 0.0f;
	Svf g_case, g_nz, g_c1, g_c2;
	float g_sho, g_ph2, g_phin, g_wob, g_am, g_clp, g_pph;
	float g_comb[256];
	int g_ci, g_n;

	// --- hits
	Hit hits[10];
	int hit_next = 0;
	float h_stone_wait = 0.0f, h_rattle_wait = 0.0f;
	float h_tone = 1.0f; // P_TONE as the last block read it

	// --- chassis
	Svf x_rub, x_sq1, x_sq2, x_churn, x_splash, x_horn, x_siren, x_creak, x_pumpf;
	Pink x_pink;
	float x_rubv, x_sqv, x_churnv, x_cw, x_spl, x_spl_d, x_spl_hz, x_spl_a, x_pump_ph, x_pumpv;
	float x_horn_ph[2], x_hornv, x_siren_ph, x_sirenv, x_siren_t, x_siren_lfo;
	float x_ck, x_ck_rate, x_ck_ph, x_ck_hz, x_ck_pulse;
	int x_n;
	Svf x_absf;
	float x_absv, x_absph;

	// --- ambience
	struct Bird {
		int notes;
		float t, dur, gap, f0, f1, amp, ph;
		bool rest;
	};
	Svf a_leaf, a_branch, a_grass, a_floor;
	Pink a_pink;
	OnePole a_flut;
	Bird a_bird[2];
	float a_gust, a_gust_t, a_gust_wait, a_bird_wait, a_flv;
	float a_cr_ph[4], a_cr_car[4], a_cr_rate[4], a_cr_amp[4];
	bool a_cr_init;
	int a_n;

	void load_config(Shared &sh);
	void gen_engine(Shared &sh, float *mono, int n);
	void gen_tire(Shared &sh, float *mono, int n);
	void gen_wind(Shared &sh, float *mono, int n);
	void gen_turbo(Shared &sh, float *mono, int n);
	void gen_gear(Shared &sh, float *mono, int n);
	void gen_hits(Shared &sh, float *mono, int n);
	void gen_chassis(Shared &sh, float *mono, int n);
	void gen_ambient(Shared &sh, float *mono, int n);
	void strike(int material, float strength, float size);
	void carry(Shared &sh, const float *mono, float *out, int n);
};

// Early reflections: up to 20 echo taps of the (mono) input, each delayed, filtered and panned.
// The first 12 are what the rays find close by, the rest hillsides and tree lines far off (up to
// ~2.9 s there and back at 44.1 kHz, ~450 m away).
constexpr int REFL_TAPS = 20;
constexpr int REFL_LEN = 131072;
struct ReflShared {
	std::atomic<float> delay[REFL_TAPS]; // seconds
	std::atomic<float> gain[REFL_TAPS];
	std::atomic<float> pan[REFL_TAPS]; // -1..1
	std::atomic<float> lp[REFL_TAPS]; // Hz
	std::atomic<float> wet{ 1.0f };
	ReflShared() {
		for (int i = 0; i < REFL_TAPS; i++) {
			delay[i].store(0.05f);
			gain[i].store(0.0f);
			pan[i].store(0.0f);
			lp[i].store(6000.0f);
		}
	}
};
class Reflections {
public:
	void init(float p_sr);
	// Interleaved stereo in and out (may be the same buffer).
	void process(ReflShared &sh, const float *in, float *out, int frames);

private:
	float sr = 44100.0f;
	float buf[REFL_LEN];
	int w = 0;
	float d[REFL_TAPS], g[REFL_TAPS], pn[REFL_TAPS];
	OnePole f[REFL_TAPS];
	bool first = true;
};

} // namespace sbr
