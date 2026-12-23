// See synth.h. Built with the physics core's flags (no fast-math), so the hot loops that need it
// (the impulse response convolution) are written out with SSE by hand.
#include "synth.h"

#include "ir.gen.h"

#if defined(__aarch64__) || defined(_M_ARM64)
#include <arm_neon.h>   // Apple Silicon Macs: the same loops in NEON (separate mul + add, like the SSE)
#define SBR_NEON 1
#else
#include <emmintrin.h>
#include <xmmintrin.h>
#endif

namespace sbr {

static const float PI = 3.14159265358979f;
static const float TAU = 6.28318530717959f;

static inline float clampf(float x, float a, float b) {
	return x < a ? a : (x > b ? b : x);
}
static inline float smooth(float a, float b, float x) {
	float t = clampf((x - a) / (b - a), 0.0f, 1.0f);
	return t * t * (3.0f - 2.0f * t);
}
static inline float fast_tanh(float x) {
	if (x > 3.0f) {
		return 1.0f;
	}
	if (x < -3.0f) {
		return -1.0f;
	}
	float x2 = x * x;
	return x * (27.0f + x2) / (27.0f + 9.0f * x2);
}

// Denormals off for the length of a mix call (decaying filters would crawl otherwise).
#ifdef SBR_NEON
struct NoDenormals {   // FPCR.FZ (bit 24): flush denormals to zero
	uint64_t old;
	NoDenormals() {
		__asm__ __volatile__("mrs %0, fpcr" : "=r"(old));
		uint64_t v = old | (1ull << 24);
		__asm__ __volatile__("msr fpcr, %0" : : "r"(v));
	}
	~NoDenormals() { __asm__ __volatile__("msr fpcr, %0" : : "r"(old)); }
};
#else
struct NoDenormals {
	unsigned old;
	NoDenormals() {
		old = _mm_getcsr();
		_mm_setcsr(old | 0x8040);
	}
	~NoDenormals() { _mm_setcsr(old); }
};
#endif

static std::atomic<const GrainData *> g_grain[GB_COUNT];

void set_grain_bank(int slot, const float *data, int n, const int *starts, int ns) {
	if (slot < 0 || slot >= GB_COUNT || n < 4096) {
		return;
	}
	GrainData *g = new GrainData();
	g->d.assign(data, data + n);
	for (int i = 0; i < ns; i++) {
		if (starts[i] >= 0 && starts[i] < n - 4096) {
			g->start.push_back(starts[i]);
		}
	}
	if (g->start.empty()) {
		g->start.push_back(0);
	}
	g_grain[slot].store(g);
}

GrainSrc grain_bank(int slot) {
	return slot >= 0 && slot < GB_COUNT ? g_grain[slot].load() : nullptr;
}

void Voice::init(int p_kind, float p_sr, uint32_t seed) {
	// Everything to zero, then the few that aren't.
	Rng keep;
	keep.s = seed ? seed : 0x9E3779B9u;
	{
		// (The one member that owns memory: let go of it before everything is zeroed.)
		std::vector<float> none;
		e_pulse.swap(none);
	}
	memset(static_cast<void *>(this), 0, sizeof(Voice));
	kind = p_kind;
	sr = p_sr;
	rng = keep;
	first = true;
	cfg_seen = -1;
	for (int i = 0; i < GB_COUNT; i++) {
		t_src[i] = p_kind == K_TIRE ? grain_bank(i) : nullptr;
		if (t_src[i]) {
			// One recording per tire: four tires are four different ones, and none changes its voice.
			const int ns = (int)t_src[i]->start.size();
			const int k = (int)(rng.uni() * (float)ns) % ns;
			t_lo[i] = t_src[i]->start[k];
			t_hi[i] = k + 1 < ns ? t_src[i]->start[k + 1] : (int)t_src[i]->d.size();
		}
		for (int g = 0; g < 3; g++) {
			t_gl[i].ph[g] = (float)g / 3.0f + 0.07f * (float)i;
			t_gl[i].rate[g] = 1.0f;
		}
	}
	e_ncyl = 4;
	e_cycle = 720.0f;
	e_cfg[C_CYCLE] = 720.0f;
	e_cfg[C_NCYL] = 4.0f;
	e_cfg[C_LITRES] = 0.5f;
	e_cfg[7] = 0.25f;
	for (int i = 0; i < 4; i++) {
		e_cfg[C_CYL0 + i * 4] = 180.0f * i;
		e_cfg[C_CYL0 + i * 4 + 3] = 1.0f;
	}
	e_peak = 0.01f;
	e_att = 1.0f;
	d_gl = d_gr = 0.7f;
	d_shadow_l = d_shadow_r = 1.0f;
	u_flut_rate = 22.0f;
	for (int i = 0; i < 10; i++) {
		hits[i].nf.f = 0.1f;
		hits[i].nf.q = 0.5f;
	}
	// Filters that never move.
	for (int b = 0; b < 2; b++) {
		e_dc[b].set(10.0f, sr);
		e_jn[b].set(10000.0f, sr);
		e_aa[b].set(1900.0f, sr);
	}
	e_air.set(2000.0f, sr);
	e_pop_lp.set(3200.0f, sr);
	e_blp[0].set(2600.0f, sr);
	e_blp[1].set(2400.0f, sr);
	e_bnd[0] = e_bnd[1] = 0.99f;
	e_rush.set(1300.0f, 0.8f, sr);
	e_tickf.set(3800.0f, 0.7f, sr);
	e_m1.set(520.0f, 0.004f, sr);
	e_m2.set(1150.0f, 0.003f, sr);
	e_m3.set(2400.0f, 0.002f, sr);
	t_rumble.set(120.0f, sr);
	t_soft.set(500.0f, sr);
	t_scrub.set(450.0f, 1.0f, sr);
	t_hiss.set(3200.0f, 0.7f, sr);
	t_road.set(900.0f, 1.2f, sr);
	t_tread.set(400.0f, 6.0f, sr);
	t_grain.set(2500.0f, 2.0f, sr);
	t_sq1.set(700.0f, 12.0f, sr);
	t_sq2.set(2000.0f, 10.0f, sr);
	w_gust.set(0.7f, sr);
	w_low.set(60.0f, sr);
	w_body.set(300.0f, 0.7f, sr);
	w_whistle.set(1500.0f, 25.0f, sr);
	w_whistle2.set(2600.0f, 30.0f, sr);
	u_hiss.set(5000.0f, 0.7f, sr);
	u_flut.set(1100.0f, 1.5f, sr);
	u_vent.set(3000.0f, 1.2f, sr);
	g_case.set(1700.0f, 3.0f, sr);
	if (kind == K_ENGINE) {
		// Default 4 cylinder until a config arrives.
		cfg_seen = -2;
	}
}

void Voice::load_config(Shared &sh) {
	int ver = sh.config_version.load();
	if (ver == cfg_seen) {
		return;
	}
	if (sh.config_busy.load()) {
		return; // being written: next block
	}
	if (sh.config_n >= C_CYL0 + 4) {
		memcpy(e_cfg, sh.config, sizeof(float) * sh.config_n);
		if (sh.config_busy.load() || sh.config_version.load() != ver) {
			return; // changed under us: take it next block
		}
	}
	cfg_seen = ver;
	e_plev_ok = false;
	e_ncyl = (int)clampf(e_cfg[C_NCYL], 1.0f, (float)MAX_CYL);
	e_cycle = clampf(e_cfg[C_CYCLE], 90.0f, 1440.0f);
	if (e_cfg[7] <= 0.0f) {
		e_cfg[7] = 0.25f;
	}
	for (int i = 0; i < MAX_CYL; i++) {
		e_cyl_amp[i] = 0.3f;
	}
	// The exhaust's impulse response: recorded at 44.1 kHz, every other sample at half rate.
	int idx = (int)clampf(e_cfg[C_IR], 0.0f, (float)(IR_COUNT - 1));
	int step = sr < 30000.0f ? 2 : 1;
	int n = (int)clampf(e_cfg[C_IR_LEN], 16.0f, (float)(IR_LEN / step));
	n &= ~3;
	if (n > FIR_MAX) {
		n = FIR_MAX;
	}
	// Some of the recordings have a long quiet run-in before the pulse itself (the "sharp" one's is
	// 11 ms): a short tier cut from the top of the file got the run-in and none of the pulse, which
	// is all bass. Start where the sound starts.
	int lead = 0;
	{
		int pk = 0;
		for (int i = 0; i < IR_LEN; i++) {
			const int a = IR_DATA[idx][i] < 0 ? -IR_DATA[idx][i] : IR_DATA[idx][i];
			pk = a > pk ? a : pk;
		}
		while (lead < IR_LEN - 1 && (IR_DATA[idx][lead] < 0 ? -IR_DATA[idx][lead] : IR_DATA[idx][lead]) * 12 < pk) {
			lead++;
		}
		lead = lead > 6 ? lead - 6 : 0;
		if (lead > IR_LEN - n * step) {
			lead = IR_LEN - n * step;
		}
	}
	float e = 0.0f;
	for (int i = 0; i < n; i++) {
		float v = 0.0f;
		for (int k = 0; k < step; k++) {
			v += (float)IR_DATA[idx][lead + i * step + k];
		}
		// Fade the cut-off end so a short tier doesn't click.
		float t = (float)i / (float)n;
		if (t > 0.75f) {
			v *= 0.5f * (1.0f + std::cos(PI * (t - 0.75f) * 4.0f));
		}
		fir[i] = v;
		e += v * v;
	}
	e = e > 0.0f ? 1.0f / std::sqrt(e) : 0.0f;
	for (int i = 0; i < n; i++) {
		fir[i] *= e;
	}
	fir_n = n;
	fir_w = 0;
	memset(fir_buf, 0, sizeof(fir_buf));
	float litres = clampf(e_cfg[C_LITRES] * (float)e_ncyl, 0.4f, 9.0f);
	float ph = 150.0f * std::pow(2.0f / litres, 0.3f);
	e_plenum.set(ph, 3.0f, sr);
	e_runner.set(ph * 2.9f, 4.0f, sr);
	bool diesel = e_cfg[C_DIESEL] > 0.5f;
	e_m1.set(diesel ? 640.0f : 520.0f, 0.004f, sr);
	e_m2.set(diesel ? 1500.0f : 1150.0f, 0.003f, sr);
}

void Voice::load_pulses(Shared &sh) {
	int ver = sh.pulse_version.load();
	if (ver == pulse_seen || sh.pulse_busy.load()) {
		return;
	}
	e_pulse = sh.pulse;
	e_pnr = sh.pulse_nr;
	e_pnt = sh.pulse_nt;
	e_pnc = sh.pulse_nc;
	memcpy(e_prpm, sh.pulse_rpm, sizeof(e_prpm));
	memcpy(e_pthr, sh.pulse_thr, sizeof(e_pthr));
	if (sh.pulse_busy.load() || sh.pulse_version.load() != ver || (int)e_pulse.size() != e_pnc * e_pnr * e_pnt * PT_BINS) {
		e_pnr = 0; // changed under us: take it next block
		return;
	}
	pulse_seen = ver;
	e_plev_ok = false;
	for (int i = 0; i < MAX_CYL; i++) {
		e_cyl_cur[i] = 0.0f;
	}
}

// How loud each (rpm, throttle) table set is: the cylinders' tables at their own gains, added as
// power. What the level section divides by, so the engine's own ups and downs within a setting
// (a cut cylinder, a misfire, the scatter) stay in the sound.
void Voice::pulse_levels() {
	e_plev_max = 1e-12f;
	for (int k = 0; k < e_pnr * e_pnt; k++) {
		double p = 0.0;
		for (int c = 0; c < e_ncyl; c++) {
			const float *t = &e_pulse[((size_t)(c < e_pnc ? c : e_pnc - 1) * e_pnr * e_pnt + k) * PT_BINS];
			double sq = 0.0;
			for (int i = 0; i < PT_BINS; i++) {
				sq += (double)t[i] * t[i];
			}
			const float g = e_cfg[C_CYL0 + c * 4 + 3];
			p += sq / PT_BINS * g * g;
		}
		e_plev[k] = (float)std::sqrt(p);
		e_plev_max = e_plev[k] > e_plev_max ? e_plev[k] : e_plev_max;
	}
	e_plev_ok = true;
	e_trim.reset();
	e_xtrim.reset();
}

#ifdef SBR_NEON
static inline float fir_dot(const float *h, const float *x, int n) {
	float32x4_t a0 = vdupq_n_f32(0.0f), a1 = vdupq_n_f32(0.0f);
	int i = 0;
	for (; i + 8 <= n; i += 8) {
		a0 = vaddq_f32(a0, vmulq_f32(vld1q_f32(h + i), vld1q_f32(x + i)));
		a1 = vaddq_f32(a1, vmulq_f32(vld1q_f32(h + i + 4), vld1q_f32(x + i + 4)));
	}
	for (; i + 4 <= n; i += 4) {
		a0 = vaddq_f32(a0, vmulq_f32(vld1q_f32(h + i), vld1q_f32(x + i)));
	}
	a0 = vaddq_f32(a0, a1);
	float t[4];
	vst1q_f32(t, a0);
	return t[0] + t[1] + t[2] + t[3];
}
#else
static inline float fir_dot(const float *h, const float *x, int n) {
	__m128 a0 = _mm_setzero_ps(), a1 = _mm_setzero_ps();
	int i = 0;
	for (; i + 8 <= n; i += 8) {
		a0 = _mm_add_ps(a0, _mm_mul_ps(_mm_loadu_ps(h + i), _mm_loadu_ps(x + i)));
		a1 = _mm_add_ps(a1, _mm_mul_ps(_mm_loadu_ps(h + i + 4), _mm_loadu_ps(x + i + 4)));
	}
	for (; i + 4 <= n; i += 4) {
		a0 = _mm_add_ps(a0, _mm_mul_ps(_mm_loadu_ps(h + i), _mm_loadu_ps(x + i)));
	}
	a0 = _mm_add_ps(a0, a1);
	float t[4];
	_mm_storeu_ps(t, a0);
	return t[0] + t[1] + t[2] + t[3];
}
#endif

// How the pressure in a cylinder falls as the piston goes down (degrees after the top, 0..180).
static struct KFall {
	float t[182];
	KFall() {
		for (int i = 0; i < 182; i++) {
			t[i] = std::pow(1.0f + 4.5f * (1.0f - std::cos((float)i * PI / 180.0f)), -1.3f);
		}
	}
	inline float at(float deg) const {
		deg = deg < 0.0f ? 0.0f : (deg > 179.99f ? 179.99f : deg);
		const int i = (int)deg;
		return t[i] + (t[i + 1] - t[i]) * (deg - (float)i);
	}
} k_fall;

void Voice::k_bang(float size, float amp, int delay, float pitch, float crack, float bright) {
	KBang *b = &k_bangs[0];
	for (int i = 0; i < K_BANGS; i++) {
		if (!k_bangs[i].on) {
			b = &k_bangs[i];
			break;
		}
	}
	b->on = true;
	b->t = 0;
	b->size = size;
	b->lit = 0.0f;
	int cnt = (int)(4.0f * (0.4f + size + 0.4f * rng.uni()) + 0.5f);
	cnt = cnt < 1 ? 1 : (cnt > 6 ? 6 : cnt);
	b->n = cnt;
	const float spread = 0.010f * sr * (0.5f + size);
	b->at[0] = delay;
	for (int i = 1; i < cnt; i++) {
		b->at[i] = delay + (int)(spread * rng.uni());
	}
	for (int i = 1; i < cnt; i++) { // (in order of time)
		for (int j = i; j > 0 && b->at[j] < b->at[j - 1]; j--) {
			const int t = b->at[j];
			b->at[j] = b->at[j - 1];
			b->at[j - 1] = t;
		}
	}
	const float u = 0.5f + 0.5f * rng.uni();
	const float sharp = u * u; // one bang's character: dull thud .. sharp crack
	const float pk = pitch < 0.2f ? 0.2f : pitch;
	for (int i = 0; i < cnt; i++) {
		const float a = amp * (i == 0 ? 1.0f : 0.45f + 0.55f * rng.uni()) * (0.8f + 0.4f * rng.uni());
		const float sz = size * (0.6f + 0.8f * rng.uni());
		float rise = (0.00012f + 0.0005f * sz) * (2.2f - 1.2f * sharp) / pk;
		const float fall = (0.0012f + 0.006f * sz) * (1.5f - 0.5f * sharp) / pk;
		rise /= 1.0f + 2.5f * a * crack * (0.5f + sharp);
		b->amp[i] = a;
		const float hk = 0.4f + a * crack;
		b->hiss[i] = a * (0.1f + 2.6f * sharp) * bright * (hk < 1.0f ? hk : 1.0f);
		b->kh[i] = std::exp(-1.0f / ((0.0012f + 0.0025f * sharp) * sr));
		b->vh[i] = 0.0f;
		b->kr[i] = 1.0f - std::exp(-1.0f / (rise * sr));
		b->kf[i] = 1.0f - std::exp(-1.0f / (fall * sr));
		b->vr[i] = b->vf[i] = 0.0f;
	}
	b->bank = rng.uni() < 0.5f ? 0 : 1;
	b->end = b->at[cnt - 1] + (int)(0.08f * sr);
}

// The simple engine (E_MODEL 1): no recordings anywhere. Every cylinder holds its pressure from the
// bang to the moment the exhaust valve opens, then lets it out (a sharp blowdown, then the piston
// pushing the rest) into its own header pipe. The headers meet in a collector per bank, then a
// muffler chamber, a tailpipe and the open air, each a delay line as long as the round trip of
// sound in it. The technique is the one keir.is/revving uses; this is our own code for it.
// PART_EXHAUST = what comes out of the pipe, PART_INTAKE = what the engine bay makes (the thump of
// the block, the intake's breath, valve ticks at low revs), PART_BLOCK = nothing (it is in the bay).
void Voice::gen_engine_k(Shared &sh, float *mono, int n) {
	const int part = (int)sh.p[E_PART].load();
	const bool simple = sh.p[E_MODEL].load() > 0.5f;
	if (part == PART_BLOCK && simple) {
		memset(mono, 0, sizeof(float) * (size_t)n);
		return;
	}
	const bool ex = part == PART_EXHAUST;
	// (The layered engine's block voice is this one's bay without the intake, which it has apart.)
	const bool block_only = part == PART_BLOCK;
	const bool diesel = e_cfg[C_DIESEL] > 0.5f;
	const float ticks = ex ? 0.0f : clampf(sh.p[E_BODY].load(), 0.0f, 3.0f);
	const float rpm_t = clampf(sh.p[E_RPM].load(), 0.0f, 20000.0f);
	const float load_t = clampf(sh.p[E_LOAD].load(), 0.0f, 3.0f);
	const float thr_t = clampf(sh.p[E_THROTTLE].load(), 0.0f, 1.0f);
	const bool alive = sh.p[E_RUNNING].load() > 0.5f;
	const float cut = sh.p[E_CUT].load();
	const float pop = sh.p[E_POP].load();
	const float bang = clampf(sh.p[E_BANG].load(), 0.0f, 1.0f);
	const float lumpy = clampf(sh.p[E_LUMPY].load(), 0.0f, 1.5f);
	const float redline = clampf(sh.p[E_REDLINE].load(), 2000.0f, 20000.0f);
	const float misfire = sh.p[E_MISFIRE].load();
	const float turbo = clampf(sh.p[E_TURBO].load(), 0.0f, 1.0f);
	const float idle = clampf(sh.p[E_IDLE].load(), 300.0f, 3000.0f);
	const float open = clampf(sh.p[E_OPEN].load(), 0.0f, 1.0f);
	const float hicam = sh.p[E_HICAM].load();
	const float sharp = clampf(sh.p[E_STEEP].load(), 0.0f, 1.0f);
	const float body = ex ? clampf(sh.p[E_BODY].load(), 0.0f, 3.0f) * 2.5f : 0.0f;
	const float tone = clampf(sh.p[E_BANG_TONE].load(), 0.0f, 1.0f) * 2.0f - 1.0f;
	const float crackle = clampf(sh.p[E_CRACKLE].load(), 0.0f, 1.0f);
	const float bang_at = clampf(sh.p[E_BANG_AT].load(), 0.0f, 1.0f);
	// Two pipes all the way back, or the banks meeting in one behind the collectors.
	const bool dual = e_cfg[C_DUAL] > 0.5f;
	const float dt = 1.0f / sr;
	auto lk = [this](float hz) { return 1.0f - std::exp(-TAU * hz / sr); };
	// E_LOD (other people's cars on a small machine): one header pipe a bank instead of one a
	// cylinder. The firing order and the rest of the system are all still there.
	const bool lod = sh.p[E_LOD].load() > 0.5f;

	// The cylinders. A rotary is three faces a rotor, each one a "cylinder" a third of a turn on.
	float z = e_cycle;
	int nc = e_ncyl;
	float phi[MAX_CYL], cg[MAX_CYL], extra[MAX_CYL];
	int bank[MAX_CYL];
	const bool rotary = z < 361.0f;
	bool two = false;
	// A bigger cylinder lets more gas go: a 0.75 l one is about 2 dB over a 0.5, a 0.4 one 1 under.
	const float disp = clampf(std::sqrt(clampf(e_cfg[C_LITRES], 0.1f, 2.0f) / 0.5f), 0.7f, 1.4f);
	if (rotary) {
		z = 1080.0f;
		nc = e_ncyl * 3 > MAX_CYL ? MAX_CYL : e_ncyl * 3;
	}
	for (int i = 0; i < nc; i++) {
		const float *c = e_cfg + C_CYL0 + (rotary ? i / 3 : i) * 4;
		phi[i] = c[0] + (rotary ? 360.0f * (float)(i % 3) : 0.0f);
		bank[i] = (int)c[1] & 1;
		extra[i] = c[2];
		cg[i] = (c[3] > 0.0f ? c[3] : 1.0f) * disp;
		two = two || bank[i] == 1;
	}
	float extra_min = extra[0];
	for (int i = 1; i < nc; i++) {
		extra_min = extra[i] < extra_min ? extra[i] : extra_min;
	}
	const float H = 720.0f / z;

	float stretch = 1.0f, cham_g = 0.5f, muf = 0.5f;
	float res_d = 0.0f, chambered = 0.0f, xmix = 0.0f, hmix = 0.0f;
	if (ex) {
		const float rt = 2.0f * sr / 343.0f;
		// The resonator (a notch at the cruise drone), a chambered box's hollow tone, and duals
		// joined by an X or an H pipe: the same parts the layered engine has.
		const float res_hz = sh.p[E_RES_HZ].load();
		res_d = res_hz > 20.0f ? clampf(sh.p[E_RES_DEPTH].load(), 0.0f, 1.0f) : 0.0f;
		if (res_d > 0.0f) {
			k_res[0].set(clampf(res_hz, 30.0f, 600.0f), 2.5f, sr);
			k_res[1].set(clampf(res_hz * 1.03f, 30.0f, 600.0f), 2.5f, sr);
		}
		chambered = clampf(sh.p[E_CHAMBERED].load(), 0.0f, 1.0f);
		xmix = clampf(sh.p[E_XMIX].load(), 0.0f, 0.5f);
		hmix = clampf(sh.p[E_HMIX].load(), 0.0f, 0.5f);
		muf = clampf(sh.p[E_MUFFLE].load(), 0.0f, 1.0f);
		cham_g = clampf(sh.p[E_CHAMBER_GAIN].load(), 0.0f, 0.95f) * 0.83f;
		// Sound in exhaust gas: c = 20.05 sqrt(T), 375 m/s in a cold pipe (350 K), 540 at the
		// middle of the heat scale (725 K), 665 flat out (1100 K). The lengths are real metres, so
		// the round trips are 2 L / c in the gas as hot as it is, not in the air outside (343:
		// every pipe rang a musical fifth and more too low).
		float hs[4], hb[4];
		for (int i = 0; i < 4; i++) {
			const float h = clampf(sh.p[E_HEAT_HDR + i].load(), 0.0f, 1.0f);
			hs[i] = 343.0f / (20.05f * std::sqrt(350.0f + 750.0f * h));
			hb[i] = 0.8f + 0.4f * h;
		}
		// Wall loss: what a pipe takes off the top of a wave goes with 1 / its diameter (the
		// boundary layer is the same thickness whatever the pipe, so a thin pipe is more of it).
		// 1 = the pipes these corners were set with: 38 mm primaries, a 51 mm main pipe.
		const float prim_d = sh.p[E_PRIM_D].load(), pipe_d = sh.p[E_PIPE_D].load();
		const float wl_h = prim_d > 0.005f ? clampf(prim_d / 0.038f, 0.6f, 1.6f) : 1.0f;
		const float wl_p = pipe_d > 0.005f ? clampf(pipe_d / 0.0508f, 0.6f, 1.6f) : 1.0f;
		const float hl = clampf(sh.p[E_HDR_LEN].load(), 0.05f, 1.6f);
		const float hr = clampf(sh.p[E_HDR_REFL].load(), -0.95f, 0.95f);
		for (int i = 0; i < nc; i++) {
			// No two primaries quite the same length (a few percent: what a manifold's long and
			// short runners add is the config's own `extra`, as plain delay at the far end).
			const float var = (float)((7919 * i) % 97) / 97.0f - 0.5f;
			// Unequal headers: a runner that is longer than the others IS a longer pipe (1 ms of
			// the config's `extra` = half a metre, sound in hot exhaust). It speaks later, later
			// still when the gas is cold, rings lower and loses more to its walls on the way, so
			// that cylinder's pulse comes out a different shape as well as late. A boxer's rumble
			// at idle is that: at 700 rpm the delay alone is 3 % of the gap between firings.
			const float own = hl * (1.0f + 0.06f * var);
			const float len = own + (extra[i] - extra_min) * 0.5f;
			k_hdr[i].set(clampf(len, 0.05f, 2.4f) * rt * hs[0], hr * (own / len), lk(5500.0f * hb[0] * wl_h * own / len));
		}
		for (int b = 0; b < 2; b++) {
			const float bl = b == 0 ? 1.0f : 1.035f;
			k_col[b].set(clampf(sh.p[E_COL_LEN].load(), 0.05f, 5.5f) * bl * rt * hs[1], clampf(sh.p[E_COL_REFL].load(), -0.95f, 0.95f), lk(4500.0f * hb[1] * wl_p));
			k_mt[b].set(clampf(sh.p[E_CHAMBER_LEN].load(), 0.05f, 2.0f) * bl * rt * hs[2], 0.6f, lk(2500.0f * hb[2]));
			k_tail[b].set(clampf(sh.p[E_TAIL_LEN].load(), 0.1f, 6.0f) * bl * rt * hs[3], clampf(sh.p[E_TAIL_REFL].load(), -0.95f, 0.95f), lk((5000.0f - 2500.0f * muf) * hb[3]));
		}
		const float drift = clampf(sh.p[E_DRIFT].load(), 0.0f, 1.0f) * 2.0f;
		const float dk = (float)n / sr;
		e_drift_a += (rng.bi() - e_drift_a) * dk / 0.6f;
		e_drift_b += (rng.bi() - e_drift_b) * dk / 2.5f;
		k_drift_ph += 0.23f * dk;
		stretch = 1.0f + drift * (0.006f * e_drift_a + 0.01f * e_drift_b + 0.004f * std::sin(TAU * k_drift_ph));
		k_body1.set(250.0f, 0.75f, sr);
		k_body2.set(500.0f, 0.7f, sr);
	} else {
		const float litres = clampf(e_cfg[C_LITRES] * (float)e_ncyl, 0.4f, 9.0f);
		k_intube.set(0.45f * std::pow(litres / 2.0f, 0.3f) * 2.0f * sr / 343.0f, -0.5f, lk(2500.0f));
	}
	if (!k_live) {
		k_live = true;
		k_charge = 1.0f;
		for (int i = 0; i < MAX_CYL; i++) {
			k_hdr[i].d = k_hdr[i].d_t;
		}
		for (int b = 0; b < 2; b++) {
			k_col[b].d = k_col[b].d_t;
			k_mt[b].d = k_mt[b].d_t;
			k_tail[b].d = k_tail[b].d_t;
		}
		k_intube.d = k_intube.d_t;
		e_rpm = rpm_t;
	}
	const float muf_k = lk(10000.0f - 7500.0f * muf);
	const float open_trim = 0.35f + 0.65f * clampf(muf / 0.6f, 0.0f, 1.0f);
	const float body_open = 0.35f + 0.65f * clampf(muf / 0.6f, 0.0f, 1.0f);
	// The gas rush: speed in the pipe = flow / pipe area, and a bigger engine has bigger pipes
	// (and two of them, often), so the speed goes with litres^0.3 or so, not litres.
	const float litres_all = clampf(e_cfg[C_LITRES], 0.1f, 2.0f) * (float)e_ncyl;
	// With the car's real pipe (E_PIPE_D, all the pipes as one) it is the real thing: litres over
	// the pipe's area, against a 2 l on a 2 in pipe.
	const float pd = sh.p[E_PIPE_D].load();
	const float area_k = pd > 0.005f ? (pd / 0.0508f) * (pd / 0.0508f) : 0.0f;
	const float flow_v = (area_k > 0.0f ? clampf((litres_all / 2.0f) / area_k, 0.3f, 3.0f) : std::pow(litres_all / 2.0f, 0.3f)) / 6000.0f; // x rpm x fill = 1 for a 2 l flat out at 6,000
	const float flow_k = 0.5f * flow_v * flow_v;
	const float fn_hi_k = lk(2600.0f), fn_lo_k = lk(350.0f);
	const float rush_out = 1.2f * (1.0f - 0.6f * muf);
	const float rad_b = sr / (TAU * 220.0f);
	const float air_k = lk(5000.0f), rad_k = lk(150.0f), turbo_k = lk(2200.0f), in_k = lk(900.0f), blk_k = lk(140.0f);
	const float h_k = lk(160.0f), ptail_k = lk(1400.0f);
	const float k_rpm = 1.0f - std::exp(-1.0f / (0.012f * sr));
	const float k_up = 1.0f - std::exp(-1.0f / (0.05f * sr));
	const float k_dn = 1.0f - std::exp(-1.0f / (0.012f * sr));
	const float k_blow = 1.0f / (0.0015f * sr);
	const float mp_k = lk(160.0f), mpk_d = std::exp(-1.0f / (0.4f * sr));
	const float crack_decay = std::exp(-1.0f / (0.0005f * sr));
	const float tick_decay = std::exp(-1.0f / (0.0007f * sr));
	const float rad = PI / 180.0f;

	for (int s = 0; s < n; s++) {
		e_rpm += (rpm_t - e_rpm) * k_rpm;
		e_load += (load_t - e_load) * (load_t < e_load ? k_dn : k_up);
		e_thr += (thr_t - e_thr) * (thr_t < e_thr ? k_dn : k_up);
		const float w = e_rpm;
		const float I = e_load > 1.0f ? 1.0f : e_load;
		const float boost = e_load > 1.0f ? 1.0f + 0.5f * (e_load - 1.0f) : 1.0f;
		const float S = w / redline;
		const float D = w < 2500.0f ? w / 2500.0f : 1.0f;
		const float E = 0.3f + 0.7f * I;
		// Off the throttle at speed the fuel is cut: what was in the manifold burns off in a few
		// weak, scattered firings, then only air is pumped.
		// (The game's load never goes under 0.24, a shut throttle's share of an atmosphere:
		// under 0.2 this never happened, and the engine fired on through every lift.)
		const bool over = e_thr < 0.03f && I < 0.3f && w > 1.4f * idle;
		k_charge += ((over ? 0.0f : 1.0f) - k_charge) * (dt / (over ? 0.1f : 0.05f));
		const bool lit = alive && (!over || k_charge > 0.03f);
		// A big cam at idle: the cylinders share one plenum, a fat firing robs the next.
		const float q = (1.0f - I) * (1.0f - I);
		const float G = lumpy > 0.0f ? lumpy * q * clampf(1.0f - (w - 1.3f * idle) / (1.3f * idle), 0.0f, 1.0f) * (0.7f + 0.45f * k_hunt) : 0.0f;
		if (k_plenum > 1e-4f) {
			const float t = 120.0f / ((w > 300.0f ? w : 300.0f) * (float)nc * H);
			k_plenum *= 1.0f - dt / (1.8f * t);
		} else {
			k_plenum = 0.0f;
		}
		k_huff *= 1.0f - dt / 0.012f;
		// How hard the valve cracks open under load (a race cam and port: a sharper edge).
		const float V = sharp * clampf((I - 0.12f) / 0.88f, 0.0f, 1.0f);
		float X = 0.006f * (w > 300.0f ? w : 300.0f) / (1.0f + 2.0f * V);
		const float xm = 14.0f / (1.0f + 1.33f * V);
		X = X < xm ? X : xm;
		const float Y = 3.0f * std::sqrt(V);
		if (hicam > 0.0f) {
			if (!k_hi && w > hicam && e_thr > 0.35f) {
				k_hi = true;
			} else if (k_hi && (w < hicam - 250.0f || e_thr < 0.15f)) {
				k_hi = false;
			}
		} else {
			k_hi = false;
		}
		const float Q = k_hi ? 18.0f : 0.0f;
		const float J = (rotary ? 112.0f : 135.0f) - Q; // where the exhaust valve opens
		const float U = k_hi ? 1.7f : 1.0f;
		if (k_refr > 0) {
			k_refr--;
		}
		k_cluster *= 1.0f - dt / 0.18f;

		e_theta += 6.0f * w * dt;
		if (e_theta >= z) {
			e_theta -= z;
		}
		float hdr[2] = { 0.0f, 0.0f }, raw[2] = { 0.0f, 0.0f }, port[2] = { 0.0f, 0.0f };
		float breath = 0.0f, press = 0.0f, bleed = 0.0f;
		float rush = 0.0f;
		for (int i = 0; i < nc; i++) {
			float a = e_theta - phi[i];
			if (a < 0.0f) {
				a += z;
			}
			a *= H;
			const float was = k_prev[i];
			k_prev[i] = a;
			if (a < was - 360.0f) {
				// Top of the power stroke: does it fire, and how hard.
				k_jit[i] = 3.0f * rng.bi();
				const bool limited = rng.uni() < cut;
				const float nn = over ? k_charge : 1.0f;
				const float r = G > 0.0f ? clampf(1.0f - k_plenum * (1.1f + 0.4f * rng.uni()), 0.0f, 1.0f) : 1.0f;
				bool miss = G > 0.0f && k_wet[i] < 0.5f && r < 0.3f + 0.2f * rng.uni();
				miss = miss || rng.uni() < misfire;
				if (G > 0.0f) {
					k_hunt += (1.5f * rng.bi() - k_hunt) * 0.025f;
				}
				if (lit && !limited && !miss && rng.uni() < (over ? 0.3f * nn : 1.0f)) {
					const float scatter = 0.08f + 0.22f * q + 0.5f * (1.0f - nn);
					// (What comes out when the valve opens is the pressure left OVER the pipe's: about
					// 3 bar over flat out, half a bar at a part-throttle cruise, next to nothing at
					// idle. It goes with the square of how full the cylinder was, not straight with
					// it: a cruise used to be 6 dB under flat out, it is 10 now.)
					const float st = over ? 0.1f + 0.35f * k_charge : (0.12f + 0.1f * (1.0f - D) + 0.88f * I * I) * (0.35f + 0.65f * k_charge); // (+ an idle's late, rich burn)
					const float h = (0.3f + 0.7f * r) * (1.0f + 0.6f * k_wet[i]);
					k_wet[i] = 0.0f;
					k_p0[i] = st * h * (1.0f + scatter * rng.bi()) * cg[i] * boost;
					if (G > 0.0f) {
						const float g2 = G * (k_p0[i] / E < 1.6f ? k_p0[i] / E : 1.6f);
						k_plenum = k_plenum + g2 < 1.2f ? k_plenum + g2 : 1.2f;
						k_huff = k_huff > g2 ? k_huff : g2;
					}
				} else {
					k_p0[i] = 0.0f;
					if (miss && lit && !limited) {
						k_wet[i] = 1.0f; // (its fuel goes into the next one)
						k_plenum *= 0.5f;
					}
				}
				// Unburnt fuel lighting in the pipe (how often is the game's: the lift, the heat).
				if (ex && pop > 0.0f && k_refr <= 0 && rng.uni() < pop * (1.0f + 2.0f * k_cluster)) {
					const float u = rng.uni();
					const float bs = bang * (0.5f + 0.5f * rng.uni());
					float size = std::pow(u, 1.6f) + bs;
					size = size > 1.0f ? 1.0f : size;
					const int delay = (int)(J / 360.0f * 60.0f * sr / (w > 300.0f ? w : 300.0f));
					k_bang(size, (0.7f + 4.5f * size) * (1.0f + 0.6f * bang), delay, 1.0f, 0.4f + 1.2f * crackle, 1.0f);
					k_cluster = k_cluster + 0.35f < 1.0f ? k_cluster + 0.35f : 1.0f;
					k_refr = (int)((0.004f + 0.01f * rng.uni()) * (1.0f + 3.0f * bang) * sr);
				}
			}
			const float evo = J + k_jit[i];
			if (was < evo && a >= evo) {
				// The exhaust valve opens on what is left of the pressure (or, with no fire, on a
				// cylinder that only pumped: a small suck back).
				k_pe[i] = k_p0[i] > 0.0f ? k_p0[i] * k_fall.at(J) : -0.02f * (1.0f - 0.6f * E);
				if (k_pe[i] > 0.0f) {
					// The valve opens into its bank's manifold, and what comes out is the pressure
					// OVER what is already in there. A cylinder that opens right behind its
					// neighbor (a cross-plane V8 has two a bank only 90 degrees apart, then a gap
					// of 270) blows down into the other's pulse and comes out weaker: the pairs
					// that make a V8 burble, and that two banks added together don't cancel.
					const int bk = two ? bank[i] : 0;
					const float back = k_mpk[bk] > 1e-4f ? clampf(k_mp[bk] / k_mpk[bk], 0.0f, 1.0f) : 0.0f;
					k_pe[i] *= 1.0f - 0.45f * back;
				}
				k_crack[i] = Y * k_pe[i];
				k_tick += 0.5f;
			}
			if (was < 345.0f && a >= 345.0f) {
				k_tick += 0.3f;
			}
			if (ex) {
				// Valve lift: quick to open, wide, shut by a little after the top.
				float lift = 0.0f;
				const float al = a - k_jit[i];
				if (al >= J && al < 375.0f) {
					const float u1 = (al - J) / X;
					if (u1 < 1.0f) {
						lift = u1 * u1 * (3.0f - 2.0f * u1);
					} else {
						const float u2 = (375.0f - al) / 70.0f;
						lift = u2 < 1.0f ? u2 * u2 * (3.0f - 2.0f * u2) : 1.0f;
					}
				}
				const float p = k_pe[i] * lift;
				k_pe[i] -= p * k_blow;
				float m = p + k_crack[i] * lift;
				if (lift > 0.0f && a > 180.0f && a < 360.0f) {
					m -= lift * std::sin(a * rad) * (0.004f + 0.01f * E) * D; // the piston pushing the rest out
				}
				k_crack[i] *= crack_decay;
				const float f = m + rng.bi() * lift * (0.22f * p + 0.0003f * E * D);
				port[two ? bank[i] : 0] += p;
				if (lod) {
					raw[two ? bank[i] : 0] += 9.0f * f;
				} else {
					hdr[two ? bank[i] : 0] += k_hdr[i].far_end(9.0f * f, stretch, extra_min * 0.001f * sr);
				}
			} else {
				if (k_huff > 0.002f && a > 325.0f && a < 385.0f) {
					breath += k_huff * (0.6f + 0.5f * rng.bi()) * 0.012f;
				}
				const float i0 = 345.0f - 0.7f * Q, i1 = 600.0f + 0.7f * Q;
				if (!block_only && a >= i0 && a < i1) {
					const float sn = std::sin(a * rad);
					if (sn > 0.0f) {
						const float sw = std::sin(PI * (a - i0) / (i1 - i0));
						breath += sw * sw * sn * (0.3f + 0.7f * I) * D * U;
					}
				}
				if (a < 180.0f) {
					press += k_p0[i] * k_fall.at(a);
				} else if (a >= 540.0f) {
					press += 0.3f * E * k_fall.at(720.0f - a); // compression
				}
				if (a >= evo && a < evo + 40.0f) {
					bleed += k_p0[i] * 0.2f;
				}
			}
		}

		float x = 0.0f;
		for (int b = 0; b < 2; b++) {
			k_mp[b] += (port[b] - k_mp[b]) * mp_k;
			k_mpk[b] = k_mpk[b] * mpk_d > k_mp[b] ? k_mpk[b] * mpk_d : k_mp[b];
		}
		if (ex && lod) {
			hdr[0] = k_hdr[0].far_end(raw[0], stretch, 0.0f);
			if (two) {
				hdr[1] = k_hdr[1].far_end(raw[1], stretch, 0.0f);
			}
		}
		if (ex) {
			float pm[2] = { 0.0f, 0.0f };
			for (int bi = 0; bi < K_BANGS; bi++) {
				KBang &b = k_bangs[bi];
				if (!b.on) {
					continue;
				}
				const int t = b.t++;
				float o = 0.0f;
				b.lit = 0.0f;
				for (int j = 0; j < b.n; j++) {
					if (t < b.at[j]) {
						continue;
					}
					const float in = t == b.at[j] ? b.amp[j] : 0.0f;
					b.vf[j] += in - b.kf[j] * b.vf[j];
					b.vr[j] += in - b.kr[j] * b.vr[j];
					if (t == b.at[j]) {
						b.vh[j] = b.hiss[j];
						b.lit = b.lit > b.amp[j] ? b.lit : b.amp[j];
					} else {
						b.vh[j] *= b.kh[j];
					}
					o += b.vf[j] - b.vr[j] + b.vh[j] * rng.bi() * 0.35f;
				}
				if (t > b.end) {
					b.on = false;
				}
				pm[two ? b.bank : 0] += o;
				if (b.lit > 0.0f) {
					// The whump you feel more than hear.
					const float th = b.lit * (0.3f + 0.7f * b.size) * 0.1f;
					k_thump = k_thump + 0.07f * th < 0.6f ? k_thump + 0.07f * th : 0.6f;
					k_thump_f = 55.0f + 50.0f * (1.0f - b.size);
				}
			}
			k_thump_ph += k_thump_f * dt;
			if (k_thump_ph >= 1.0f) {
				k_thump_ph -= 1.0f;
			}
			k_thump *= 1.0f - dt / 0.045f;
			if (tone != 0.0f) {
				const float tk = 1.0f + 1.5f * tone;
				for (int b = 0; b < 2; b++) {
					k_poplp[b] += (pm[b] - k_poplp[b]) * 0.1f;
					pm[b] = k_poplp[b] * (2.0f - tk) + (pm[b] - k_poplp[b]) * tk;
				}
			}
			float tv = hdr[0];
			float tb = two ? hdr[1] : tv;
			// (All the cylinders, twice over: what a one-bank engine's `tv + tb` always was. A V or a
			// flat engine's two halves used to add up to half of that: 6 dB short of a four.)
			const float tx = two ? 2.0f * (tv + tb) : tv + tb;
			if (turbo > 0.0f) {
				// A turbine in the way takes the edges off.
				if (two) {
					k_turbo[0] += turbo_k * (tv - k_turbo[0]);
					k_turbo[1] += turbo_k * (tb - k_turbo[1]);
					tv += (0.55f * k_turbo[0] - tv) * turbo;
					tb += (0.55f * k_turbo[1] - tb) * turbo;
				} else {
					k_turbo[0] += turbo_k * (tx - k_turbo[0]);
					tv += (0.45f * k_turbo[0] - tv) * turbo;
					tb = tv;
				}
			}
			// Pops light where the fuel ends up: in the header (a crack through the whole system) or
			// behind the muffler (a thud straight out of the tailpipe).
			const float pm1 = two ? pm[1] : pm[0];
			tv += pm[0] * (1.0f - bang_at);
			tb += pm1 * (1.0f - bang_at);
			k_ptail[0] += ptail_k * (pm[0] - k_ptail[0]);
			k_ptail[1] += ptail_k * (pm1 - k_ptail[1]);
			// The gas itself: what goes down the pipe every second is litres x rpm x how full the
			// cylinders are, and gas moving that fast hisses and roars by itself (it goes up with
			// the square of its speed). This is most of what a stock exhaust says flat out at the
			// top of the revs, where the box has taken the pulses' edges off: without it a big
			// lazy V8 was no louder flat out than at a cruise.
			{
				const float nzf = rng.bi();
				k_fn_hi += fn_hi_k * (nzf - k_fn_hi);
				k_fn_lo += fn_lo_k * (k_fn_hi - k_fn_lo);
				const float gust = tx > 0.0f ? (tx < 2.0f ? tx : 2.0f) : 0.0f; // (it comes in gusts, with the pulses)
				rush = (k_fn_hi - k_fn_lo) * flow_k * w * w * I * I * boost * boost * (0.45f + 0.55f * gust);
				tv += rush;
				tb += rush;
			}
			if (two && !dual) {
				// One pipe behind the collectors: both banks go down it.
				tv = tb = tv + tb;
			}
			// Collector -> muffler chamber -> tailpipe -> the open air, once per side (the second
			// a few percent longer: no two pipes are the same).
			float cc[2];
			cc[0] = k_col[0].through(tv, stretch);
			cc[1] = k_col[1].through(tb, 1.0f / stretch);
			if (two && dual && (xmix > 0.0f || hmix > 0.0f)) {
				// Duals joined: an X-pipe mixes the two banks, an H-pipe only balances the low end.
				const float a = cc[0], c2 = cc[1];
				k_xlp[0] += (a - k_xlp[0]) * h_k;
				k_xlp[1] += (c2 - k_xlp[1]) * h_k;
				cc[0] = a + xmix * (c2 - a) + hmix * (k_xlp[1] - k_xlp[0]);
				cc[1] = c2 + xmix * (a - c2) + hmix * (k_xlp[0] - k_xlp[1]);
			}
			float outs = 0.0f;
			for (int b = 0; b < 2; b++) {
				const float st = b == 0 ? stretch : 1.0f / stretch;
				const float c = cc[b];
				k_muflp[b] += muf_k * (c - k_muflp[b]);
				const float ch = k_mt[b].through(k_muflp[b], st);
				float j = c + cham_g * ch + muf * (0.5f * k_muflp[b] - c);
				if (chambered > 0.01f) {
					// A chambered box: the wave that crosses the chamber meets the one that went
					// straight on half a wave late: the hollow, notched tone.
					k_chh[b][k_chw] = j;
					int cd = (int)k_mt[b].d;
					cd = cd < 4 ? 4 : (cd > 1000 ? 1000 : cd);
					j += chambered * 0.5f * (k_chh[b][(k_chw - cd) & 1023] - j);
				}
				if (res_d > 0.0f) {
					j -= res_d * k_res[b].q * k_res[b].band(j); // the resonator: a notch at the drone
				}
				const float tl = k_tail[b].through(j + 0.6f * bang_at * k_ptail[b], st);
				const float l = tl + (1.4f + 2.0f * I) * (tl - k_cprev[b]);
				k_cprev[b] = tl;
				// With the muffler off the pipes carry several times the pressure, which is real, and
				// far more than the clip below has room for: flat out, an open pipe came out as a
				// square wave (1 dB between its peak and its average). `open_trim` hands it over at a
				// level that keeps the pulse's shape; it still ends up well over a stock box, and the
				// parts' own dB are added outside (engine_synth.gd).
				const float v = l * (1.6f + 1.4f * (1.0f - muf)) * open_trim;
				// Loud pressure waves clip (and not the same both ways).
				const float cl = v > 0.0f ? 2.2f * fast_tanh(v / 2.2f) : 2.2f * fast_tanh(0.7f * v / 2.2f) / 0.7f;
				k_air[b] += air_k * (cl - k_air[b]);
				k_rad[b] += rad_k * (k_air[b] - k_rad[b]);
				outs += (k_air[b] - k_rad[b]) * (0.40f - 0.07f * muf) * (1.0f - 0.55f * muf);
			}
			k_chw = (k_chw + 1) & 1023;
			// (Two pipes are two sources; one pipe is modeled as two nearly alike, so half of each.)
			if (!(two && dual)) {
				outs *= 0.5f;
			}
			// (An open pipe is heard through the pipe path; the full body sum on top of it only
			// pushed the last stage flat.)
			// (What reaches the ear from a pipe's end is how fast the flow changes, not the flow: the
			// same pulses twice as often are twice as loud. `rad_b` is that, up to the box's corner.)
			const float bl = k_body2.low(k_body1.low(tx));
			const float bo = bl + rad_b * (bl - k_bprev);
			k_bprev = bl;
			x = outs + (0.32f * bo * body + rush * rush_out) * body_open + k_thump * std::sin(TAU * k_thump_ph) * 0.8f;
		} else {
			const float nz = rng.bi();
			k_inlp += in_k * (nz * breath - k_inlp);
			const float in = (k_intube.through(k_inlp, 1.0f) + k_inlp) * 0.08f * (0.6f + 1.2f * open);
			k_blk += blk_k * (press - k_blk);
			// Valve gear: plain to hear at idle, lost under everything else by 2,500 (pushrods and
			// rockers tick the most, buckets under a cam hardly at all).
			float qq = (1.0f - D) * (1.0f - D);
			qq = (qq > 0.04f ? qq : 0.04f) * ticks;
			x = 1.2f * k_blk + (block_only ? 0.0f : in) + k_tick * nz * 0.012f * qq + bleed * 0.02f;
			if (diesel) {
				// A diesel's clatter: the pressure doesn't rise, it slams.
				const float edge = press - k_blk;
				x += nz * (edge > 0.0f ? edge : 0.0f) * 0.15f * (1.3f - 0.6f * I);
			}
			k_tick *= tick_decay;
		}
		float y = x - k_dcx + 0.995f * k_dcy;
		if (!(y > -1e6f && y < 1e6f)) {
			y = 0.0f; // (a bad number never stays in the voice)
			x = 0.0f;
		}
		k_dcx = x;
		k_dcy = y;
		// The last stage only rounds off what is really too loud. It used to be driven at 3.5 with a
		// ceiling of 0.7: an open pipe flat out sat on that ceiling both ways (a square wave), and a
		// stock box flat out was well into it too. Now a stock engine flat out goes through clean
		// and an open one keeps its shape; `carry` rounds off whatever is still over full scale.
		mono[s] = fast_tanh(y * 1.6f) * 1.25f;
	}
}

void Voice::gen_engine(Shared &sh, float *mono, int n) {
	load_config(sh);
	if (sh.p[E_MODEL].load() > 0.5f || (int)sh.p[E_PART].load() == PART_BLOCK) {
		gen_engine_k(sh, mono, n);
		return;
	}
	const float rpm_t = clampf(sh.p[E_RPM].load(), 0.0f, 20000.0f);
	const float load_t = clampf(sh.p[E_LOAD].load(), 0.0f, 3.0f);
	const float thr_t = clampf(sh.p[E_THROTTLE].load(), 0.0f, 1.0f);
	const bool running = sh.p[E_RUNNING].load() > 0.5f;
	const float cut = sh.p[E_CUT].load();
	const int part = (int)sh.p[E_PART].load();
	const float pop = sh.p[E_POP].load();
	const float bang = clampf(sh.p[E_BANG].load(), 0.0f, 1.0f);
	const float lumpy = sh.p[E_LUMPY].load();
	const float redline = clampf(sh.p[E_REDLINE].load(), 2000.0f, 20000.0f);
	const float dyn = clampf(sh.p[E_DYN].load(), 0.0f, 1.0f);
	const float misfire = sh.p[E_MISFIRE].load();
	const float turbo = clampf(sh.p[E_TURBO].load(), 0.0f, 1.0f);
	const float jitter = clampf(sh.p[E_JITTER].load(), 0.0f, 1.0f);
	const float airn = clampf(sh.p[E_AIRNOISE].load(), 0.0f, 1.0f);
	const float dfmix = clampf(sh.p[E_DFMIX].load(), 0.0f, 1.0f);
	const float conv = clampf(sh.p[E_CONV].load(), 0.0f, 1.0f);
	const float idle = clampf(sh.p[E_IDLE].load(), 300.0f, 3000.0f);
	const float open = clampf(sh.p[E_OPEN].load(), 0.0f, 1.0f);
	const bool dual = e_cfg[C_DUAL] > 0.5f;
	const bool diesel = e_cfg[C_DIESEL] > 0.5f;
	const float exdur = clampf(e_cfg[7], 0.1f, 0.9f);
	const int nb = dual ? 2 : 1;

	const float k_rpm = 1.0f - std::exp(-1.0f / (0.012f * sr));
	const float k_slow = 1.0f - std::exp(-1.0f / (0.03f * sr));
	const float k_lvl = 1.0f - std::exp(-1.0f / (0.2f * sr));
	// Blowdown: the cylinder empties through the valve in about a millisecond, a bigger one slower;
	// a turbine in the way smears it.
	const float tau = 0.0011f * std::cbrt(clampf(e_cfg[C_LITRES], 0.1f, 1.5f) / 0.5f) * (1.0f + 1.6f * turbo) * (diesel ? 0.8f : 1.0f);
	const float decay = std::exp(-1.0f / (tau * sr));
	const float blow_gain = (1.0f - decay) * (1.0f - 0.45f * turbo) * 6.0f;
	const float pop_decay = std::exp(-1.0f / (0.012f * sr));
	const float bang_tone = clampf(sh.p[E_BANG_TONE].load(), 0.0f, 1.0f);
	const float bang_decay = std::exp(-1.0f / ((0.0012f - 0.0011f * bang_tone * bang_tone * 2.0f > 0.0002f ? 0.0012f - 0.0011f * bang_tone * bang_tone * 2.0f : 0.0002f) * sr));
	const float bang_at = clampf(sh.p[E_BANG_AT].load(), 0.0f, 1.0f);
	const float crackle = clampf(sh.p[E_CRACKLE].load(), 0.0f, 1.0f);
	e_blp[0].set(900.0f + 3400.0f * bang_tone, sr);
	e_blp[1].set(850.0f + 3100.0f * bang_tone, sr);
	const float tick_decay = std::exp(-1.0f / (0.0012f * sr));
	const float d_scale = sr / (TAU * 800.0f);
	const float idle_k = 1.0f - smooth(idle * 1.2f, idle * 2.2f, rpm_t);
	for (int b = 0; b < 2; b++) {
		e_aa[b].set(1900.0f + 2600.0f * open, sr);
	}
	// Recorded pulses (four-strokes with a table): the cycle for these revs and this throttle, blended
	// from the four tables round them once a block.
	if (part == PART_EXHAUST) {
		load_pulses(sh);
	}
	const bool table = part == PART_EXHAUST && e_pnr > 0 && e_cycle == 720.0f;
	float exp_t = 1.0f; // how loud the tables for these revs and this throttle are (pulse_levels)
	// The trim on the tables' level: 20 ms to get a first reading, quick for the first 0.4 s, then slow
	// enough (1.5 s) that it never rides a blip, a lift or a cut.
	const int warm = (int)(0.06f * sr);
	const float k_tfast = 1.0f - std::exp(-1.0f / (0.1f * sr));
	const float k_tslow = 1.0f - std::exp(-1.0f / (1.5f * sr));
	const float k_exp = 1.0f - std::exp(-1.0f / (0.004f * sr));
	const bool clean = running && (cut < 0.01f || e_trim.age < warm * 7);
	if (table) {
		int ri = 0;
		while (ri < e_pnr - 2 && e_rpm > e_prpm[ri + 1]) {
			ri++;
		}
		float rf = 0.0f;
		if (e_pnr > 1) {
			rf = clampf((e_rpm - e_prpm[ri]) / (e_prpm[ri + 1] - e_prpm[ri] + 1e-6f), 0.0f, 1.0f);
		}
		int ti = 0;
		while (ti < e_pnt - 2 && e_thr > e_pthr[ti + 1]) {
			ti++;
		}
		float tf = 0.0f;
		if (e_pnt > 1) {
			tf = clampf((e_thr - e_pthr[ti]) / (e_pthr[ti + 1] - e_pthr[ti] + 1e-6f), 0.0f, 1.0f);
		}
		const int r1 = e_pnr > 1 ? ri + 1 : ri, t1 = e_pnt > 1 ? ti + 1 : ti;
		const float w00 = (1.0f - rf) * (1.0f - tf), w01 = (1.0f - rf) * tf, w10 = rf * (1.0f - tf), w11 = rf * tf;
		if (!e_plev_ok) {
			pulse_levels();
		}
		exp_t = e_plev[ri * e_pnt + ti] * w00 + e_plev[ri * e_pnt + t1] * w01 + e_plev[r1 * e_pnt + ti] * w10 + e_plev[r1 * e_pnt + t1] * w11;
		exp_t = exp_t > e_plev_max * 0.02f ? exp_t : e_plev_max * 0.02f;
		const size_t per = (size_t)e_pnr * e_pnt * PT_BINS;
		const int nc = e_pnc < e_ncyl ? e_pnc : e_ncyl;
		for (int c = 0; c < nc; c++) {
			const float *base = &e_pulse[per * c];
			const float *a00 = base + (size_t)(ri * e_pnt + ti) * PT_BINS;
			const float *a01 = base + (size_t)(ri * e_pnt + t1) * PT_BINS;
			const float *a10 = base + (size_t)(r1 * e_pnt + ti) * PT_BINS;
			const float *a11 = base + (size_t)(r1 * e_pnt + t1) * PT_BINS;
			float *cur = e_pcur[c];
			for (int k = 0; k < PT_BINS; k++) {
				cur[k] = a00[k] * w00 + a01[k] * w01 + a10[k] * w10 + a11[k] * w11;
			}
			cur[PT_BINS] = cur[0];
		}
	}
	// Pipes: lengths -> round trip delays (2 L / c), wall loss as a low-pass in each loop.
	const float pipe = part == PART_EXHAUST ? clampf(sh.p[E_PIPE].load(), 0.0f, 1.0f) : 0.0f;
	float muf_k = 1.0f, cham_g = 0.0f, drift = 0.0f, steep = 0.0f;
	float res_d = 0.0f, chambered = 0.0f, xmix = 0.0f, hmix = 0.0f;
	const float h_k = 1.0f - std::exp(-TAU * 160.0f / sr);
	const float st_rel = std::exp(-1.0f / (0.4f * sr));
	const float st_k = 1.0f - std::exp(-TAU * 4200.0f / sr);
	const float dir_k = 1.0f - std::exp(-TAU * 3200.0f / sr);
	if (pipe > 0.0f) {
		const float rt = 2.0f * sr / 343.0f;
		auto lk = [this](float hz) { return 1.0f - std::exp(-TAU * hz / sr); };
		const float muffle = clampf(sh.p[E_MUFFLE].load(), 0.0f, 1.0f);
		cham_g = clampf(sh.p[E_CHAMBER_GAIN].load(), 0.0f, 0.95f);
		drift = clampf(sh.p[E_DRIFT].load(), 0.0f, 1.0f);
		const float res_hz = sh.p[E_RES_HZ].load();
		res_d = res_hz > 20.0f ? clampf(sh.p[E_RES_DEPTH].load(), 0.0f, 1.0f) : 0.0f;
		if (res_d > 0.0f) {
			e_res[0].set(clampf(res_hz, 30.0f, 600.0f), 2.5f, sr);
			e_res[1].set(clampf(res_hz * 1.03f, 30.0f, 600.0f), 2.5f, sr);
		}
		chambered = clampf(sh.p[E_CHAMBERED].load(), 0.0f, 1.0f);
		xmix = clampf(sh.p[E_XMIX].load(), 0.0f, 0.5f);
		hmix = clampf(sh.p[E_HMIX].load(), 0.0f, 0.5f);
		// The muffler's packing and chambers: two poles, from next to nothing (9 kHz) down to a
		// stock box that lets little past 500 Hz.
		muf_k = lk(450.0f + 9000.0f * (1.0f - muffle) * (1.0f - muffle));
		steep = clampf(sh.p[E_STEEP].load(), 0.0f, 1.0f) * clampf(load_t, 0.0f, 1.3f) * (0.3f + 0.7f * clampf(rpm_t / redline, 0.0f, 1.0f)) * 120.0f * (sr / 44100.0f);
		// Heat: sound goes as the square root of the gas's temperature (350 K cold .. 1100 K flat
		// out; the lengths were tuned at the middle), so a hot pipe is a shorter round trip, and it
		// loses a little less top on the way.
		float hs[4], hb[4];
		for (int i = 0; i < 4; i++) {
			const float h = clampf(sh.p[E_HEAT_HDR + i].load(), 0.0f, 1.0f);
			hs[i] = std::sqrt(725.0f / (350.0f + 750.0f * h));
			hb[i] = 0.8f + 0.4f * h;
		}
		for (int b = 0; b < 2; b++) {
			const float bl = b == 0 ? 1.0f : 1.03f; // (the other bank's pipes never quite the same)
			e_hdr[b].set(clampf(sh.p[E_HDR_LEN].load(), 0.05f, 3.0f) * bl * rt * hs[0], clampf(sh.p[E_HDR_REFL].load(), -0.95f, 0.95f), lk(5500.0f * hb[0]));
			e_col[b].set(clampf(sh.p[E_COL_LEN].load(), 0.05f, 5.5f) * bl * rt * hs[1], clampf(sh.p[E_COL_REFL].load(), -0.95f, 0.95f), lk(4500.0f * hb[1]));
			e_cham[b].set(clampf(sh.p[E_CHAMBER_LEN].load(), 0.05f, 2.0f) * bl * rt * hs[2], cham_g, lk(2500.0f * hb[2]));
			e_tail[b].set(clampf(sh.p[E_TAIL_LEN].load(), 0.1f, 6.0f) * bl * rt * hs[3], clampf(sh.p[E_TAIL_REFL].load(), -0.95f, 0.95f), lk((5000.0f - 2500.0f * muffle) * hb[3]));
		}
		// Slow random wander in the lengths (hot gas, the pipes moving): never sounds looped.
		const float dk = (float)n / sr;
		e_drift_a += (rng.bi() - e_drift_a) * dk / 0.6f;
		e_drift_b += (rng.bi() - e_drift_b) * dk / 2.5f;
	}
	const float stretch = 1.0f + drift * (0.006f * e_drift_a + 0.01f * e_drift_b);
	if (table) {
		for (int b = 0; b < 2; b++) {
			// (An open, steepening pipe makes its top end after this point's old 4.5 kHz ceiling.)
			e_bw[b].set(1900.0f + 2600.0f * open + 5500.0f * (pipe > 0.0f ? clampf(sh.p[E_STEEP].load(), 0.0f, 1.0f) : 0.0f), sr);
		}
		e_airbw.set(2000.0f, sr);
	}
	const float tab_gain = 3.0f / std::sqrt((float)e_ncyl);
	const float k_cyl = 1.0f - std::exp(-1.0f / (0.0015f * sr));
	ExtAudio *ext = part == PART_EXHAUST ? sh.ext.load() : nullptr;
	const bool ext_on = ext != nullptr && ext->magic == EXT_MAGIC && ext->live.load() != 0;
	uint32_t ext_r = ext_on ? ext->rpos.load() : 0;
	const int ext_step = sr < 30000.0f ? 2 : 1; // (it comes at 44.1 kHz)
	const int ext_need = (int)(0.03f * 44100.0f);
	const float k_xmix = 1.0f - std::exp(-1.0f / (0.04f * sr));
	const float cs = e_cycle / 720.0f;
	const float ex_w = e_cycle * exdur; // exhaust stroke width in shaft degrees
	const float in_w = e_cycle * 0.25f;

	for (int s = 0; s < n; s++) {
		e_rpm += (rpm_t - e_rpm) * k_rpm;
		e_load += (load_t - e_load) * k_slow;
		e_thr += (thr_t - e_thr) * k_slow;
		const float dth = e_rpm * 6.0f / sr;
		const float prev = e_theta;
		e_theta += dth;
		if (e_theta >= e_cycle) {
			e_theta -= e_cycle;
		}
		const float rn = clampf(e_rpm / redline, 0.0f, 1.3f);

		// --- who fires this sample
		if (dth > 0.0f) {
			for (int i = 0; i < e_ncyl; i++) {
				const float *c = e_cfg + C_CYL0 + i * 4;
				float d = c[0] - prev;
				if (d < 0.0f) {
					d += e_cycle;
				}
				if (d >= dth) {
					// Valve gear: two ticks a cycle per cylinder, a third and four fifths round.
					if (part == PART_BLOCK) {
						float d2 = d + e_cycle * 0.3f;
						if (d2 >= e_cycle) {
							d2 -= e_cycle;
						}
						float d3 = d + e_cycle * 0.8f;
						if (d3 >= e_cycle) {
							d3 -= e_cycle;
						}
						if (d2 < dth || d3 < dth) {
							e_tick_env += (0.25f + 0.5f * rn) * (0.7f + 0.6f * rng.uni());
						}
					}
					continue;
				}
				// Cycle to cycle scatter: more on a light load, a lot more on a big cam at idle.
				float var = 0.04f + 0.10f * (1.0f - clampf(e_load, 0.0f, 1.0f)) + lumpy * 0.3f * idle_k;
				if (table) {
					// (The recorded pulse already has its own shape per throttle: far less scatter.)
					var = 0.012f + 0.04f * (1.0f - clampf(e_load, 0.0f, 1.0f)) + lumpy * 0.3f * idle_k;
				}
				float a = clampf(e_load, 0.0f, 3.0f) * (1.0f + var * rng.bi()) * c[3];
				float lope_k = 1.0f;
				bool dead = !running || rng.uni() < cut;
				if (!dead && (rng.uni() < misfire || e_skip_next)) {
					dead = true;
				}
				e_skip_next = false;
				// The lope: on a big cam at idle a fat one is followed by a weak one.
				if (!dead && lumpy > 0.0f && idle_k > 0.0f && rng.uni() < lumpy * 0.35f * idle_k) {
					a *= 1.6f;
					lope_k = 1.6f;
					e_skip_next = rng.uni() < 0.6f;
				}
				if (dead) {
					a = 0.05f + 0.08f * e_thr; // only the air it pumped
				}
				if (table) {
					// The table carries what the throttle does; here only the scatter, boost and cuts.
					a = dead ? 0.12f : (1.0f + var * rng.bi()) * c[3] * (e_load > 1.0f ? 1.0f + 0.5f * (e_load - 1.0f) : 1.0f) * lope_k;
				}
				e_cyl_amp[i] = a;
				if (part == PART_EXHAUST) {
					int bank = dual ? ((int)c[1] & 1) : 0;
					int dl = (int)(c[2] * 0.001f * sr);
					if (dl > SCHED_LEN - 2) {
						dl = SCHED_LEN - 2;
					}
					if (!table) {
						e_sched[bank][(e_sw + dl) & (SCHED_LEN - 1)] += a;
					}
					// Unburnt fuel lighting in the pipe on the overrun.
					if (!dead && pop > 0.0f && e_load < 0.3f && rng.uni() < pop) {
						e_pop_env += 0.5f + rng.uni();
						// Most are crackle; how many are bangs is the car's (anti-lag: nearly all).
						const float u = rng.uni();
						const float size = std::pow(u, 4.0f - 3.4f * bang);
						int bd = dl + (int)(rng.uni() * 0.012f * sr);
						if (bd > SCHED_LEN - 2) {
							bd = SCHED_LEN - 2;
						}
						e_bsched[bank][(e_sw + bd) & (SCHED_LEN - 1)] += 0.35f + 2.65f * size;
					}
				} else if (part == PART_BLOCK) {
					float th = (dead ? 0.08f : (0.25f + 0.75f * clampf(e_load, 0.0f, 1.5f))) * (0.8f + 0.4f * rng.uni());
					e_m1.hit(th);
					e_m2.hit(th * 0.6f);
					if (diesel) {
						e_m3.hit(th * 1.6f);
						e_tick_env += th * 1.2f;
					}
				}
			}
		}

		float out = 0.0f;
		if (part == PART_EXHAUST) {
			// --- flow out of each bank: blowdown spikes + the piston pushing the rest out
			float flow[2] = { 0.0f, 0.0f };
			if (table) {
				// Engine Simulator's own pulse per cylinder, read off by where its crank is.
				const float hdr = 0.001f * e_rpm * 6.0f; // ms of pipe -> degrees
				for (int i = 0; i < e_ncyl; i++) {
					const float *c = e_cfg + C_CYL0 + i * 4;
					float ph = e_theta - c[0] - c[2] * hdr;
					while (ph < 0.0f) {
						ph += 720.0f;
					}
					const float u = ph * ((float)PT_BINS / 720.0f);
					int k = (int)u;
					if (k >= PT_BINS) {
						k = PT_BINS - 1;
					}
					const float f = u - (float)k;
					e_cyl_cur[i] += (e_cyl_amp[i] - e_cyl_cur[i]) * k_cyl;
					const float *cur = e_pcur[i < e_pnc ? i : e_pnc - 1]; // (its own table, or the one they share)
					flow[dual ? ((int)c[1] & 1) : 0] += (cur[k] + (cur[k + 1] - cur[k]) * f) * e_cyl_cur[i] * tab_gain;
				}
			}
			for (int b = 0; b < nb && !table; b++) {
				float x = e_sched[b][e_sw];
				e_sched[b][e_sw] = 0.0f;
				e_blow[b] = e_blow[b] * decay + x;
				flow[b] = e_blow[b] * blow_gain;
			}
			if (!dual) {
				e_sched[1][e_sw] = 0.0f;
			}
			e_sw = (e_sw + 1) & (SCHED_LEN - 1);
			const float hump_g = 0.55f * rn;
			for (int i = 0; i < e_ncyl && !table; i++) {
				const float *c = e_cfg + C_CYL0 + i * 4;
				float ph = e_theta - c[0] - 40.0f * cs;
				if (ph < 0.0f) {
					ph += e_cycle;
				}
				if (ph < 0.0f) {
					ph += e_cycle;
				}
				if (ph < ex_w) {
					float t = ph / ex_w;
					// A parabola hump (close enough to the piston's half sine, no sin per cylinder).
					flow[dual ? ((int)c[1] & 1) : 0] += 4.0f * t * (1.0f - t) * e_cyl_amp[i] * hump_g;
				}
			}
			// Bangs landing: a spike and its burst of noise, sized against how loud the engine is now.
			const float b_scale = table ? e_exp * 5.0f : 1.2f;
			for (int b = 0; b < 2; b++) {
				const int bi = (e_sw + SCHED_LEN - 1) & (SCHED_LEN - 1);
				const float hit = e_bsched[b][bi];
				if (hit > 0.0f) {
					e_bsched[b][bi] = 0.0f;
					const int tb = b < nb ? b : 0;
					e_bspike[tb] += hit;
					e_bnoise[tb] += hit * 0.8f;
					// A crackle is over in a few ms, a bang takes its time.
					e_bnd[tb] = std::exp(-1.0f / ((0.003f + 0.009f * hit) * sr));
					// What is left of the fuel goes off behind it in a string of little cracks.
					if (crackle > 0.0f && hit > 0.6f) {
						e_ck_left[tb] += crackle * 3.0f * (0.5f + rng.uni());
						e_ck_wait[tb] = (0.006f + 0.03f * rng.uni()) * sr;
					}
				}
			}
			float bang_tail[2] = { 0.0f, 0.0f };
			for (int b = 0; b < nb; b++) {
				if (e_ck_left[b] >= 1.0f && (e_ck_wait[b] -= 1.0f) <= 0.0f) {
					e_ck_left[b] -= 1.0f;
					e_ck_wait[b] = (0.004f + 0.035f * rng.uni()) * sr;
					const float small = 0.25f + 0.45f * rng.uni();
					e_bspike[b] += small;
					e_bnoise[b] += small * 0.8f;
					e_bnd[b] = std::exp(-1.0f / (0.0035f * sr));
				}
				if (e_bspike[b] > 1e-4f || e_bnoise[b] > 1e-4f) {
					e_bspike[b] *= bang_decay;
					e_bnoise[b] *= e_bnd[b];
					const float bs = (e_bspike[b] + e_blp[b].lp(rng.bi()) * e_bnoise[b] * 2.2f) * b_scale;
					if (pipe > 0.0f) {
						flow[b] += bs * (1.0f - bang_at);
						bang_tail[b] = bs * bang_at;
					} else {
						flow[b] += bs;
					}
				}
			}
			if (pipe > 0.0f) {
				float in[2] = { flow[0], flow[1] }, mid[2] = { 0.0f, 0.0f };
				for (int b = 0; b < nb; b++) {
					mid[b] = e_col[b].process(e_hdr[b].process(in[b], stretch), stretch);
				}
				if (nb == 2 && (xmix > 0.0f || hmix > 0.0f)) {
					// Duals joined: an X-pipe mixes the two banks (each pipe carries both: smoother,
					// an octave up where the banks fire unevenly), an H-pipe only balances the low end.
					const float a = mid[0], c2 = mid[1];
					e_hlp[0] += (a - e_hlp[0]) * h_k;
					e_hlp[1] += (c2 - e_hlp[1]) * h_k;
					mid[0] = a + xmix * (c2 - a) + hmix * (e_hlp[1] - e_hlp[0]);
					mid[1] = c2 + xmix * (a - c2) + hmix * (e_hlp[0] - e_hlp[1]);
				}
				for (int b = 0; b < nb; b++) {
					const float x = in[b];
					float y = mid[b];
					// The muffler: a chamber that rings back the same way up, packing that eats the top.
					const float c = e_cham[b].process(y, 1.0f / stretch);
					y = y + cham_g * (c - y);
					if (chambered > 0.01f) {
						// A chambered box: the wave that crosses the chamber meets the one that went
						// straight on half a wave late at c / 4L, 3c / 4L...: the hollow, notched tone.
						e_chh[b][e_chw] = y;
						int cd = (int)e_cham[b].d;
						cd = cd < 4 ? 4 : (cd > 1000 ? 1000 : cd);
						y += chambered * 0.5f * (e_chh[b][(e_chw - cd) & 1023] - y);
					}
					e_mufz[b] += (y - e_mufz[b]) * muf_k;
					e_mufz2[b] += (e_mufz[b] - e_mufz2[b]) * muf_k;
					float m = e_mufz2[b];
					if (res_d > 0.0f) {
						m -= res_d * e_res[b].q * e_res[b].band(m); // the resonator: a notch at the drone
					}
					y = e_tail[b].process(m + bang_tail[b] * 1.6f, stretch);
					if (steep > 0.01f) {
						// Steepening: the loud part of the wave travels faster than the quiet part, so
						// the pulse's front catches itself up on the way down the pipe.
						const float ay = y < 0.0f ? -y : y;
						e_stpk[b] = ay > e_stpk[b] ? ay : e_stpk[b] * st_rel + 1e-9f;
						e_sthist[b][e_stw] = y;
						float rd = (float)e_stw - 128.0f + clampf(steep * (y / e_stpk[b]), -124.0f, 124.0f);
						if (rd < 0.0f) {
							rd += 512.0f;
						}
						const int i0 = (int)rd;
						const float f = rd - (float)i0;
						y = e_sthist[b][i0 & 511] + (e_sthist[b][(i0 + 1) & 511] - e_sthist[b][i0 & 511]) * f;
						// (The shock front is never perfectly sharp: the top octave is lost in the pipe.)
						e_stlp[b] += (y - e_stlp[b]) * st_k;
						y = e_stlp[b];
					}
					flow[b] = x + (y - x) * pipe;
				}
			}
			e_stw = (e_stw + 1) & 511;
			e_chw = (e_chw + 1) & 1023;
			e_pop_env *= pop_decay;
			const float noise = rng.bi();
			// With recorded pulses the chain is Engine Simulator's to the letter: its noise, its filters.
			const float r = table ? e_airbw.lp(noise) : e_air.lp(noise) * 3.2f;
			const float r_mixed = airn * r + (1.0f - airn);
			const float popn = e_pop_lp.lp(rng.bi()) * e_pop_env * 2.5f;
			if (fir_w == 0) {
				fir_w = fir_n;
			}
			fir_w--;
			for (int b = 0; b < nb; b++) {
				// Engine Simulator's chain from here: input low-pass, jitter, dc, derivative, air noise.
				float f_in = table ? e_bw[b].lp(flow[b]) : e_aa[b].lp(flow[b]);
				e_hist[b][e_hoff] = f_in;
				float js = e_jn[b].lp(rng.uni() * 9.0f * jitter);
				int j0 = (int)js;
				float jf = js - (float)j0;
				float v0 = e_hist[b][(e_hoff - j0) & 15];
				float v1 = e_hist[b][(e_hoff - j0 - 1) & 15];
				float f = v0 + (v1 - v0) * jf;
				float f_dc = f - e_dc[b].lp(f);
				float f_p = (f - e_prev[b]) * (table ? sr : d_scale);
				e_prev[b] = f;
				float v = f_p * dfmix + f_dc * r_mixed * (1.0f - dfmix) + popn;
				fir_buf[b][fir_w] = v;
				fir_buf[b][fir_w + fir_n] = v;
				float y = fir_n > 0 ? fir_dot(fir, fir_buf[b] + fir_w, fir_n) * 3.0f : v;
				// What doesn't go through the recorded response still leaves through a pipe's end: the
				// raw chain signal is all edge, so it loses its top octaves first.
				e_dir[b] += (v - e_dir[b]) * dir_k;
				out += conv * y + (1.0f - conv) * e_dir[b] * 1.6f;
			}
			e_hoff = (e_hoff + 1) & 15;
		} else if (part == PART_INTAKE) {
			float gulp = 0.0f;
			for (int i = 0; i < e_ncyl; i++) {
				const float *c = e_cfg + C_CYL0 + i * 4;
				float ph = e_theta - c[0] - e_cycle * 0.5f;
				if (ph < 0.0f) {
					ph += e_cycle;
				}
				if (ph < in_w) {
					float t = ph / in_w;
					gulp += 4.0f * t * (1.0f - t);
				}
			}
			const float mflow = clampf(e_load, 0.0f, 2.0f) * (0.25f + 0.75f * rn);
			const float fl = gulp * mflow;
			const float x = fl - e_dc[0].lp(fl);
			const float res = e_plenum.band(x) * 1.6f + e_runner.band(x) * 1.0f + x * (0.15f + 0.6f * open);
			const float rush = e_rush.band(rng.bi()) * mflow * (0.35f + 0.5f * gulp);
			const float plate = 0.06f + 0.94f * std::sqrt(e_thr);
			out = (res + rush * (0.6f + 0.8f * open)) * plate * (1.0f - 0.55f * turbo) * 0.8f;
		} else {
			e_tick_env *= tick_decay;
			e_alt_ph += e_rpm / 60.0f * 17.3f / sr;
			if (e_alt_ph >= 1.0f) {
				e_alt_ph -= 1.0f;
			}
			out = (e_m1.tick() + e_m2.tick() + e_m3.tick()) * 0.9f + e_tickf.high(rng.bi()) * e_tick_env * 0.12f + std::sin(e_alt_ph * TAU) * 0.012f * rn;
		}

		// --- the real thing, when it is running and keeping up (ext_audio.h): faded in over the
		// voice's own exhaust, each at its own level so the swap is only a change of character.
		float x_in = 0.0f;
		if (ext_on) {
			const int have = (int)(ext->wpos.load(std::memory_order_relaxed) - ext_r);
			if (e_xstarved && have >= ext_need) {
				e_xstarved = false;
			}
			if (!e_xstarved && have >= ext_step) {
				for (int k = 0; k < ext_step; k++) {
					x_in += ext->ring[(ext_r + k) & (EXT_LEN - 1)];
				}
				x_in *= 1.0f / (float)ext_step;
				ext_r += ext_step;
				e_xlast = x_in;
				e_xmix += (1.0f - e_xmix) * k_xmix;
			} else {
				if (!e_xstarved) {
					e_xstarved = true;
					ext->underruns.fetch_add(1, std::memory_order_relaxed);
				}
				e_xlast *= 0.99f;
				x_in = e_xlast;
				e_xmix += (0.0f - e_xmix) * k_xmix;
			}
			if (table) {
				// (It comes at its true level, es_stream.cpp: the same slow trim as the tables.)
				e_xatt = e_xtrim.step(x_in / e_exp, clean && !e_xstarved, warm, k_tfast, k_tslow) / e_exp;
			} else {
				e_xpeak += (x_in * x_in - e_xpeak) * k_lvl;
				e_xatt += (clampf(0.19f / std::sqrt(e_xpeak + 1e-7f), 1e-6f, 50.0f) - e_xatt) * 0.002f;
			}
		} else if (e_xmix > 0.0f) {
			e_xmix += (0.0f - e_xmix) * k_xmix;
			if (e_xmix < 1e-4f) {
				e_xmix = 0.0f;
				e_xstarved = true;
			}
			e_xlast *= 0.99f;
			x_in = e_xlast;
		}

		// --- level: Engine Simulator's leveller evens everything out; the game wants some of the
		// engine's own dynamics back (E_DYN, the "engine dynamics" setting).
		// (On loudness, not peaks: a twelve and a twin then come out as loud as each other.)
		const float lvl = std::sqrt(0.12f + 0.88f * clampf(e_load, 0.0f, 1.0f)) * (0.55f + 0.45f * rn);
		const float spin = running ? 1.0f : clampf(e_rpm / 600.0f, 0.0f, 1.0f);
		if (table) {
			// With recorded pulses there is no leveller in the sound at all. An automatic gain that
			// follows what just came out (even over 0.2 s) rides every blip, lift and cut back to
			// the same loudness, which is what "compressed" sounds like. The gain here follows what
			// the engine was ASKED for instead: one over how loud its tables are at these revs and
			// this throttle (so every setting comes out at the level the game wants), times a trim
			// that only learns the chain's own gain, slowly, while the engine runs clean.
			e_exp += (exp_t - e_exp) * k_exp;
			const float want = lvl * (1.0f - dyn) + dyn * 3.0f * clampf(e_load, 0.03f, 1.2f) * (0.3f + 0.7f * rn);
			const float g = e_trim.step(out / e_exp, clean, warm, k_tfast, k_tslow) / e_exp * want;
			float v = out * g;
			if (e_xmix > 0.0f) {
				v = v * (1.0f - e_xmix) + x_in * e_xatt * want * e_xmix;
			}
			// Clean up to 0.6 of full scale, a soft knee over that (the old tanh squashed every peak).
			v *= spin * 0.98f;
			const float a = v < 0.0f ? -v : v;
			if (a > 0.6f) {
				const float y = 0.6f + 0.4f * fast_tanh((a - 0.6f) * 2.5f);
				v = v < 0.0f ? -y : y;
			}
			mono[s] = v;
			continue;
		}
		e_peak += (out * out - e_peak) * k_lvl;
		float att = clampf(0.19f / std::sqrt(e_peak + 1e-7f), 0.2f, 8.0f);
		e_att += (att - e_att) * 0.002f;
		const float g = (e_att * lvl) * (1.0f - dyn) + 0.9f * dyn;
		if (e_xmix > 0.0f) {
			const float gx = e_xatt * (lvl * (1.0f - dyn) + dyn * 3.0f * clampf(e_load, 0.03f, 1.2f) * (0.3f + 0.7f * rn));
			mono[s] = fast_tanh((out * g * (1.0f - e_xmix) + x_in * gx * e_xmix) * spin * 1.4f) * 0.7f;
		} else {
			mono[s] = fast_tanh(out * g * spin * 1.4f) * 0.7f;
		}
	}
	if (ext_on) {
		ext->rpos.store(ext_r, std::memory_order_relaxed);
	}
}

// One layer of the recorded tire: three overlapping grains (Hann windows a third apart, so their
// power adds up flat), each a slice of the recording from a random place, played at `rate`. No loop
// point, no two seconds the same, and the pitch can go anywhere without a seam.
float Voice::grain_layer(int slot, float rate, float len_s) {
	const float *src = t_src[slot]->d.data() + t_lo[slot];
	GrainLayer &L = t_gl[slot];
	const int size = t_hi[slot] - t_lo[slot];
	const float dph = 1.0f / (len_s * sr);
	const float span = len_s * sr * 2.2f + 8.0f; // room for the fastest grain
	float out = 0.0f;
	for (int g = 0; g < 3; g++) {
		L.ph[g] += dph;
		if (L.ph[g] >= 1.0f || !L.live) {
			if (L.ph[g] >= 1.0f) {
				L.ph[g] -= 1.0f;
			}
			const float room = (float)size - span;
			L.pos[g] = room > 1.0f ? rng.uni() * room : 0.0f;
			L.rate[g] = 1.0f + 0.03f * rng.bi();
		}
		const float w = 0.5f - 0.5f * std::cos(TAU * L.ph[g]);
		int i = (int)L.pos[g];
		if (i >= size - 1) {
			L.pos[g] = 0.0f;
			i = 0;
		}
		const float f = L.pos[g] - (float)i;
		out += (src[i] + (src[i + 1] - src[i]) * f) * w;
		L.pos[g] += clampf(rate * L.rate[g], 0.25f, 2.2f);
	}
	L.live = true;
	return out * 0.943f; // 1 / sqrt(3 * 0.375)
}

// The tire built from the recordings (T_GRAIN): the same recorded roll, squeal and wheelspin the
// loops play, as grains, per wheel, driven by that wheel's own speed, slip and load.
// The owner's pitch / tone dials (P_PITCH, P_TONE): multipliers, 1 when not set.
static inline float dial(Shared &sh, int i) {
	const float v = sh.p[i].load();
	return v > 0.0f ? clampf(v, 0.25f, 4.0f) : 1.0f;
}

void Voice::gen_tire_grains(Shared &sh, float *mono, int n) {
	const float speed_t = clampf(sh.p[T_SPEED].load(), 0.0f, 120.0f);
	const float slip_t = clampf(sh.p[T_SLIP].load(), 0.0f, 60.0f);
	const float load_t = clampf(sh.p[T_LOAD].load(), 0.0f, 2.5f);
	const float hard = clampf(sh.p[T_HARD].load(), 0.0f, 1.0f);
	const float soft = clampf(sh.p[T_SOFT].load() + sh.p[T_SNOW].load(), 0.0f, 1.0f);
	const float wet = clampf(sh.p[T_WET].load(), 0.0f, 1.0f);
	const float pitch = clampf(sh.p[T_PITCH].load() * dial(sh, P_PITCH), 250.0f, 1600.0f) / 720.0f;
	const float tz = dial(sh, P_TONE);
	const float rough = clampf(sh.p[T_ROUGH].load(), 0.0f, 1.0f);
	const float spin_t = clampf(sh.p[T_SPIN].load(), 0.0f, 1.0f);
	const float k = 1.0f - std::exp(-1.0f / (0.03f * sr));
	const float ka = 1.0f - std::exp(-1.0f / (0.05f * sr));
	for (int s = 0; s < n; s++) {
		t_speed += (speed_t - t_speed) * k;
		t_slip += (slip_t - t_slip) * k;
		t_load += (load_t - t_load) * k;
		t_spin += (spin_t - t_spin) * k;
		if ((t_block++ & 63) == 0) {
			t_wander += (rng.bi() * 0.04f - t_wander) * 0.03f;
			t_hiss.set(clampf(5200.0f * tz, 1500.0f, 12000.0f), 0.7f, sr);
		}
		const float ld = clampf(t_load, 0.0f, 1.8f);
		// Rolling: +7 dB per doubling of speed, full at 68 mph; a tire being worked (slipping a
		// little, loaded up) rolls louder and a touch higher: the scrub before the squeal.
		const float rv = std::pow(clampf(t_speed / 30.0f, 0.0f, 1.4f), 1.2f);
		const float work = smooth(0.6f, 5.0f, t_slip) * clampf(ld, 0.0f, 1.4f);
		const float sk = clampf((t_slip - 1.5f) / 6.0f, 0.0f, 1.0f);
		const float grip_road = hard * (1.0f - 0.7f * wet);
		const float a_roll = (rv * (0.55f + 0.45f * ld) * (1.0f + 0.8f * rough) + 0.5f * work * clampf(t_speed / 6.0f, 0.0f, 1.0f)) * hard;
		const float a_soft = (rv * (0.55f + 0.45f * ld) + 0.6f * sk) * soft;
		const float a_sq = sk * (1.0f - t_spin) * grip_road * clampf(ld, 0.0f, 1.3f);
		const float a_spin = sk * t_spin * grip_road * clampf(ld, 0.2f, 1.3f);
		t_gamp4[GB_ROLL] += (a_roll - t_gamp4[GB_ROLL]) * ka;
		t_gamp4[GB_SOFT] += (a_soft - t_gamp4[GB_SOFT]) * ka;
		t_gamp4[GB_SQUEAL] += (a_sq - t_gamp4[GB_SQUEAL]) * ka;
		t_gamp4[GB_SPIN] += (a_spin - t_gamp4[GB_SPIN]) * ka;
		float out = 0.0f;
		if (t_gamp4[GB_ROLL] > 0.003f && t_src[GB_ROLL]) {
			out += grain_layer(GB_ROLL, 0.6f + 0.55f * clampf(rv, 0.0f, 1.2f) + 0.12f * work, 0.45f) * t_gamp4[GB_ROLL] * 0.4f;
		} else {
			t_gl[GB_ROLL].live = false;
		}
		if (t_gamp4[GB_SOFT] > 0.003f && t_src[GB_SOFT]) {
			out += grain_layer(GB_SOFT, 0.7f + 0.4f * clampf(rv, 0.0f, 1.2f), 0.4f) * t_gamp4[GB_SOFT] * 0.5f;
		} else {
			t_gl[GB_SOFT].live = false;
		}
		if (t_gamp4[GB_SQUEAL] > 0.003f && t_src[GB_SQUEAL]) {
			// Lower the harder the tire is loaded, higher the faster the rubber slides, never still.
			const float r = pitch * (0.72f + 0.2f * clampf(t_speed / 15.0f, 0.0f, 1.0f) + 0.15f * sk - 0.07f * clampf(ld - 1.0f, -0.5f, 0.8f)) * (1.0f + t_wander);
			out += grain_layer(GB_SQUEAL, r, 0.16f) * t_gamp4[GB_SQUEAL] * 0.75f;
		} else {
			t_gl[GB_SQUEAL].live = false;
		}
		if (t_gamp4[GB_SPIN] > 0.003f && t_src[GB_SPIN]) {
			out += grain_layer(GB_SPIN, pitch * (0.85f + 0.35f * clampf(t_slip / 25.0f, 0.0f, 1.0f)), 0.14f) * t_gamp4[GB_SPIN] * 0.75f;
		} else {
			t_gl[GB_SPIN].live = false;
		}
		if (wet > 0.001f) {
			out += t_hiss.high(rng.bi()) * wet * clampf(rv, 0.0f, 1.2f) * 0.05f;
		}
		mono[s] = fast_tanh(out);
	}
}

void Voice::gen_tire(Shared &sh, float *mono, int n) {
	if (sh.p[T_GRAIN].load() > 0.5f && (t_src[GB_ROLL] || t_src[GB_SQUEAL])) {
		gen_tire_grains(sh, mono, n);
		return;
	}
	// A rolling tire is mostly one soft band of pink noise that climbs with the speed, with a faint
	// hum under it; the surface and the slip change the band, they don't add a kit of effects.
	const float speed_t = clampf(sh.p[T_SPEED].load(), 0.0f, 120.0f);
	const float slip_t = clampf(sh.p[T_SLIP].load(), 0.0f, 60.0f);
	const float load_t = clampf(sh.p[T_LOAD].load(), 0.0f, 2.5f);
	const float hard = clampf(sh.p[T_HARD].load(), 0.0f, 1.0f);
	const float gravel = clampf(sh.p[T_GRAVEL].load(), 0.0f, 1.0f);
	const float soft = clampf(sh.p[T_SOFT].load(), 0.0f, 1.0f);
	const float wet = clampf(sh.p[T_WET].load(), 0.0f, 1.0f);
	const float pz = dial(sh, P_PITCH), tz = dial(sh, P_TONE);
	const float pitch = clampf(sh.p[T_PITCH].load() * pz, 250.0f, 1600.0f);
	const float tzr = std::sqrt(tz); // (a harder tread: the roar's band sits a little higher, with a hiss over it)
	const float rough = clampf(sh.p[T_ROUGH].load(), 0.0f, 1.0f);
	const float snow = clampf(sh.p[T_SNOW].load(), 0.0f, 1.0f);
	const float k = 1.0f - std::exp(-1.0f / (0.03f * sr));
	const float loose = clampf(gravel + soft * 0.6f + snow * 0.5f, 0.0f, 1.0f);
	for (int s = 0; s < n; s++) {
		t_speed += (speed_t - t_speed) * k;
		t_slip += (slip_t - t_slip) * k;
		t_load += (load_t - t_load) * k;
		const float kmh = t_speed * 3.6f;
		if ((t_block++ & 63) == 0) {
			const float bt = 64.0f / sr;
			t_wk += (rng.bi() - t_wk) * bt / 0.7f;
			// The roar: 110 Hz walking up to 420 with the speed; lower and wider on a loose road.
			t_roll.set(clampf((110.0f + 1.2f * kmh) * pz * tzr * (1.0f - 0.3f * loose) * (1.0f + 0.25f * rough) * (1.0f + 0.08f * t_wk), 50.0f, 900.0f), 1.2f - 0.4f * loose, sr);
			// Stones and crust under the tread: a band of crunch, not clicks.
			t_crunch.set(clampf((1500.0f - 800.0f * snow + 6.0f * kmh) * tz * (1.0f + 0.2f * t_wk), 400.0f, 6000.0f), 1.0f, sr);
			t_scrub.set(clampf((380.0f + 14.0f * t_slip) * pz, 200.0f, 1800.0f), 1.3f, sr);
			// The howl sits lower the harder the tire is worked and wanders a little.
			t_wander += (rng.bi() * 0.05f - t_wander) * 0.03f;
			const float f0 = pitch * (1.0f - 0.14f * clampf(t_slip / 12.0f, 0.0f, 1.0f) - 0.08f * clampf(t_load - 1.0f, -0.5f, 1.0f) + t_wander);
			t_sq1.set(f0, 9.0f, sr);
			t_sq2.set(f0 * 2.07f, 6.0f, sr);
		}
		const float w = rng.bi();
		const float pk = t_pink.next(w) * 3.0f;
		const float ld = clampf(t_load, 0.0f, 1.8f);
		const float roll = clampf(kmh / 220.0f, 0.0f, 1.2f);
		t_hum += clampf(30.0f + 0.6f * kmh, 30.0f, 150.0f) / sr * TAU;
		if (t_hum > PI) {
			t_hum -= TAU;
		}
		float out = (2.0f * t_roll.band(pk) + 0.12f * std::sin(t_hum) * hard) * roll * (0.55f + 0.45f * ld) * (1.0f + 0.9f * rough + 0.5f * loose);
		// Loose stuff: the crunch swells and dies at random, more of it thrown when the tire slides.
		if (loose > 0.001f) {
			t_cw += (w - t_cw) * 0.004f; // (a slow random: about 30 Hz)
			const float swell = clampf(0.6f + 14.0f * t_cw, 0.15f, 1.6f);
			const float amt = (clampf(kmh / 90.0f, 0.0f, 1.0f) * 0.5f + smooth(0.5f, 8.0f, t_slip) * 0.9f) * (gravel + 0.35f * snow + 0.25f * soft);
			out += t_crunch.band(pk) * swell * amt * 0.55f;
		}
		// Sliding on a hard road: a scrub first, the howl once the rubber is really going.
		const float grip_road = hard * (1.0f - 0.7f * wet);
		if (t_slip > 0.3f) {
			out += t_scrub.band(pk) * smooth(0.8f, 6.0f, t_slip) * ld * (0.5f * grip_road + 0.25f * loose);
		}
		const float sq_t = smooth(2.5f, 7.0f, t_slip) * (1.0f - 0.5f * smooth(12.0f, 24.0f, t_slip)) * grip_road * clampf(ld, 0.0f, 1.3f);
		t_sq += (sq_t - t_sq) * 0.001f;
		if (t_sq > 0.002f) {
			// Stick-slip of the tread blocks: noise ringing two wide resonances (a pure tone here is
			// what sounds like a synth).
			out += (t_sq1.band(pk) * 0.2f + t_sq2.band(pk) * 0.07f) * t_sq;
		}
		if (wet > 0.001f || tz > 1.01f) {
			out += t_hiss.high(w) * (wet * 0.12f + (tz > 1.0f ? 0.05f * (tz - 1.0f) : 0.0f)) * roll;
		}
		mono[s] = fast_tanh(out * 0.25f);
	}
}

void Voice::gen_wind(Shared &sh, float *mono, int n) {
	// Wind is pink noise through three bands that slide up with the speed, each one's pitch
	// wandering on its own, with gusts; next to nothing at 30 mph, a roar at 120 (speed cubed).
	const float speed_t = clampf(sh.p[W_SPEED].load(), 0.0f, 120.0f);
	const float open = clampf(sh.p[W_OPEN].load(), 0.0f, 1.0f);
	const float yaw = clampf(sh.p[W_YAW].load(), 0.0f, 1.0f);
	const float k = 1.0f - std::exp(-1.0f / (0.1f * sr));
	w_speed += (speed_t - w_speed) * (n * k > 1.0f ? 1.0f : n * k);
	const float kmh = w_speed * 3.6f;
	const float pz = dial(sh, P_PITCH), tz = dial(sh, P_TONE);
	const float lvl = std::pow(clampf(kmh / 250.0f, 0.0f, 1.2f), 3.0f) * (1.0f + 0.6f * yaw);
	// A window down at speed thumps: the cabin is a bottle and the air blows across its neck.
	const float buffet = open * smooth(12.0f, 22.0f, w_speed) * (1.0f - 0.6f * smooth(35.0f, 55.0f, w_speed));
	for (int s = 0; s < n; s++) {
		const float w = rng.bi();
		const float pk = w_pink.next(w) * 3.0f;
		if ((w_n++ & 63) == 0) {
			const float bt = 64.0f / sr;
			w_k0 += (rng.bi() - w_k0) * bt / 0.35f;
			w_k1 += (rng.bi() - w_k1) * bt / 0.8f;
			w_k2 += (rng.bi() - w_k2) * bt / 1.6f;
			w_ka += (rng.bi() - w_ka) * bt / 0.5f;
			w_gustv *= 1.0f - bt / 0.6f;
			if (rng.uni() > 0.9925f - 0.005f * clampf(kmh / 200.0f, 0.0f, 1.0f) - 0.004f * yaw) {
				w_gustv = clampf(w_gustv + 0.5f + 0.5f * rng.uni(), 0.0f, 1.0f);
			}
			const float i = std::sqrt(kmh / 120.0f > 0.2f ? kmh / 120.0f : 0.2f);
			w_lo.set(clampf(170.0f * i * pz * (1.0f + 0.18f * w_k2), 60.0f, 1200.0f), 2.2f, sr);
			w_mid.set(clampf(520.0f * i * pz * (1.0f + 0.22f * w_k1), 150.0f, 3200.0f), 3.5f, sr);
			w_hi.set(clampf(1250.0f * i * pz * tz * (1.0f + 0.3f * w_k0 + 0.15f * w_gustv), 300.0f, 9000.0f), 6.0f, sr);
			w_glass.set(240.0f + 60.0f * w_k2, 1.8f, sr);
		}
		const float amp = lvl * (0.75f + 0.25f * w_ka + 0.6f * w_gustv);
		const float lo = w_lo.band(pk), mid = w_mid.band(pk), hi = w_hi.band(pk);
		// Out in it (a window gone, or heard from outside): all three bands and a low rumble.
		w_rum += (pk - w_rum) * 0.012f;
		const float air = (2.6f * lo + 2.2f * mid + 1.3f * hi * (0.6f + 0.4f * w_gustv) + 0.5f * fast_tanh(6.0f * w_rum)) * 1.1f;
		// Behind glass: the low bands and the pane's own hum, the top taken off.
		w_lp += (2.2f * lo + 1.2f * mid + 2.5f * w_glass.band(pk) - w_lp) * 0.09f;
		const float cab = (1.4f * w_lp + 0.25f * mid) * 0.9f;
		float out = (cab + (air - cab) * open) * amp;
		if (buffet > 0.001f) {
			w_buf_ph += 17.0f / sr;
			if (w_buf_ph >= 1.0f) {
				w_buf_ph -= 1.0f;
			}
			out += std::sin(w_buf_ph * TAU) * buffet * 0.3f + w_low.lp(pk) * buffet * 2.0f * (0.5f + 0.5f * std::sin(w_buf_ph * TAU));
		}
		mono[s] = fast_tanh(out * 0.32f);
	}
}

void Voice::gen_turbo(Shared &sh, float *mono, int n) {
	const float shaft_t = clampf(sh.p[U_SHAFT].load(), 0.0f, 1.3f);
	const float flow = clampf(sh.p[U_FLOW].load(), 0.0f, 1.5f);
	const float size = clampf(sh.p[U_SIZE].load(), 0.0f, 1.0f);
	const float pz = dial(sh, P_PITCH), tz = dial(sh, P_TONE);
	const float wg_t = clampf(sh.p[U_WG].load(), 0.0f, 1.5f);
	const float dump = clampf(sh.p[U_DUMP].load(), 0.0f, 1.0f);
	const float k = 1.0f - std::exp(-1.0f / (0.02f * sr));
	const float vent_d = std::exp(-1.0f / (0.22f * sr));
	// The wastegate: hot exhaust forced through a small valve round the turbine. Dumped to the air
	// it is a bright tearing rasp; plumbed back into the downpipe a dull roar under the exhaust. Near
	// its cracking pressure the valve dances on its seat (the chatter, a few dozen times a second).
	u_wgf.set(clampf((1500.0f + 1700.0f * dump) * tz, 400.0f, 7000.0f), 0.7f + 0.5f * dump, sr);
	u_wg_lp.set(35.0f, sr);
	const float flut_d = std::exp(-1.0f / (0.45f * sr));
	for (int s = 0; s < n; s++) {
		u_shaft += (shaft_t - u_shaft) * k;
		const float nz = rng.bi();
		u_fm += (nz * 0.01f - u_fm) * 0.01f;
		const float f = clampf((1700.0f + 7600.0f * u_shaft) * (1.0f - 0.45f * size) * pz, 200.0f, 0.42f * sr) * (1.0f + u_fm);
		u_ph += f / sr;
		if (u_ph >= 1.0f) {
			u_ph -= 1.0f;
		}
		const float a = u_shaft * u_shaft * std::sqrt(u_shaft);
		float out = (std::sin(u_ph * TAU) + 0.3f * std::sin(u_ph * 2.0f * TAU)) * a * 0.1f;
		out += u_hiss.band(nz) * flow * u_shaft * 0.3f * tz;
		u_wgv += (wg_t - u_wgv) * k;
		if (u_wgv > 0.002f) {
			// (chatter: strongest when the gate is only just open)
			u_wg_am = u_wg_lp.lp(nz);
			const float chatter = 1.0f + 6.0f * u_wg_am * (1.0f - clampf(u_wgv, 0.0f, 1.0f));
			out += u_wgf.band(nz) * u_wgv * (0.12f + 0.75f * dump) * clampf(chatter, 0.2f, 2.5f);
		}
		if (u_vent_env > 0.001f) {
			if ((s & 15) == 0) {
				u_vent.set(1100.0f + 2600.0f * u_vent_env, 1.2f, sr);
			}
			out += u_vent.band(nz) * u_vent_env * 0.9f;
			u_vent_env *= vent_d;
		}
		if (u_flut_env > 0.001f) {
			// Surge: the air stalls on the wheel and goes back through it in gulps, each one slower.
			u_flut_ph += u_flut_rate / sr;
			if (u_flut_ph >= 1.0f) {
				u_flut_ph -= 1.0f;
				u_flut_rate = u_flut_rate * 0.93f + 0.8f;
			}
			const float pulse = std::exp(-u_flut_ph * 5.0f);
			out += u_flut.band(nz) * pulse * u_flut_env * 1.4f;
			u_flut_env *= flut_d;
		}
		mono[s] = out;
	}
	// Triggers.
	unsigned r = sh.ev_r.load();
	while (r != sh.ev_w.load()) {
		Event e = sh.events[r & 31];
		r++;
		if ((int)e.type == 0) {
			u_vent_env = clampf(e.a, 0.0f, 1.5f);
		} else {
			u_flut_env = clampf(e.a, 0.0f, 1.5f);
			u_flut_rate = 27.0f + 6.0f * rng.uni();
			u_flut_ph = 0.0f;
		}
	}
	sh.ev_r.store(r);
}

// The gearbox, the final drive and the prop shaft (the structure of keir.is/revving's gear whine,
// our own code): the pair in mesh sings at teeth x shaft speed with a stack of harmonics that
// thins out as it climbs, a second mesh a little sharp of it, the input pair under it, and a band
// of noise at the same pitch. Run-out on both shafts makes it waver; it is loud on the drive side,
// less than half that on the overrun, and a murmur with no torque through it. The case rings.
void Voice::gen_gear(Shared &sh, float *mono, int n) {
	const float pz = dial(sh, P_PITCH), tz = dial(sh, P_TONE);
	const float mesh_t = clampf(sh.p[G_MESH_HZ].load() * pz, 0.0f, 9000.0f);
	const float shaft = clampf(sh.p[G_SHAFT_HZ].load(), 0.0f, 400.0f);
	const float load_t = clampf(sh.p[G_LOAD].load(), -1.5f, 1.5f);
	const float straight = clampf(sh.p[G_STRAIGHT].load(), 0.0f, 1.0f);
	const float diff_t = clampf(sh.p[G_DIFF_HZ].load() * pz, 0.0f, 4000.0f);
	const float out_hz = clampf(sh.p[G_OUT_HZ].load(), 0.0f, 400.0f);
	const float prop = clampf(sh.p[G_PROP_HZ].load(), 0.0f, 400.0f);
	const float k = 1.0f - std::exp(-1.0f / (0.02f * sr));
	const float dt = 1.0f / sr;
	const float lvl = 0.2f + 0.8f * straight; // cut straight they scream, cut on a slant they hum
	const int comb_n = (int)(0.0043f * sr) < 255 ? (int)(0.0043f * sr) : 255;
	g_c1.set(clampf(820.0f * tz, 250.0f, 3000.0f), 2.5f, sr);
	g_c2.set(clampf(1650.0f * tz, 500.0f, 6000.0f), 3.0f, sr);
	for (int s = 0; s < n; s++) {
		g_mesh += (mesh_t - g_mesh) * k;
		g_diff += (diff_t - g_diff) * k;
		g_load += (load_t - g_load) * k;
		if ((g_n++ & 63) == 0) {
			g_nz.set(clampf(g_mesh, 60.0f, 0.4f * sr), 6.0f, sr);
		}
		const float nz = rng.bi();
		g_sho += out_hz * dt;
		g_sho -= (float)(int)g_sho;
		g_sh += shaft * dt;
		g_sh -= (float)(int)g_sh;
		const float o = g_sho * TAU, r = g_sh * TAU;
		const float runout = 0.3f * std::sin(o) + 0.15f * std::sin(2.0f * o + 1.3f) + 0.12f * std::sin(r + 0.5f);
		g_wob += (nz - g_wob) * 0.002f;
		g_ph += g_mesh * (1.0f + 0.003f * g_wob + 0.004f * std::sin(o + 2.0f)) * dt;
		g_ph -= (float)(int)g_ph;
		g_ph2 += 1.12f * g_mesh * (1.0f + 0.003f * std::sin(r)) * dt;
		g_ph2 -= (float)(int)g_ph2;
		const float in_mesh = shaft * 23.0f;
		g_phin += in_mesh * (1.0f + 0.003f * std::sin(r + 1.7f)) * dt;
		g_phin -= (float)(int)g_phin;
		const float m = g_load < 0.0f ? -g_load : g_load;
		const float side = g_load > 0.0f ? 1.0f : 0.45f;
		g_am += (0.5f * nz - g_am) * 0.0007f;
		const float waver = clampf(1.0f + 9.0f * g_am, 0.3f, 1.8f) * (1.0f + runout);
		const float wv = clampf(waver, 0.5f, 1.5f);
		const float e = out_hz / 68.0f;
		float v = e < 1.0f ? e * e * e : std::pow(e, 1.3f);
		v = v < 1.4f ? v : 1.4f;
		const float low = clampf(1.0f - g_mesh / 1000.0f, 0.0f, 1.0f); // a low mesh is rich, a high one nearly pure
		const float torque = 0.03f + 0.36f * std::pow(m, 0.7f) * side;
		const float p = g_ph * TAU, u = g_ph2 * TAU, q = g_phin * TAU;
		// (P_TONE: the teeth's finish. Rough or worn ones put more into the harmonics over the mesh.)
		float tone = std::sin(p) + tz * ((0.08f + 0.45f * low) * std::sin(2.0f * p + 0.4f) + (0.035f + 0.35f * low) * std::sin(3.0f * p + 1.1f) + (0.05f + 0.25f * low) * std::sin(4.0f * p + 2.0f) + 0.2f * low * std::sin(5.0f * p + 2.6f)) + 0.25f * std::sin(u);
		tone *= lvl * v * torque * waver * smooth(120.0f, 500.0f, g_mesh);
		float pin = in_mesh / 1500.0f;
		pin = std::pow(pin, 1.3f);
		pin = pin < 1.4f ? pin : 1.4f;
		tone += lvl * 0.3f * pin * (v < 1.0f ? v : 1.0f) * torque * (1.0f + 0.25f * std::sin(r)) * wv * (std::sin(q) + 0.1f * std::sin(2.0f * q + 0.9f));
		const float free = 1.0f - (m < 1.0f ? m : 1.0f);
		tone += g_nz.band(nz) * lvl * v * (0.08f + 0.1f * low + 0.25f * free * free) * wv;
		// The case: two resonances and a short ring.
		const float body = 2.2f * g_c1.band(tone) + 1.6f * g_c2.band(tone);
		const float t = 0.6f * tone + body + 0.45f * g_comb[g_ci];
		g_clp += (t - g_clp) * 0.35f;
		g_comb[g_ci] = g_clp;
		g_ci = (g_ci + 1) % comb_n;
		float out = 0.36f * t;
		// The final drive: a hypoid pair's moan, louder pulling than coasting.
		g_dph += g_diff * dt;
		g_dph -= (float)(int)g_dph;
		const float d = g_dph * TAU;
		out += (std::sin(d) + 0.3f * std::sin(2.0f * d + 0.7f)) * (0.04f + 0.3f * m * side) * (1.0f + 0.5f * runout) * smooth(80.0f, 400.0f, g_diff) * 0.3f;
		// A prop shaft: twice a turn through its joints, felt as much as heard.
		if (prop > 0.0f) {
			g_pph += prop * dt;
			g_pph -= (float)(int)g_pph;
			const float pp = g_pph * TAU;
			out += (0.5f * std::sin(2.0f * pp) + 0.3f * std::sin(pp + 0.6f)) * (0.06f + 0.2f * m) * smooth(12.0f, 55.0f, prop) * 0.4f;
		}
		mono[s] = out * 0.45f;
	}
}

struct MatMode {
	float hz, decay, gain;
};
struct Material {
	MatMode m[5];
	int n;
	float noise, noise_decay, noise_hz;
};
static const Material MATERIALS[M_COUNT] = {
	{ { { 140, .09f, 1 }, { 310, .07f, .7f }, { 520, .06f, .5f }, { 905, .05f, .35f }, { 1730, .03f, .2f } }, 5, .5f, .008f, 1500 }, // steel panel
	{ { { 1250, .035f, 1 }, { 2740, .03f, .7f }, { 4100, .02f, .5f }, { 6300, .012f, .3f }, { 0, 0, 0 } }, 4, .3f, .0015f, 5000 }, // stone on steel
	{ { { 210, .02f, 1 }, { 480, .015f, .6f }, { 830, .01f, .3f }, { 0, 0, 0 }, { 0, 0, 0 } }, 3, .8f, .006f, 900 }, // plastic
	{ { { 2100, .12f, .6f }, { 3350, .1f, .6f }, { 5200, .08f, .5f }, { 7400, .05f, .4f }, { 960, .03f, .5f } }, 5, .7f, .02f, 6000 }, // glass
	{ { { 115, .035f, 1 }, { 290, .03f, .8f }, { 540, .02f, .4f }, { 1100, .01f, .2f }, { 0, 0, 0 } }, 4, .5f, .005f, 700 }, // wood
	{ { { 780, .008f, .6f }, { 1650, .006f, .5f }, { 3200, .004f, .3f }, { 0, 0, 0 }, { 0, 0, 0 } }, 3, 1.0f, .004f, 2500 }, // rock
	{ { { 62, .05f, 1 }, { 105, .03f, .5f }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }, 2, .8f, .025f, 220 }, // dirt
	{ { { 78, .045f, 1 }, { 165, .028f, .5f }, { 520, .012f, .1f }, { 0, 0, 0 }, { 0, 0, 0 } }, 3, .3f, .004f, 600 }, // suspension clunk (a thud through the body, not a struck bar)
	{ { { 1900, .006f, .6f }, { 3300, .004f, .4f }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }, 2, .5f, .001f, 3000 }, // trim tick
	// Driveline slack taken up: the car's own low thump, hardly any metal in it.
	{ { { 58, .045f, 1 }, { 96, .03f, .5f }, { 310, .008f, .08f }, { 0, 0, 0 }, { 0, 0, 0 } }, 3, .12f, .004f, 500 },
};

void Voice::strike(int material, float strength, float size) {
	if (material < 0 || material >= M_COUNT) {
		return;
	}
	const Material &mt = MATERIALS[material];
	Hit &h = hits[hit_next];
	hit_next = (hit_next + 1) % 10;
	size = clampf(size, 0.25f, 4.0f);
	h.n = mt.n;
	for (int i = 0; i < mt.n; i++) {
		// No two dents ring the same.
		float hz = mt.m[i].hz / size * (0.88f + 0.24f * rng.uni());
		if (hz > sr * 0.45f) {
			hz = sr * 0.45f;
		}
		h.m[i].y1 = h.m[i].y2 = 0.0f;
		h.m[i].set(hz, mt.m[i].decay * (0.7f + 0.3f * size), sr);
		h.m[i].hit(strength * mt.m[i].gain * (0.7f + 0.6f * rng.uni()) * 4.0f);
	}
	h.noise = strength * mt.noise * h_tone;
	h.noise_d = std::exp(-1.0f / (mt.noise_decay * size * sr));
	h.nf.set(clampf(mt.noise_hz / size * h_tone, 60.0f, 0.45f * sr), 1.0f, sr);
	h.life = 0.6f * sr;
}

void Voice::gen_hits(Shared &sh, float *mono, int n) {
	const float pz = dial(sh, P_PITCH);
	h_tone = dial(sh, P_TONE);
	unsigned r = sh.ev_r.load();
	while (r != sh.ev_w.load()) {
		Event e = sh.events[r & 31];
		r++;
		strike((int)e.type, e.a, (e.b > 0.0f ? e.b : 1.0f) / pz);
	}
	sh.ev_r.store(r);
	const float rate = clampf(sh.p[H_STONE_RATE].load(), 0.0f, 200.0f);
	const float energy = clampf(sh.p[H_STONE_ENERGY].load(), 0.0f, 2.0f);
	const float rattle = clampf(sh.p[H_RATTLE].load(), 0.0f, 60.0f);
	const float dt = (float)n / sr;
	if (rate > 0.01f) {
		h_stone_wait -= dt;
		if (h_stone_wait <= 0.0f) {
			const float u = rng.uni();
			strike(rng.uni() < 0.75f ? M_PING : M_TICK, energy * (0.15f + 0.85f * u * u), (0.6f + 1.2f * rng.uni()) / pz);
			h_stone_wait = -std::log(rng.uni() + 1e-6f) / rate;
		}
	}
	if (rattle > 0.01f) {
		h_rattle_wait -= dt;
		if (h_rattle_wait <= 0.0f) {
			strike(rng.uni() < 0.6f ? M_TICK : M_PLASTIC, 0.05f + 0.12f * rng.uni(), (0.8f + 0.8f * rng.uni()) / pz);
			h_rattle_wait = -std::log(rng.uni() + 1e-6f) / rattle;
		}
	}
	memset(mono, 0, sizeof(float) * n);
	for (int i = 0; i < 10; i++) {
		Hit &h = hits[i];
		if (h.life <= 0.0f) {
			continue;
		}
		for (int s = 0; s < n; s++) {
			float y = 0.0f;
			for (int k = 0; k < h.n; k++) {
				y += h.m[k].tick();
			}
			if (h.noise > 1e-4f) {
				y += h.nf.band(rng.bi()) * h.noise * 2.0f;
				h.noise *= h.noise_d;
			}
			mono[s] += y * 0.25f;
		}
		h.life -= (float)n;
	}
	for (int s = 0; s < n; s++) {
		mono[s] = fast_tanh(mono[s]);
	}
}


// The world round the listener, made from what is out there: wind in the leaves and branches (more
// trees, more of it, and it comes in gusts), a soft hiss over open grass, birds by day, crickets on a
// warm evening chirping at the rate the air temperature sets (Dolbear's law), and the low murmur of
// the outdoors that is never quite silence.
void Voice::gen_ambient(Shared &sh, float *mono, int n) {
	const float wind = clampf(sh.p[A_WIND].load(), 0.0f, 35.0f);
	const float trees = clampf(sh.p[A_TREES].load(), 0.0f, 1.0f);
	const float open = clampf(sh.p[A_OPEN].load(), 0.0f, 1.0f);
	const float birds = clampf(sh.p[A_BIRDS].load(), 0.0f, 1.0f);
	const float insects = clampf(sh.p[A_INSECTS].load(), 0.0f, 1.0f);
	const float temp = clampf(sh.p[A_TEMP].load(), -30.0f, 45.0f);
	const float pz = dial(sh, P_PITCH), tz = dial(sh, P_TONE);
	const float dt = 1.0f / sr;
	const float bdt = (float)n * dt;
	if (!a_cr_init) {
		a_cr_init = true;
		a_gust = a_gust_t = 0.8f;
		a_bird_wait = 1.0f + 3.0f * rng.uni();
		for (int i = 0; i < 4; i++) {
			a_cr_ph[i] = rng.uni();
			a_cr_car[i] = 4300.0f + 700.0f * rng.uni();
			a_cr_rate[i] = 0.94f + 0.12f * rng.uni();
			a_cr_amp[i] = 0.3f + 0.7f * rng.uni();
		}
		a_flut.set(11.0f, sr);
	}
	// Gusts: a new strength every second or three, eased into.
	a_gust_wait -= bdt;
	if (a_gust_wait <= 0.0f) {
		a_gust_wait = 0.8f + 2.5f * rng.uni();
		const float u = rng.uni();
		a_gust_t = 0.35f + 1.1f * u * u;
	}
	a_gust += (a_gust_t - a_gust) * (1.0f - std::exp(-bdt / 1.1f));
	const float v = wind * a_gust;
	// Leaves: aerodynamic noise climbs steeply with the wind; branches roar under it.
	const float vr = v / 10.0f;
	const float leaf = trees * clampf(vr * vr * std::sqrt(vr), 0.0f, 4.0f);
	const float branch = trees * clampf(vr * vr, 0.0f, 4.0f);
	const float grass = open * clampf(vr * vr, 0.0f, 4.0f);
	if ((a_n++ & 3) == 0) {
		a_leaf.set(clampf((2200.0f + 900.0f * clampf(vr, 0.0f, 2.0f)) * pz * tz, 600.0f, 9000.0f), 0.55f, sr);
		a_branch.set(clampf(240.0f * pz, 80.0f, 900.0f), 0.8f, sr);
		a_grass.set(clampf(1300.0f * pz * tz, 400.0f, 6000.0f), 0.45f, sr);
		a_floor.set(220.0f, 0.5f, sr);
	}
	// Birds: a song every few seconds, each a run of notes that sweep (or a trill on one note).
	a_bird_wait -= bdt;
	if (birds > 0.01f && a_bird_wait <= 0.0f) {
		a_bird_wait = (0.6f + 4.0f * rng.uni()) / (0.25f + birds);
		for (int b = 0; b < 2; b++) {
			Bird &bd = a_bird[b];
			if (bd.notes > 0) {
				continue;
			}
			const bool trill = rng.uni() < 0.3f;
			bd.notes = trill ? 7 + (int)(8.0f * rng.uni()) : 1 + (int)(5.0f * rng.uni());
			bd.f0 = (2300.0f + 3200.0f * rng.uni()) * pz;
			bd.f1 = bd.f0 * (trill ? 1.0f : 0.7f + 0.6f * rng.uni());
			bd.dur = trill ? 0.022f + 0.012f * rng.uni() : 0.05f + 0.1f * rng.uni();
			bd.gap = trill ? 0.016f + 0.01f * rng.uni() : 0.03f + 0.08f * rng.uni();
			const float far = rng.uni(); // (some close, most further off)
			bd.amp = birds * (0.02f + 0.09f * far * far);
			bd.t = 0.0f;
			bd.rest = false;
			break;
		}
	}
	// Crickets: chirps a minute = 4 (F - 50) + 40 for the field cricket (Dolbear 1897); each chirp
	// is three pulses of the wing file, the pulses quicker in warm air too.
	const float tf = temp * 1.8f + 32.0f;
	const float chirp_hz = clampf((4.0f * (tf - 50.0f) + 40.0f) / 60.0f, 0.3f, 4.0f);
	const float pulse_s = clampf(0.034f - 0.0006f * (temp - 20.0f), 0.022f, 0.05f);
	const float cr_on = temp > 12.0f ? insects * clampf((temp - 12.0f) / 5.0f, 0.0f, 1.0f) : 0.0f;
	for (int s = 0; s < n; s++) {
		const float w = rng.bi();
		const float pk = a_pink.next(w) * 3.0f;
		float out = a_floor.low(pk) * 0.006f; // the outdoors' own murmur
		if (leaf > 0.001f || branch > 0.001f || grass > 0.001f) {
			// Leaves clatter: their noise flickers as they flap.
			a_flv = a_flut.lp(w);
			const float fl = 1.0f + 5.0f * a_flv;
			out += a_leaf.band(pk) * leaf * 0.05f * clampf(fl, 0.2f, 2.2f);
			out += a_branch.band(pk) * branch * 0.07f;
			out += a_grass.band(pk) * grass * 0.025f;
		}
		for (int b = 0; b < 2; b++) {
			Bird &bd = a_bird[b];
			if (bd.notes <= 0) {
				continue;
			}
			bd.t += dt;
			if (bd.rest) {
				if (bd.t >= bd.gap) {
					bd.t = 0.0f;
					bd.rest = false;
				}
				continue;
			}
			const float x = bd.t / bd.dur;
			if (x >= 1.0f) {
				bd.t = 0.0f;
				bd.rest = true;
				bd.notes--;
				continue;
			}
			const float f = bd.f0 + (bd.f1 - bd.f0) * x;
			bd.ph += f * dt;
			bd.ph -= (float)(int)bd.ph;
			const float env = std::sin(x * PI);
			out += (std::sin(bd.ph * TAU) + 0.12f * std::sin(bd.ph * 2.0f * TAU)) * env * env * bd.amp;
		}
		if (cr_on > 0.002f) {
			for (int i = 0; i < 4; i++) {
				a_cr_ph[i] += chirp_hz * a_cr_rate[i] * dt;
				a_cr_ph[i] -= (float)(int)a_cr_ph[i];
				const float tl = a_cr_ph[i] / (chirp_hz * a_cr_rate[i]);
				const int pi = (int)(tl / pulse_s);
				if (pi < 3) {
					const float x = (tl - (float)pi * pulse_s) / (pulse_s * 0.55f);
					if (x < 1.0f) {
						const float env = std::sin(x * PI);
						out += std::sin(tl * a_cr_car[i] * pz * TAU) * env * a_cr_amp[i] * cr_on * 0.035f;
					}
				}
			}
		}
		mono[s] = fast_tanh(out);
	}
}

// The chassis voice: what is left of a car's sounds, each worked out from what makes it.
void Voice::gen_chassis(Shared &sh, float *mono, int n) {
	auto dl = [&sh](int i) {
		const float v = sh.p[i].load();
		return v > 0.0f ? clampf(v, 0.25f, 4.0f) : 1.0f;
	};
	const float rub_t = clampf(sh.p[X_RUB].load(), 0.0f, 1.0f);
	const float rotor = clampf(sh.p[X_ROTOR].load(), 0.0f, 60.0f);
	const float sq_t = clampf(sh.p[X_SQUEAL].load(), 0.0f, 1.0f);
	const float sq_hz = clampf(sh.p[X_SQ_HZ].load() * dl(X_PITCH0), 600.0f, 9000.0f);
	const float churn_t = clampf(sh.p[X_CHURN].load(), 0.0f, 1.0f);
	const float pump_t = clampf(sh.p[X_PUMP].load(), 0.0f, 1.0f);
	const float pump_hz = clampf(sh.p[X_PUMP_HZ].load() * dl(X_PITCH0 + 2), 100.0f, 3000.0f);
	const float horn_t = sh.p[X_HORN].load() > 0.5f ? 1.0f : 0.0f;
	const float horn_hz = clampf(sh.p[X_HORN_HZ].load() * dl(X_PITCH0 + 4), 150.0f, 900.0f);
	const float siren_t = sh.p[X_SIREN].load() > 0.5f ? 1.0f : 0.0f;
	const float abs_t = clampf(sh.p[X_ABS].load(), 0.0f, 1.0f);
	const float tz_b = dl(X_TONE0), tz_w = dl(X_TONE0 + 1), tz_p = dl(X_TONE0 + 2), tz_c = dl(X_TONE0 + 3), tz_h = dl(X_TONE0 + 4);
	const float pz_w = dl(X_PITCH0 + 1), pz_c = dl(X_PITCH0 + 3), pz_h = dl(X_PITCH0 + 4);
	const float dt = 1.0f / sr;
	const float k = 1.0f - std::exp(-1.0f / (0.03f * sr));
	const float kh = 1.0f - std::exp(-1.0f / (0.008f * sr));

	// Triggers.
	unsigned r = sh.ev_r.load();
	while (r != sh.ev_w.load()) {
		Event e = sh.events[r & 31];
		r++;
		if ((int)e.type == 0) {
			// Water hit: the sheet thrown up comes down over a few tenths of a second, longer and
			// lower the more of it there is.
			const float size = clampf(e.b, 0.3f, 3.0f);
			x_spl_a = clampf(e.a, 0.0f, 1.5f);
			x_spl = 0.0f;
			x_spl_d = std::exp(-1.0f / ((0.22f + 0.3f * size) * sr));
			x_spl_hz = 5200.0f / size * pz_w;
		} else {
			// Stick-slip: it holds, lets go, holds again, a few dozen times a second, slowing as
			// whatever is winding it up runs out.
			x_ck = clampf(e.a, 0.0f, 1.5f);
			x_ck_hz = clampf((280.0f + 160.0f * rng.uni()) * (e.b > 0.0f ? e.b : 1.0f) * pz_c, 60.0f, 2500.0f);
			x_ck_rate = (55.0f + 40.0f * rng.uni()) * (e.b > 0.0f ? (e.b < 1.0f ? 0.5f + 0.5f * e.b : 1.0f) : 1.0f);
			x_ck_ph = 0.0f;
			x_creak.set(x_ck_hz, 7.0f, sr);
		}
	}
	sh.ev_r.store(r);

	const float ck_d = std::exp(-1.0f / (0.16f * sr));
	for (int s = 0; s < n; s++) {
		x_rubv += (rub_t - x_rubv) * k;
		x_sqv += (sq_t - x_sqv) * k;
		x_churnv += (churn_t - x_churnv) * k;
		x_pumpv += (pump_t - x_pumpv) * k;
		x_hornv += (horn_t - x_hornv) * kh;
		x_sirenv += (siren_t - x_sirenv) * kh;
		x_absv += (abs_t - x_absv) * kh;
		if ((x_n++ & 63) == 0) {
			// The ABS unit's block: a lump of aluminium with the pump bored into it.
			x_absf.set(430.0f, 2.2f, sr);
			// Pads on a turning disc: the disc's roughness goes past faster, the band climbs.
			x_rub.set(clampf((260.0f + 32.0f * rotor) * tz_b, 150.0f, 3500.0f), 0.9f, sr);
			// The squeal is the disc ringing: one mode and its neighbor, a little flat when hot and
			// loaded (it wanders).
			x_cw += (rng.bi() - x_cw) * 0.02f;
			x_sq1.set(sq_hz * (1.0f + 0.012f * x_cw), 45.0f, sr);
			x_sq2.set(sq_hz * 1.47f * (1.0f - 0.01f * x_cw), 30.0f, sr);
			x_churn.set(clampf(1400.0f * pz_w * tz_w * (1.0f + 0.3f * x_cw), 400.0f, 6000.0f), 0.8f, sr);
			x_splash.set(clampf(x_spl_hz * tz_w * (0.25f + 0.75f * x_spl), 300.0f, 9000.0f), 0.7f, sr);
			x_horn.set(clampf(2100.0f * tz_h, 800.0f, 6000.0f), 1.6f, sr);
			x_siren.set(clampf(1900.0f * tz_h, 800.0f, 6000.0f), 1.2f, sr);
			x_pumpf.set(clampf(pump_hz * 3.0f * tz_p, 300.0f, 8000.0f), 0.8f, sr);
			// A siren's box steps through its patterns: wail, yelp, hi-lo.
			if (x_sirenv > 0.01f) {
				x_siren_t += 64.0f * dt;
				if (x_siren_t > 15.0f) {
					x_siren_t = 0.0f;
				}
			} else {
				x_siren_t = 0.0f;
			}
		}
		const float w = rng.bi();
		const float pk = x_pink.next(w) * 3.0f;
		float out = 0.0f;
		if (x_rubv > 0.002f) {
			out += x_rub.band(pk) * std::sqrt(x_rubv) * 0.16f;
		}
		if (x_sqv > 0.002f) {
			// Friction noise into the two modes; what rings is clipped by the pad letting go.
			const float q = (x_sq1.band(w) * 0.5f + x_sq2.band(w) * 0.22f) * x_sqv;
			out += fast_tanh(q * 2.0f) * 0.07f;
		}
		if (x_churnv > 0.002f) {
			out += x_churn.band(pk) * x_churnv * (0.7f + 0.5f * x_cw) * 1.8f;
		}
		if (x_spl_a > 0.001f) {
			x_spl += (1.0f - x_spl) * (dt / 0.012f < 1.0f ? dt / 0.012f : 1.0f);
			out += (x_splash.low(w) * 1.4f + 0.25f * pk) * x_spl * x_spl_a * 0.7f;
			x_spl_a *= x_spl_d;
		}
		if (x_pumpv > 0.002f) {
			// The vanes going past the outlet: a buzz with a few harmonics, rounded off by the tank.
			x_pump_ph += pump_hz * dt;
			x_pump_ph -= (float)(int)x_pump_ph;
			const float ph = x_pump_ph * TAU;
			const float buzz = std::sin(ph) + 0.5f * std::sin(2.0f * ph + 0.7f) + 0.3f * std::sin(3.0f * ph + 1.9f) + 0.15f * w;
			out += x_pumpf.low(buzz) * x_pumpv * 0.012f;
		}
		if (x_hornv > 0.002f) {
			// Two diaphragms a third apart, each slapping its stop (rich in harmonics), down a trumpet.
			float h = 0.0f;
			for (int i = 0; i < 2; i++) {
				x_horn_ph[i] += horn_hz * pz_h * (i == 0 ? 1.0f : 1.26f) * dt;
				x_horn_ph[i] -= (float)(int)x_horn_ph[i];
				h += fast_tanh(4.0f * std::sin(x_horn_ph[i] * TAU));
			}
			out += (0.35f * h + 1.6f * x_horn.band(h)) * x_hornv * 0.3f;
		}
		if (x_sirenv > 0.002f) {
			// An electronic siren: one swept tone through a horn speaker.
			float f;
			if (x_siren_t < 6.0f) {
				x_siren_lfo += 0.22f * dt; // wail
				x_siren_lfo -= (float)(int)x_siren_lfo;
				const float u = x_siren_lfo < 0.5f ? x_siren_lfo * 2.0f : 2.0f - x_siren_lfo * 2.0f;
				f = 620.0f + 880.0f * u * u * (3.0f - 2.0f * u);
			} else if (x_siren_t < 10.0f) {
				x_siren_lfo += 3.4f * dt; // yelp
				x_siren_lfo -= (float)(int)x_siren_lfo;
				const float u = x_siren_lfo < 0.5f ? x_siren_lfo * 2.0f : 2.0f - x_siren_lfo * 2.0f;
				f = 680.0f + 820.0f * u;
			} else {
				x_siren_lfo += 1.1f * dt; // hi-lo
				x_siren_lfo -= (float)(int)x_siren_lfo;
				f = x_siren_lfo < 0.5f ? 960.0f : 770.0f;
			}
			x_siren_ph += f * pz_h * dt;
			x_siren_ph -= (float)(int)x_siren_ph;
			const float sw = fast_tanh(3.0f * std::sin(x_siren_ph * TAU));
			out += (0.3f * sw + 1.5f * x_siren.band(sw)) * x_sirenv * 0.3f;
		}
		if (x_absv > 0.002f) {
			// Its pump: a brushed motor at ~3000 rpm driving two pistons off an eccentric, a stroke
			// each half turn (the buzz you feel in the pedal), with brush hiss on it.
			x_absph += 52.0f * (1.0f + 0.04f * x_cw) * dt;
			if (x_absph >= 0.5f) {
				x_absph -= 0.5f;
			}
			const float stroke = std::exp(-x_absph * 18.0f);
			out += (x_absf.band(stroke + 0.12f * w) * 1.3f + stroke * 0.25f) * x_absv * 0.14f;
		}
		if (x_ck > 0.001f) {
			x_ck_ph += x_ck_rate * dt;
			if (x_ck_ph >= 1.0f) {
				x_ck_ph -= 1.0f;
				x_ck_rate = x_ck_rate * (0.9f + 0.16f * rng.uni()) + 0.5f;
				x_ck_pulse = 1.0f;
			}
			out += x_creak.band(x_ck_pulse * (0.7f + 0.3f * w) + 0.08f * w * tz_c) * x_ck * 2.0f;
			x_ck_pulse *= 0.6f;
			x_ck *= ck_d;
		}
		mono[s] = fast_tanh(out);
	}
}

void Voice::carry(Shared &sh, const float *mono, float *out, int n) {
	const float gain_t0 = sh.p[P_GAIN].load();
	const float az = sh.p[P_AZ].load();
	const float el = sh.p[P_EL].load();
	const float dist = clampf(sh.p[P_DIST].load(), 0.0f, 2000.0f);
	const int mode = (int)sh.p[P_MODE].load();
	const float lp_hz = sh.p[P_LP_HZ].load();
	const float ref = clampf(sh.p[P_REF_DIST].load(), 0.1f, 100.0f);
	const float width = clampf(sh.p[P_WIDTH].load(), 0.0f, 1.0f);
	const bool use_delay = sh.p[P_DELAY].load() > 0.5f;
	const float lowcut_hz = sh.p[P_LOWCUT].load();
	const float ground_g = use_delay ? clampf(sh.p[P_GROUND_G].load(), 0.0f, 1.0f) : 0.0f;
	const float ground_t = clampf(sh.p[P_GROUND].load(), 0.0f, 6.0f) / 343.0f * sr;

	const float gain_t = gain_t0 * ref / (dist > ref ? dist : ref);
	// Air eats the top end over distance.
	float cut = 20000.0f / (1.0f + dist / 150.0f);
	if (lp_hz < cut) {
		cut = lp_hz;
	}
	const bool filt = cut < 17000.0f;
	if (filt) {
		occ1.set(cut, sr);
		occ2.set(cut * 1.6f, sr);
	}
	const bool lc = lowcut_hz > 20.0f;
	if (lc) {
		lowcut.set(lowcut_hz, sr);
	}
	float delay_t = use_delay ? dist / 343.0f * sr : 0.0f;
	if (delay_t > PROP_LEN - 1024) {
		delay_t = PROP_LEN - 1024; // (room behind it for the ground bounce)
	}

	// Direction: lateral angle (which ear) and how far behind.
	const float sl = clampf(std::sin(az) * std::cos(el), -1.0f, 1.0f) * (1.0f - width);
	const float rear = clampf(-std::cos(az) * std::cos(el), 0.0f, 1.0f) * (1.0f - width);
	float gl_t = 0.7071f, gr_t = 0.7071f, itd_t = 0.0f, shl = 20000.0f, shr = 20000.0f;
	if (mode == 1) {
		const float a = (sl + 1.0f) * PI * 0.25f;
		gl_t = std::cos(a);
		gr_t = std::sin(a);
		shl = shr = 20000.0f - 12000.0f * rear;
	} else if (mode == 2) {
		// Head model: the far ear hears it later (Woodworth), quieter and duller (head shadow);
		// from behind both ears lose some top (the pinna).
		const float lat = std::asin(sl);
		itd_t = 0.0875f / 343.0f * (lat + sl) * sr; // + = source to the right: left ear late
		const float al = sl < 0.0f ? -sl : sl;
		const float near_g = 0.7071f * (1.0f + 0.25f * al), far_g = 0.7071f * (1.0f - 0.4f * al);
		const float far_hz = 20000.0f * (1.0f - 0.93f * al) + 400.0f;
		const float back = 20000.0f - 13000.0f * rear;
		if (sl >= 0.0f) {
			gr_t = near_g;
			gl_t = far_g;
			shl = far_hz < back ? far_hz : back;
			shr = back;
		} else {
			gl_t = near_g;
			gr_t = far_g;
			shr = far_hz < back ? far_hz : back;
			shl = back;
		}
	}
	gl_t *= 1.0f - 0.15f * rear;
	gr_t *= 1.0f - 0.15f * rear;
	const bool ears = mode != 0 && (shl < 17000.0f || shr < 17000.0f);
	if (ears) {
		ear_l.set(shl, sr);
		ear_r.set(shr, sr);
	}
	if (first) {
		first = false;
		d_delay = delay_t;
		d_ground = ground_t;
		d_gain = gain_t;
		d_gl = gl_t;
		d_gr = gr_t;
		d_itd = itd_t;
	}
	const float kg = 1.0f - std::exp(-1.0f / (0.02f * sr));
	const float kd = 1.0f - std::exp(-1.0f / (0.06f * sr));
	for (int s = 0; s < n; s++) {
		float x = mono[s];
		if (!(x > -1e6f && x < 1e6f)) {
			x = 0.0f; // (the filters below would hold on to a bad number for good)
		}
		if (use_delay || d_delay > 0.5f) {
			prop[prop_w] = x;
			d_delay += (delay_t - d_delay) * kd;
			float rp = (float)prop_w - d_delay;
			if (rp < 0.0f) {
				rp += (float)PROP_LEN;
			}
			int i0 = (int)rp;
			float fr = rp - (float)i0;
			int i1 = (i0 + 1) & (PROP_LEN - 1);
			i0 &= PROP_LEN - 1;
			x = prop[i0] + (prop[i1] - prop[i0]) * fr;
			if (ground_g > 0.001f) {
				// The bounce off the road: the same sound, a little later (and a little duller).
				d_ground += (ground_t - d_ground) * kd;
				float gp = rp - d_ground;
				if (gp < 0.0f) {
					gp += (float)PROP_LEN;
				}
				int g0 = (int)gp;
				const float gf = gp - (float)g0;
				const int g1 = (g0 + 1) & (PROP_LEN - 1);
				g0 &= PROP_LEN - 1;
				d_gz += (prop[g0] + (prop[g1] - prop[g0]) * gf - d_gz) * 0.55f;
				x += d_gz * ground_g;
			}
			prop_w = (prop_w + 1) & (PROP_LEN - 1);
		}
		if (lc) {
			x = lowcut.hp(x);
		}
		if (filt) {
			x = occ2.lp(occ1.lp(x));
		}
		d_gain += (gain_t - d_gain) * kg;
		d_gl += (gl_t - d_gl) * kg;
		d_gr += (gr_t - d_gr) * kg;
		x *= d_gain;
		float l = x, r = x;
		if (mode == 2) {
			d_itd += (itd_t - d_itd) * kg;
			itd_l[itd_w] = x;
			const float dl = d_itd > 0.0f ? d_itd : 0.0f;
			const float dr = d_itd < 0.0f ? -d_itd : 0.0f;
			int a0 = (int)dl;
			float af = dl - (float)a0;
			l = itd_l[(itd_w - a0) & 63] * (1.0f - af) + itd_l[(itd_w - a0 - 1) & 63] * af;
			int b0 = (int)dr;
			float bf = dr - (float)b0;
			r = itd_l[(itd_w - b0) & 63] * (1.0f - bf) + itd_l[(itd_w - b0 - 1) & 63] * bf;
			itd_w = (itd_w + 1) & 63;
		}
		if (ears) {
			l = ear_l.lp(l);
			r = ear_r.lp(r);
		}
		l *= d_gl;
		r *= d_gr;
		// A voice turned up past full scale (a straight pipe a few feet away) rounds off, it doesn't clip.
		if (l > 0.8f || l < -0.8f) {
			l = (l < 0.0f ? -1.0f : 1.0f) * (0.8f + 0.2f * fast_tanh(((l < 0.0f ? -l : l) - 0.8f) * 5.0f));
		}
		if (r > 0.8f || r < -0.8f) {
			r = (r < 0.0f ? -1.0f : 1.0f) * (0.8f + 0.2f * fast_tanh(((r < 0.0f ? -r : r) - 0.8f) * 5.0f));
		}
		out[s * 2] = l;
		out[s * 2 + 1] = r;
	}
}

void Voice::mix(Shared &sh, float *out, int frames) {
	NoDenormals nd;
	float mono[256];
	while (frames > 0) {
		int n = frames > 256 ? 256 : frames;
		switch (kind) {
			case K_ENGINE:
				gen_engine(sh, mono, n);
				break;
			case K_TIRE:
				gen_tire(sh, mono, n);
				break;
			case K_WIND:
				gen_wind(sh, mono, n);
				break;
			case K_TURBO:
				gen_turbo(sh, mono, n);
				break;
			case K_GEAR:
				gen_gear(sh, mono, n);
				break;
			case K_CHASSIS:
				gen_chassis(sh, mono, n);
				break;
			case K_AMBIENT:
				gen_ambient(sh, mono, n);
				break;
			default:
				gen_hits(sh, mono, n);
				break;
		}
		carry(sh, mono, out, n);
		out += n * 2;
		frames -= n;
	}
}

void Reflections::init(float p_sr) {
	sr = p_sr;
	memset(buf, 0, sizeof(buf));
	w = 0;
	first = true;
	for (int i = 0; i < REFL_TAPS; i++) {
		d[i] = 0.05f * sr;
		g[i] = 0.0f;
		pn[i] = 0.0f;
		f[i].z = 0.0f;
	}
}

void Reflections::process(ReflShared &sh, const float *in, float *out, int frames) {
	NoDenormals nd;
	float dt[REFL_TAPS], gt[REFL_TAPS], pt[REFL_TAPS];
	const float wet = sh.wet.load();
	int live = 0;
	for (int i = 0; i < REFL_TAPS; i++) {
		dt[i] = clampf(sh.delay[i].load() * sr, 8.0f, (float)(REFL_LEN - 8));
		gt[i] = sh.gain[i].load() * wet;
		pt[i] = clampf(sh.pan[i].load(), -1.0f, 1.0f);
		f[i].set(clampf(sh.lp[i].load(), 200.0f, 18000.0f), sr);
		if (first) {
			d[i] = dt[i];
			pn[i] = pt[i];
		}
		if (gt[i] > 1e-4f || g[i] > 1e-4f) {
			live |= 1 << i;
		}
	}
	first = false;
	const float kg = 1.0f - std::exp(-1.0f / (0.08f * sr));
	const float kd = 1.0f - std::exp(-1.0f / (0.25f * sr));
	const float jump = 0.04f * sr;
	for (int s = 0; s < frames; s++) {
		const float l = in[s * 2], r = in[s * 2 + 1];
		buf[w] = (l + r) * 0.5f;
		float ol = l, orr = r;
		if (live) {
			for (int i = 0; i < REFL_TAPS; i++) {
				if (!(live & (1 << i))) {
					continue;
				}
				// A tap that has to move a long way (another hillside took over the direction) fades
				// out, jumps and fades back in: gliding a second of delay would warble.
				float gw = gt[i];
				const float far = dt[i] - d[i];
				if (far > jump || far < -jump) {
					gw = 0.0f;
					if (g[i] < 2e-4f) {
						d[i] = dt[i];
					}
				} else {
					d[i] += far * kd;
				}
				g[i] += (gw - g[i]) * kg;
				pn[i] += (pt[i] - pn[i]) * kg;
				float rp = (float)w - d[i];
				if (rp < 0.0f) {
					rp += (float)REFL_LEN;
				}
				int i0 = (int)rp;
				const float fr = rp - (float)i0;
				const int i1 = (i0 + 1) & (REFL_LEN - 1);
				i0 &= REFL_LEN - 1;
				const float t = f[i].lp(buf[i0] + (buf[i1] - buf[i0]) * fr) * g[i];
				ol += t * (1.0f - pn[i]) * 0.5f * 1.4142f;
				orr += t * (1.0f + pn[i]) * 0.5f * 1.4142f;
			}
		}
		out[s * 2] = ol;
		out[s * 2 + 1] = orr;
		w = (w + 1) & (REFL_LEN - 1);
	}
}

} // namespace sbr
