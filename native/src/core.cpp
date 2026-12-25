// The hot inner loops of the car model, line for line what the GDScript does (src/car/wheel.gd,
// src/car/drivetrain.gd): same expressions in the same order, doubles all the way, no fast-math and
// no fused multiply-add, so the numbers come out the same. Plain C++, no Godot types: the engine
// side (register.cpp) only hands the buffers over.
//
// Change the GDScript and this file together, then run src/tools/native_parity_test.
#include "core.h"

#include <cmath>

namespace sbr {

// --- Godot's scalar helpers, as the engine defines them (core/math/math_funcs.h, typedefs.h).
static inline double clampd(double a, double lo, double hi) { return a < lo ? lo : (a > hi ? hi : a); }
static inline double maxd(double a, double b) { return a > b ? a : b; }
static inline double mind(double a, double b) { return a < b ? a : b; }
static inline double lerpd(double a, double b, double t) { return a + (b - a) * t; }
static inline double signd(double x) { return x > 0.0 ? 1.0 : (x < 0.0 ? -1.0 : 0.0); }
static inline double move_toward(double from, double to, double delta) {
	return std::fabs(to - from) <= delta ? to : from + signd(to - from) * delta;
}
static inline bool is_equal_approx(double a, double b) {
	if (a == b) {
		return true;
	}
	double tolerance = 0.00001 * std::fabs(a);
	if (tolerance < 0.00001) {
		tolerance = 0.00001;
	}
	return std::fabs(a - b) < tolerance;
}
static inline double smoothstep(double from, double to, double s) {
	if (is_equal_approx(from, to)) {
		if (from <= to) {
			return s <= from ? 0.0 : 1.0;
		} else {
			return s <= to ? 1.0 : 0.0;
		}
	}
	double x = clampd((s - from) / (to - from), 0.0, 1.0);
	return x * x * (3.0 - 2.0 * x);
}

static const double PI = 3.14159265358979323846;
static const double TAU = 6.2831853071795864769;
static const double RPM_TO_RAD = TAU / 60.0;

// ---------------------------------------------------------------- wheel.gd

static const double MU_LONG = 1.2;
static const double LOAD_SENS = 0.146;
static const double LOAD_SENS_X = 0.092;
static const double KY_P2 = 1.977;
static const double KY_N = 0.8055366485560135;
static const double KX_A = -0.066;
static const double KX_B = 0.224;
static const double RY_P2 = 2.12;
static const double RY_N = 0.7716948165404776;
static const double SLIDE_V1 = 20.0;
static const double LOOSE_LIN = 0.975;
static const double LAT_SETTLE_V = 2.0;
static const double LOW_V = 4.0;
static const double LOW_ZETA = 0.6;

// tire_curve.gd eval()
static inline double tire_curve(double s, double c, double b, double e) {
	double x = b * s;
	return std::sin(c * std::atan(x - e * (x - std::atan(x))));
}

// Wheel.prep_substeps(h, dt)
static void wheel_prep(double *w, const double *c) {
	const double h = c[C_H];
	const double dt = c[C_DT];
	const double load = w[W_LOAD];
	const double v_long = w[W_V_LONG];
	const bool t_on = w[W_CONTACT] != 0.0 && load > 0.0;
	w[W_T_ON] = t_on ? 1.0 : 0.0;
	if (t_on) {
		double lr = clampd(load / w[W_REF_LOAD], 0.2, 3.0);
		double load_sens = clampd(1.0 - LOAD_SENS * (lr - 1.0), 0.65, 1.15);
		double load_sx = clampd(1.0 - LOAD_SENS_X * (lr - 1.0), 0.65, 1.15);
		double ky = std::sin(2.0 * std::atan(lr / KY_P2)) / KY_N;
		double kx = lr * (1.0 + KX_A * (lr - 1.0)) * std::exp(KX_B * (lr - 1.0));
		double fmax = w[W_MU] * w[W_GRIP_SCALE] * load_sens * load;
		if (c[C_S_SLIDE_MU_DROP] > 0.0) {
			double vsx = v_long - w[W_OMEGA] * w[W_RADIUS];
			double ex = maxd(std::sqrt(vsx * vsx + c[C_S_SLIDE_LAT] * w[W_V_LAT] * w[W_V_LAT]) - c[C_S_SLIDE_V0], 0.0);
			w[W_SLIDE_EX] = dt > 0.0 ? lerpd(w[W_SLIDE_EX], ex, 1.0 - std::exp(-dt / c[C_S_SLIDE_HEAT])) : ex;
			fmax *= 1.0 - c[C_S_SLIDE_MU_DROP] * w[W_SLIDE_EX] / (w[W_SLIDE_EX] + SLIDE_V1);
		}
		if (w[W_STUD_MU] > 0.0) {
			double rub = fmax * (1.0 - mind(w[W_STUD_MU] / maxd(w[W_MU], 1e-6), 1.0));
			fmax = rub + w[W_STUD_MU] * w[W_GRIP_SCALE] * load * clampd(std::pow(lr, -0.5), 0.6, 1.5);
		}
		w[W_T_FMAX] = fmax;
		w[W_T_SXD] = w[W_PEAK_SLIP] * lr * load_sx / kx;
		w[W_T_SYD] = std::tan(w[W_PEAK_ANGLE]) * lr * load_sens / ky;
		w[W_T_MX] = load_sx / load_sens;
		w[W_T_FL] = (w[W_MU_L] * (c[C_S_LOOSE_LINEAR] == 0.0 ? load_sens : LOOSE_LIN) * load + w[W_COH]) * w[W_GRIP_SCALE];
		w[W_T_RK] = ky / lr;
		w[W_T_LOAD2] = 0.2 * load;
	} else {
		w[W_SLIDE_EX] = 0.0;
	}
	w[W_I_CAP] = (w[W_BRAKE_TORQUE] + w[W_ROLLING_TORQUE] + w[W_RUB_TORQUE]) * h / w[W_INERTIA];
	w[W_I_K] = h;
	double damp_v = maxd(std::fabs(v_long), 1.0);
	// Wheel.relax_long_now() / relax_lat_now()
	double rl = w[W_RELAX_LONG];
	double rlat = w[W_RELAX_LAT];
	if (w[W_CONTACT] != 0.0 && load > 0.0) {
		double lr = clampd(load / w[W_REF_LOAD], 0.2, 3.0);
		rl = w[W_RELAX_LONG] * clampd(lr * (1.0 + KX_A * (lr - 1.0)) * std::exp(KX_B * (lr - 1.0)), 0.3, 2.5);
		rlat = w[W_RELAX_LAT] * std::sin(2.0 * std::atan(lr / RY_P2)) / RY_N;
	}
	w[W_I_AL] = h / rl;
	w[W_I_DL] = 1.0 + h * damp_v / rl;
	double relax_y = rlat * clampd(std::fabs(v_long) / 6.0, 0.25, 1.0);
	w[W_I_NY] = h / relax_y * w[W_V_LAT];
	w[W_I_DY] = 1.0 + h * maxd(damp_v, LAT_SETTLE_V) / relax_y;
	w[W_I_DV] = damp_v;
	w[W_I_DK] = 0.0;
	double vf = std::fabs(v_long) / LOW_V;
	if (t_on && vf < 1.0) {
		double ck = w[W_T_FMAX] * MU_LONG * w[W_T_MX] * w[W_TC_B] * w[W_TC_C] / maxd(w[W_T_SXD], 1e-3);
		double r2i = w[W_RADIUS] * w[W_RADIUS] / w[W_INERTIA];
		double wn = std::sqrt(ck * r2i / rl);
		double z = LOW_ZETA - damp_v / rl / (2.0 * wn);
		if (z > 0.0) {
			w[W_I_DK] = 2.0 * z * wn / (ck * r2i) * 0.5 * (1.0 + std::cos(PI * vf));
		}
	}
}

// Wheel.compute_tire_force()
static void wheel_force(double *w, const double *c) {
	w[W_PLOUGH] = 0.0;
	if (w[W_T_ON] == 0.0) {
		w[W_FX] = 0.0;
		w[W_FY] = 0.0;
		w[W_F_MAX] = 0.0;
		return;
	}
	const double omega = w[W_OMEGA];
	const double radius = w[W_RADIUS];
	const double v_long = w[W_V_LONG];
	double k = w[W_KAPPA] + w[W_I_DK] * (omega * radius - v_long - w[W_I_DV] * w[W_KAPPA]);
	double sla = w[W_SLIP_LAT];
	double fm = w[W_T_FMAX];
	double fxv = 0.0;
	double fyv = 0.0;
	double sx = k / w[W_T_SXD];
	double sy = sla / w[W_T_SYD];
	double s = std::sqrt(sx * sx + sy * sy);
	if (s > 1e-6) {
		double f = tire_curve(s, w[W_TC_C], w[W_TC_B], w[W_TC_E]);
		double mx = k * v_long < 0.0 ? MU_LONG * (1.0 + (c[C_S_MU_BRAKE] - 1.0) * (1.0 - w[W_HB_SHARE])) : MU_LONG;
		fxv = fm * mx * w[W_T_MX] * f * sx / s * w[W_AL_LONG];
		fyv = -fm * f * sy / s * w[W_AL_LAT];
	}
	double cv = w[W_COVER];
	if (cv <= 0.0) {
		w[W_FX] = fxv;
		w[W_FY] = fyv;
		w[W_F_MAX] = fm;
		w[W_FX_SUM] += fxv;
		w[W_FY_SUM] += fyv;
		return;
	}
	double fl = w[W_T_FL];
	double sl = std::sqrt(k * k + sla * sla);
	double fxl = 0.0;
	double fyl = 0.0;
	if (sl > 1e-6) {
		double dd = w[W_PATCH_LEN] * sl * w[W_T_RK];
		double r = dd / w[W_SHEAR_K];
		double g = r < 1e-3 ? r * 0.5 : 1.0 - (1.0 - std::exp(-r)) / r;
		if (w[W_TIRE_GIVE] > 0.0) {
			double sk = w[W_SHEAR_K];
			double tg = w[W_TIRE_GIVE];
			double u = dd / (sk + tg);
			if (u < 1e-3) {
				g = 0.5 * u;
			} else {
				u += (dd - sk * u - tg * (1.0 - std::exp(-u))) / (sk + tg * std::exp(-u));
				u += (dd - sk * u - tg * (1.0 - std::exp(-u))) / (sk + tg * std::exp(-u));
				u += (dd - sk * u - tg * (1.0 - std::exp(-u))) / (sk + tg * std::exp(-u));
				double eu = std::exp(-u);
				double sg = 1.0 - eu;
				g = sg - (sk * (sg - u * eu) + 0.5 * tg * sg * sg) / dd;
			}
		}
		if (w[W_BED_SEAT] > 0.0) {
			double rb = dd / w[W_BED_K];
			double gb = 1.0;
			if (rb < 1.0) {
				double q = 1.0 - rb;
				gb = 3.0 * w[W_BED] * rb * q * q + rb * rb * (3.0 - 2.0 * rb);
			}
			g = lerpd(g, gb, w[W_BED_SEAT]);
		}
		fxl = fl * g * k / sl;
		fyl = -fl * g * sla / sl;
	}
	double wr = omega * radius;
	double vl = v_long;
	double v_spin = std::fabs(wr - vl);
	double fade = w[W_SPIN_FADE] * smoothstep(1.5, 12.0, v_spin) * smoothstep(0.25, 1.0, v_spin / maxd(std::fabs(vl), 1.0));
	fxl *= 1.0 - fade;
	fyl *= 1.0 - fade * 0.35;
	fxv = lerpd(fxv, fxl, cv);
	fyv = lerpd(fyv, fyl, cv);
	w[W_F_MAX] = lerpd(fm, fl, cv);
	double vsx = vl - wr;
	const double bull = w[W_BULL];
	if (bull > 0.0) {
		if (std::fabs(vsx) > 0.1) {
			double kx = std::fabs(wr) > std::fabs(vl) ? 0.3 : 1.0;
			fxv -= mind(bull * vsx * vsx, w[W_T_LOAD2]) * kx * signd(vsx);
		}
		double vt = w[W_V_LAT];
		if (std::fabs(vt) > 0.1) {
			double vref = maxd(std::fabs(vl), 3.0);
			double ang = std::fabs(vt) / vref;
			double build = clampd(ang / 0.3, 0.0, 1.0) * w[W_BERM];
			double vtb = mind(std::fabs(vt), vref * c[C_S_BERM_TAN]);
			double fb = mind(bull * build * vtb * vtb, w[W_LOAD] * c[C_S_BERM_CAP]);
			fyv -= fb * signd(vt);
			w[W_PLOUGH] = fb / maxd(w[W_LOAD] * c[C_S_BERM_CAP], 1.0);
		}
	}
	w[W_FX] = fxv;
	w[W_FY] = fyv;
	w[W_FX_SUM] += fxv;
	w[W_FY_SUM] += fyv;
}

// Wheel.integrate(then_force)
static inline void wheel_integrate(double *w, const double *c, bool then_force) {
	double w_free = w[W_OMEGA] + w[W_I_K] * (w[W_DRIVE_TORQUE] - w[W_FX] * w[W_RADIUS]) / w[W_INERTIA];
	double cap = w[W_I_CAP];
	double om;
	if (std::fabs(w_free) <= cap) {
		om = 0.0;
	} else {
		om = w_free - signd(w_free) * cap;
	}
	w[W_OMEGA] = om;
	w[W_KAPPA] = clampd((w[W_KAPPA] + w[W_I_AL] * (om * w[W_RADIUS] - w[W_V_LONG])) / w[W_I_DL], -8.0, 8.0);
	w[W_SLIP_LAT] = clampd((w[W_SLIP_LAT] + w[W_I_NY]) / w[W_I_DY], -8.0, 8.0);
	if (then_force) {
		wheel_force(w, c);
	}
}

// ---------------------------------------------------------------- drivetrain.gd

static const double MANIFOLD_K = 140.0;
static const double IDLE_AUTH = 0.4;
static const double IDLE_BW = 6.0;
static const double IDLE_TI = 1.0;
static const double LAUNCH_V = 3.0;
static const double BITE_START = 0.3;
static const double BITE_END = 0.75;
static const double LUG_FLOOR = 0.55;
static const double ANTI_STALL = 0.5;
static const double ASSIST_IN = 0.6;
static const double ASSIST_OUT = 1.1;
static const double PEDAL_OWN_IN = 0.12;
static const double T_FEED = 0.2;
static const double WG_SPIKE = 0.1;
static const double T_COAST = 1.4;
static const double T_PRESS = 0.08;
static const double TC_COUPLE = 0.87;
static const double VISCOUS_SAT = 6.0;
static const double DT_OPEN = 0.0;
static const double DT_LOCKED = 1.0;
static const double DT_LSD = 2.0;
static const double DT_VISCOUS = 3.0;
static const double DT_ACTIVE = 5.0;
enum { D_FRONT = 0, D_REAR = 1, D_CENTER = 2 };

struct Train {
	double *c;      // the car block
	double *w[4];   // the wheels
	const Curves *cv;
	double *ev;     // events: (kind, value) pairs
	int ev_n;

	inline void emit(int kind, double value) {
		if (ev_n < EV_MAX) {
			ev[ev_n * 2] = (double)kind;
			ev[ev_n * 2 + 1] = value;
			ev_n++;
		}
	}
	inline bool is_shifting() const { return c[C_SHIFT_TIMER] > 0.0; }

	double gear_ratio(int g) const {
		if (g > 0) {
			int n = cv->n_gears;
			int i = (g < n ? g : n) - 1;
			return (double)cv->gears[i] * c[C_FINAL_DRIVE];
		}
		if (g < 0) {
			return -c[C_REVERSE_RATIO] * c[C_FINAL_DRIVE];
		}
		return 0.0;
	}

	double interp(const float *arr, double r, bool power) const {
		const float *cr = cv->rpm;
		int n = cv->n;
		if (r <= (double)cr[0]) {
			return (double)arr[0] * clampd(r / (double)cr[0], 0.0, 1.0);
		}
		for (int i = 1; i < n; i++) {
			if (r <= (double)cr[i]) {
				double t = (r - (double)cr[i - 1]) / ((double)cr[i] - (double)cr[i - 1]);
				return lerpd((double)arr[i - 1], (double)arr[i], t);
			}
		}
		double over = r - (double)cr[n - 1];
		if (power) {
			return (double)arr[n - 1] * maxd(0.0, 1.0 - over / 1500.0);
		}
		return (double)arr[n - 1] * (1.0 + over / (double)cr[n - 1]);
	}

	inline double low_drag(double r, double off) const {
		if (r >= 2500.0 || c[C_OFF_FLOOR] == 0.0) {
			return off;
		}
		return mind(off, c[C_OFF_FLOOR] * clampd(r / (double)cv->rpm[0], 0.0, 1.0));
	}
	inline double torque_on(double r) const {
		return interp(cv->on, r, true) * c[C_TORQUE_SCALE] * c[C_HEALTH] * c[C_AIR] * c[C_IAT];
	}
	inline double torque_off(double r) const { return low_drag(r, interp(cv->off, r, false)); }

	void curves_at(double r) {
		const float *cr = cv->rpm;
		int n = cv->n;
		double r0 = (double)cr[0];
		if (r <= r0) {
			c[C_C_ON] = (double)cv->on[0] * clampd(r / r0, 0.0, 1.0);
			c[C_C_OFF] = low_drag(r, (double)cv->off[0] * clampd(r / r0, 0.0, 1.0));
			return;
		}
		for (int i = 1; i < n; i++) {
			double ri = (double)cr[i];
			if (r <= ri) {
				double a = (double)cr[i - 1];
				double t = (r - a) / (ri - a);
				c[C_C_ON] = lerpd((double)cv->on[i - 1], (double)cv->on[i], t);
				c[C_C_OFF] = low_drag(r, lerpd((double)cv->off[i - 1], (double)cv->off[i], t));
				return;
			}
		}
		double last = (double)cr[n - 1];
		double over = r - last;
		c[C_C_ON] = (double)cv->on[n - 1] * maxd(0.0, 1.0 - over / 1500.0);
		c[C_C_OFF] = (double)cv->off[n - 1] * (1.0 + over / last);
	}

	double boost_step(double dt, double r, double thr) {
		if (c[C_HAS_TURBO] == 0.0) {
			return 0.0;
		}
		double load_k = lerpd(0.45, 1.0, clampd(std::fabs(c[C_CLUTCH_TORQUE]) / maxd(c[C_C_ON] * c[C_TORQUE_SCALE] * 0.8, 20.0), 0.0, 1.0));
		double flow = r * clampd((thr - 0.2) / 0.6, 0.0, 1.0) * load_k * (1.0 - T_FEED + T_FEED * mind(c[C_BOOST], 1.0));
		double target = smoothstep(c[C_T_SPOOL0] * (1.0 - T_FEED), c[C_T_SPOOL1] * (1.0 - 0.5 * T_FEED), flow);
		c[C_WG] += (clampd((c[C_BOOST] - 0.88) / 0.1, 0.0, 1.0) - c[C_WG]) * (1.0 - std::exp(-dt / 0.15));
		target *= 1.0 + WG_SPIKE * (1.0 - c[C_WG]);
		c[C_ALS_ACTIVE] = 0.0;
		if (c[C_ALS] > 0.0 && c[C_RUNNING] != 0.0 && thr < 0.25 && r > c[C_T_SPOOL0] * 0.85) {
			double held = c[C_ALS] * smoothstep(c[C_T_SPOOL0] * 0.85, c[C_T_SPOOL0] + 300.0, r);
			if (held > target) {
				target = held;
				c[C_ALS_ACTIVE] = 1.0;
			}
		}
		if (c[C_FLAT_SHIFT] != 0.0 && is_shifting() && c[C_BOOST_THR] > 0.6) {
			target = maxd(target, c[C_BOOST]);
		}
		double tau = target > c[C_SHAFT] ? c[C_T_LAG] * clampd(1.15 - 0.35 * flow / maxd(c[C_T_SPOOL1], 1.0), 0.8, 1.15) : T_COAST;
		c[C_SHAFT] += (target - c[C_SHAFT]) * (1.0 - std::exp(-dt / tau));
		double p_tgt = c[C_SHAFT] * smoothstep(0.15, 0.45, thr);
		c[C_BOOST] += (p_tgt - c[C_BOOST]) * (1.0 - std::exp(-dt / (p_tgt > c[C_BOOST] ? T_PRESS : 0.12)));
		c[C_SOAK] = clampd(c[C_SOAK] + (c[C_BOOST] * (c[C_ALS_ACTIVE] != 0.0 ? 0.03 : 0.012) - 0.008) * dt, 0.0, 1.0);
		return c[C_T_GAIN] * c[C_BOOST] * (1.0 - 0.15 * c[C_SOAK] * c[C_T_SOAK]);
	}

	double launch_rpm(double throttle) const {
		double top = 1900.0;
		if (c[C_HAS_TURBO] != 0.0) {
			top = maxd(top, c[C_T_SPOOL0] + 400.0 - c[C_IDLE_RPM]);
		}
		return c[C_IDLE_RPM] + 250.0 + clampd(throttle, 0.0, 1.0) * top;
	}

	double launch_eng(double r, double throttle, double t_off_r, double t_on_r) const {
		double lo = c[C_IDLE_RPM] * 0.92;
		double frac = clampd((r - lo) / maxd(launch_rpm(throttle) - lo, 1.0), 0.0, 2.0);
		double t_eng = maxd(lerpd(t_off_r, t_on_r, clampd(throttle, 0.0, 1.0)), 15.0);
		return frac < 1.6 ? clampd(t_eng * frac * 1.1 / maxd(c[C_CLUTCH_CAPACITY], 1.0), 0.0, 1.0) : 1.0;
	}

	void converter(double omega_d, double g) {
		double we = maxd(c[C_OMEGA_E], 0.0);
		if (g == 0.0) {
			c[C_CLUTCH_TORQUE] = 0.0;
			return;
		}
		if (omega_d <= we) {
			double sr = clampd(omega_d / maxd(we, 1.0), -1.0, 1.0);
			double f = sr < TC_COUPLE ? 1.0 : clampd((1.0 - sr) / (1.0 - TC_COUPLE), 0.0, 1.0);
			c[C_CLUTCH_TORQUE] = std::pow(we / c[C_TC_K], 2.0) * f;
			c[C_TC_RATIO] = lerpd(c[C_TC_TR], 1.0, clampd(sr / TC_COUPLE, 0.0, 1.0));
		} else if (c[C_FREEWHEEL] != 0.0) {
			c[C_CLUTCH_TORQUE] = 0.0;
		} else {
			double sr2 = clampd(we / maxd(omega_d, 1.0), 0.0, 1.0);
			double f2 = sr2 < TC_COUPLE ? 1.0 : clampd((1.0 - sr2) / (1.0 - TC_COUPLE), 0.0, 1.0);
			c[C_CLUTCH_TORQUE] = -std::pow(omega_d / (c[C_TC_K] * 1.6), 2.0) * f2;
		}
	}

	bool tc_locked(double omega_d) const {
		int gear = (int)c[C_GEAR];
		return c[C_TC_LOCK] < 0.0 && gear >= cv->n_gears - 1 && gear >= 3 && omega_d > 1400.0 * RPM_TO_RAD && !is_shifting();
	}

	void wind_step(double dt, double g, double carrier, double load_sum, double inertia_sum, bool locked) {
		double ge = g * c[C_EFFICIENCY];
		double kk = c[C_SHAFT_K];
		double i_r = 1.0 / (g * ge * c[C_ENGINE_INERTIA]) + 1.0 / inertia_sum;
		double cc = 2.0 * c[C_SHAFT_ZETA] * std::sqrt(kk / i_r);
		double w0 = c[C_WIND];
		if (locked) {
			double ts = c[C_CLUTCH_TORQUE] * ge;
			double u = c[C_OMEGA_E] / g - carrier + dt * (c[C_ENGINE_TORQUE] / (g * c[C_ENGINE_INERTIA]) - load_sum / inertia_sum) - dt * ts * i_r;
			c[C_WIND] = w0 + dt * u;
			c[C_SHAFT_TORQUE] = kk * c[C_WIND] + cc * u;
		} else {
			double ts = c[C_CLUTCH_TORQUE] * ge;
			c[C_WIND] = (ts + cc * w0 / dt) / (kk + cc / dt);
			c[C_SHAFT_TORQUE] = ts;
		}
		c[C_WIND_V] = (c[C_WIND] - w0) / dt;
		double lim = c[C_CLUTCH_CAPACITY] * std::fabs(ge) * 1.5 / kk;
		c[C_WIND] = clampd(c[C_WIND], -lim, lim);
	}

	void lash_step(double dt, double g, double capacity, double omega_d) {
		if (g == 0.0 || capacity <= 0.0 || c[C_LASH_DEG] <= 0.0) {
			c[C_LASH_LEFT] = 0.0;
			return;
		}
		double gap = c[C_LASH_DEG] * (PI / 180.0) * 2.0 * std::fabs(g);
		if (c[C_LASH_LEFT] <= 0.0) {
			if (signd(c[C_CLUTCH_TORQUE]) != c[C_LASH_SIDE] && std::fabs(c[C_CLUTCH_TORQUE]) > 6.0) {
				c[C_LASH_SIDE] = signd(c[C_CLUTCH_TORQUE]);
				c[C_LASH_LEFT] = gap;
			} else {
				return;
			}
		}
		c[C_CLUTCH_TORQUE] = 0.0;
		c[C_LASH_LEFT] -= (c[C_OMEGA_E] - omega_d) * c[C_LASH_SIDE] * dt;
		if (c[C_LASH_LEFT] > gap) {
			c[C_LASH_SIDE] = -c[C_LASH_SIDE];
			c[C_LASH_LEFT] = 0.0;
		} else if (c[C_LASH_LEFT] <= 0.0) {
			c[C_LASH_LEFT] = 0.0;
			emit(EV_CLUNK, clampd(std::fabs(c[C_OMEGA_E] - omega_d) / 40.0, 0.0, 2.0));
		}
	}

	double lock_torque(double dt, double dw, int slot, double input_torque, double side_inertia) const {
		const double *dp = c + C_DP0 + slot * 5;
		double ty = dp[0];
		if (ty == DT_OPEN) {
			return 0.0;
		}
		double limit = std::fabs(dw) * side_inertia / dt * 0.9;
		double t = 0.0;
		if (ty == DT_LOCKED) {
			t = limit;
		} else if (ty == DT_LSD) {
			t = dp[1] + (input_torque >= 0.0 ? dp[2] : dp[3]) * std::fabs(input_torque);
		} else if (ty == DT_VISCOUS) {
			double a = std::fabs(dw);
			t = dp[4] * a / (1.0 + a / VISCOUS_SAT);
		}
		return signd(dw) * mind(t, limit);
	}

	void axle(double dt, double *l, double *r, double torque, int slot) {
		const bool lb = l[W_SHAFT_BROKEN] != 0.0;
		const bool rb = r[W_SHAFT_BROKEN] != 0.0;
		if (lb || rb) {
			double *good = lb ? r : l;
			double *bad = lb ? l : r;
			bad[W_DRIVE_TORQUE] = 0.0;
			double t = 0.0;
			const double *dp = c + C_DP0 + slot * 5;
			double ty = c[C_DTY0 + slot];
			if (ty == DT_LOCKED) {
				t = torque;
			} else if (ty == DT_LSD || ty == DT_ACTIVE) {
				t = signd(torque) * mind(std::fabs(torque), dp[1] + dp[2] * std::fabs(torque));
			} else if (ty == DT_VISCOUS) {
				t = signd(torque) * mind(std::fabs(torque), dp[4] * std::fabs(l[W_OMEGA] - r[W_OMEGA]) * 0.5);
			}
			good[W_DRIVE_TORQUE] = t;
			return;
		}
		double transfer = lock_torque(dt, l[W_OMEGA] - r[W_OMEGA], slot, torque, l[W_INERTIA]);
		l[W_DRIVE_TORQUE] = torque * 0.5 - transfer * 0.5;
		r[W_DRIVE_TORQUE] = torque * 0.5 + transfer * 0.5;
	}

	// Drivetrain.step(dt, wheels, throttle, clutch_pedal, auto_clutch, allow_stall)
	void step() {
		const double dt = c[C_H];
		const double throttle = c[C_THROTTLE];
		const double clutch_pedal = c[C_CLUTCH_PEDAL];
		const bool auto_clutch = c[C_AUTO_CLUTCH] != 0.0;
		const bool allow_stall = c[C_ALLOW_STALL] != 0.0;
		const int gear = (int)c[C_GEAR];
		const int pending_gear = (int)c[C_PENDING_GEAR];
		const double idle_rpm = c[C_IDLE_RPM];
		const double engine_inertia = c[C_ENGINE_INERTIA];

		double r = c[C_OMEGA_E] / RPM_TO_RAD;
		curves_at(r);
		double tq_on = c[C_C_ON] * c[C_TORQUE_SCALE] * c[C_HEALTH] * c[C_AIR] * c[C_IAT];
		double tq_off = c[C_C_OFF];

		// --- engine torque
		double thr = throttle;
		if (c[C_RUNNING] != 0.0) {
			if (c[C_HEALTH] != c[C_FF_H] || c[C_AIR] != c[C_FF_A] || c[C_IAT] != c[C_FF_I] || c[C_TORQUE_SCALE] != c[C_FF_S] || idle_rpm != c[C_FF_IDLE]) {
				c[C_FF_H] = c[C_HEALTH];
				c[C_FF_A] = c[C_AIR];
				c[C_FF_I] = c[C_IAT];
				c[C_FF_S] = c[C_TORQUE_SCALE];
				c[C_FF_IDLE] = idle_rpm;
				double t_on_idle = torque_on(idle_rpm);
				double t_off_idle = torque_off(idle_rpm);
				c[C_FF] = -t_off_idle / maxd(t_on_idle - t_off_idle, 1.0);
			}
			double err = (idle_rpm - r) * RPM_TO_RAD;
			double span = maxd(torque_on(idle_rpm) - torque_off(idle_rpm), 1.0);
			if (r < idle_rpm * 1.5 && throttle < 0.05) {
				double wind_max = IDLE_AUTH * span / maxd(engine_inertia * IDLE_BW, 0.01) * IDLE_TI;
				c[C_IDLE_I] = clampd(c[C_IDLE_I] + err * dt, -wind_max, wind_max);
			} else {
				c[C_IDLE_I] = move_toward(c[C_IDLE_I], 0.0, std::fabs(c[C_IDLE_I]) * dt * 4.0);
			}
			double idle_t = engine_inertia * IDLE_BW * (err + c[C_IDLE_I] / IDLE_TI);
			thr = maxd(thr, clampd(c[C_FF] + idle_t / span, 0.0, c[C_FF] + IDLE_AUTH));
			if (c[C_S_MANIFOLD_ON] != 0.0) {
				double tau = mind(MANIFOLD_K / maxd(r, 300.0), 0.4);
				c[C_MAN] += (thr - c[C_MAN]) * (1.0 - std::exp(-dt / tau));
			} else {
				c[C_MAN] = thr;
			}
			thr = c[C_MAN];
			double lim = c[C_REV_LIMIT];
			bool launching = c[C_LC_RPM] > 0.0 && c[C_ROAD_V] < LAUNCH_V && throttle > 0.5 && gear >= 0;
			c[C_LAUNCHING] = launching ? 1.0 : 0.0;
			if (launching) {
				lim = mind(lim, c[C_LC_RPM]);
			} else if (c[C_FLAT_SHIFT] != 0.0 && is_shifting() && throttle > 0.6) {
				lim = mind(lim, maxd(c[C_SHIFT_RPM], idle_rpm + 500.0));
			}
			if (r > lim) {
				c[C_LIMITER] = lim == c[C_REV_LIMIT] ? 0.07 : 0.02;
			}
			c[C_FUEL_CUT] = c[C_LIMITER] > 0.0 ? 1.0 : 0.0;
			if (c[C_LIMITER] > 0.0) {
				c[C_LIMITER] -= dt;
				thr = 0.0;
			}
			double t_on = r >= 400.0 ? tq_on : maxd(tq_on, 8.0);
			c[C_ENGINE_TORQUE] = lerpd(tq_off, t_on * (1.0 + boost_step(dt, r, thr)), thr);
		} else {
			thr = 0.0;
			c[C_MAN] = 0.0;
			c[C_IDLE_I] = 0.0;
			boost_step(dt, r, 0.0);
			c[C_ENGINE_TORQUE] = tq_off;
			if (c[C_STARTER] > 0.0) {
				c[C_STARTER] -= dt;
				c[C_ENGINE_TORQUE] += r < 400.0 ? 90.0 * c[C_STARTER_K] : 0.0;
				if (r > 300.0 && c[C_NO_START] == 0.0) {
					c[C_RUNNING] = 1.0;
					c[C_STARTER] = 0.0;
					c[C_RESTART_ASSIST] = 1.0;
					c[C_AUTO_ENGAGEMENT] = 0.0;
					emit(EV_STARTED, 0.0);
				}
			}
		}
		c[C_THROTTLE_EFF] = c[C_RUNNING] != 0.0 ? clampd((thr - c[C_FF]) / maxd(1.0 - c[C_FF], 0.1), 0.0, 1.0) : 0.0;

		// --- driveline kinematics
		double g = gear_ratio(gear);
		int n_driven = 0;
		for (int i = 0; i < 4; i++) {
			if (w[i][W_IN_DRIVEN] != 0.0) {
				n_driven++;
			}
		}
		if (n_driven == 0) {
			g = 0.0;
		}
		double carrier = 0.0;
		double inertia_sum = 0.0;
		double load_sum = 0.0;
		const double split = c[C_SPLIT];
		for (int i = 0; i < 4; i++) {
			const double *wi = w[i];
			if (wi[W_IN_DRIVEN] == 0.0) {
				continue;
			}
			double share = (wi[W_FRONT] != 0.0 ? split : 1.0 - split) * 0.5;
			carrier += wi[W_OMEGA] * share;
			inertia_sum += wi[W_INERTIA];
			load_sum += -wi[W_FX] * wi[W_RADIUS];
		}
		double omega_d = carrier * g;
		c[C_BOX_OUT] = std::fabs(carrier) * c[C_FINAL_DRIVE];

		// --- clutch
		double e = smoothstep(BITE_START, BITE_END, 1.0 - clutch_pedal);
		if (c[C_RESTART_ASSIST] != 0.0 && (clutch_pedal > 0.6 || gear == 0 || c[C_RUNNING] == 0.0)) {
			c[C_RESTART_ASSIST] = 0.0;
		}
		double road_rpm = std::fabs(carrier) * std::fabs(gear_ratio(is_shifting() ? pending_gear : gear)) * 60.0 / TAU;
		if (auto_clutch || c[C_RESTART_ASSIST] != 0.0) {
			bool synced = std::fabs(c[C_OMEGA_E] - omega_d) < 15.0;
			if (c[C_PEDAL_HANDS] != 0.0 && auto_clutch && c[C_RESTART_ASSIST] == 0.0 && clutch_pedal > PEDAL_OWN_IN && c[C_RUNNING] != 0.0) {
				c[C_PEDAL_OWN] = 1.0;
			}
			if (c[C_PEDAL_OWN] != 0.0 && (c[C_PEDAL_HANDS] == 0.0 || c[C_RUNNING] == 0.0 || gear == 0 || (clutch_pedal < 0.02 && synced))) {
				c[C_PEDAL_OWN] = 0.0;
				c[C_AUTO_LOCKED] = (synced && c[C_RUNNING] != 0.0 && gear != 0) ? 1.0 : 0.0;
			}
			double target = launch_eng(r, throttle, tq_off, tq_on);
			if (synced && r > idle_rpm + 50.0) {
				c[C_AUTO_LOCKED] = 1.0;
			} else if (r < idle_rpm * LUG_FLOOR) {
				c[C_AUTO_LOCKED] = 0.0;
			}
			if (c[C_AUTO_LOCKED] != 0.0 || c[C_PEDAL_OWN] != 0.0) {
				target = 1.0;
			} else if (c[C_OMEGA_E] <= omega_d && road_rpm >= idle_rpm * ASSIST_OUT && c[C_SINCE_SHIFT] > 0.6) {
				target = 1.0;
			}
			if (is_shifting() || gear == 0) {
				target = 0.0;
				c[C_AUTO_LOCKED] = 0.0;
			}
			if (r < idle_rpm * ANTI_STALL) {
				target = 0.0;
				c[C_AUTO_LOCKED] = 0.0;
				c[C_PEDAL_OWN] = 0.0;
			}
			double rate = target < c[C_AUTO_ENGAGEMENT] ? 12.0 : 3.5;
			if (c[C_PEDAL_OWN] != 0.0) {
				c[C_AUTO_ENGAGEMENT] = target;
			} else {
				c[C_AUTO_ENGAGEMENT] = move_toward(c[C_AUTO_ENGAGEMENT], target, rate * dt);
			}
			e = mind(e, c[C_AUTO_ENGAGEMENT]);
			if (c[C_RESTART_ASSIST] != 0.0 && c[C_AUTO_ENGAGEMENT] >= 0.999 && std::fabs(c[C_OMEGA_E] - omega_d) < 5.0) {
				c[C_RESTART_ASSIST] = 0.0;
			}
		} else {
			c[C_PEDAL_OWN] = 0.0;
		}
		c[C_ASSISTING] = 0.0;
		if (c[C_CLUTCH_ASSIST] != 0.0 && !auto_clutch && c[C_RUNNING] != 0.0 && g != 0.0 && !is_shifting()) {
			if (road_rpm < idle_rpm * ASSIST_IN || c[C_ASSIST_E] < 0.999) {
				double tgt = launch_eng(r, throttle, tq_off, tq_on);
				if (road_rpm >= idle_rpm * ASSIST_OUT && std::fabs(c[C_OMEGA_E] - omega_d) < 8.0) {
					tgt = 1.0;
				}
				c[C_ASSIST_E] = move_toward(c[C_ASSIST_E], tgt, dt * (tgt < c[C_ASSIST_E] ? 14.0 : 4.0));
				if (c[C_ASSIST_E] < e) {
					e = c[C_ASSIST_E];
					c[C_ASSISTING] = 1.0;
				}
			}
		} else {
			c[C_ASSIST_E] = road_rpm < idle_rpm * ASSIST_IN ? 0.0 : 1.0;
		}
		if (g == 0.0 || is_shifting()) {
			e = 0.0;
		}
		if (c[C_RUNNING] == 0.0 && c[C_STARTER] > 0.0 && omega_d * 60.0 / TAU < 500.0) {
			e = 0.0;
		}
		c[C_TC_RATIO] = 1.0;
		bool conv = c[C_TC_K] > 0.0 && (gear != 0 || (is_shifting() && pending_gear != 0)) && n_driven > 0 && !tc_locked(omega_d);
		if (conv) {
			g = c[C_BOX_RATIO] == 0.0 ? gear_ratio(is_shifting() ? pending_gear : gear) : c[C_BOX_RATIO];
			omega_d = carrier * g;
			e = 0.0;
		}
		c[C_ENGAGEMENT] = conv ? clampd(omega_d / maxd(c[C_OMEGA_E], 1.0), 0.0, 1.0) : e;
		double fade = clampd(1.0 - (c[C_CLUTCH_TEMP] - 250.0) / 600.0, 0.5, 1.0);
		double capacity = c[C_CLUTCH_CAPACITY] * e * fade;
		double turbine = 0.0;
		if (conv) {
			converter(omega_d, g);
			capacity = 0.0;
			turbine = c[C_CLUTCH_TORQUE] * c[C_TC_RATIO];
			if (c[C_TC_LOCK] > 0.0 && g != 0.0) {
				double i_d = inertia_sum / (g * g) + 0.01;
				double inv = dt * (1.0 / engine_inertia + 1.0 / i_d);
				double hold = (c[C_OMEGA_E] - omega_d + dt * ((c[C_ENGINE_TORQUE] - c[C_CLUTCH_TORQUE]) / engine_inertia - (load_sum / g + turbine) / i_d)) / inv;
				hold = clampd(hold, c[C_FREEWHEEL] != 0.0 ? 0.0 : -c[C_CLUTCH_CAPACITY] * c[C_TC_LOCK], c[C_CLUTCH_CAPACITY] * c[C_TC_LOCK]);
				c[C_CLUTCH_TORQUE] += hold;
				turbine += hold;
			}
		}

		bool tors = c[C_TORSION] != 0.0 && c[C_S_TORSION_ON] != 0.0 && g != 0.0 && inertia_sum > 0.0 && !conv;
		bool locked = false;
		if (tors && capacity > 0.0) {
			double ge = g * c[C_EFFICIENCY];
			double kk = c[C_SHAFT_K];
			double i_r = 1.0 / (g * ge * engine_inertia) + 1.0 / inertia_sum;
			double cc = 2.0 * c[C_SHAFT_ZETA] * std::sqrt(kk / i_r);
			double a = c[C_OMEGA_E] / g - carrier + dt * (c[C_ENGINE_TORQUE] / (g * engine_inertia) - load_sum / inertia_sum);
			double dd = kk * dt + cc;
			double ts = (kk * c[C_WIND] + dd * a) / (1.0 + dd * dt * i_r);
			double cl = ts / ge;
			locked = std::fabs(cl) <= capacity;
			c[C_CLUTCH_TORQUE] = clampd(cl, -capacity, capacity);
		} else if (g != 0.0 && capacity > 0.0) {
			double i_d = inertia_sum / (g * g) + 0.01;
			double inv = dt * (1.0 / engine_inertia + 1.0 / i_d);
			double lock = (c[C_OMEGA_E] - omega_d + dt * (c[C_ENGINE_TORQUE] / engine_inertia - load_sum / g / i_d)) / inv;
			c[C_CLUTCH_TORQUE] = clampd(lock, -capacity, capacity);
		} else if (!conv) {
			c[C_CLUTCH_TORQUE] = 0.0;
		}
		double cl0 = c[C_CLUTCH_TORQUE];
		lash_step(dt, g, capacity, omega_d);
		if (conv) {
			c[C_WIND] = 0.0;
			c[C_WIND_V] = 0.0;
			c[C_SHAFT_TORQUE] = turbine * g * c[C_EFFICIENCY] * c[C_BOX_SHARE];
		} else if (tors) {
			wind_step(dt, g, carrier, load_sum, inertia_sum, locked && c[C_CLUTCH_TORQUE] == cl0);
		} else {
			c[C_WIND] = 0.0;
			c[C_WIND_V] = 0.0;
			c[C_SHAFT_TORQUE] = c[C_CLUTCH_TORQUE] * g * c[C_EFFICIENCY];
		}

		if (!conv) {
			c[C_CLUTCH_TEMP] += std::fabs(c[C_CLUTCH_TORQUE] * (c[C_OMEGA_E] - omega_d)) * dt / 3500.0;
		}
		c[C_CLUTCH_TEMP] -= (c[C_CLUTCH_TEMP] - 40.0) * 0.04 * dt;
		c[C_OMEGA_E] += (c[C_ENGINE_TORQUE] - c[C_CLUTCH_TORQUE]) / engine_inertia * dt;
		if (c[C_OMEGA_E] < 0.0) {
			c[C_OMEGA_E] = 0.0;
		}
		double r_now = c[C_OMEGA_E] / RPM_TO_RAD;
		c[C_OVER_REV] = c[C_ENGAGEMENT] > 0.8 ? maxd(r_now / maxd(c[C_REV_LIMIT], 1000.0) - 1.12, 0.0) : 0.0;
		if (c[C_RUNNING] != 0.0 && (r_now < 150.0 || (allow_stall && r_now < 300.0))) {
			c[C_RUNNING] = 0.0;
			emit(EV_STALLED, 0.0);
			if (!allow_stall && c[C_SEIZED] == 0.0) {
				c[C_AUTO_CRANK] = 0.4;
			}
		}

		// --- distribute wheel torque through the differentials
		for (int i = 0; i < 4; i++) {
			w[i][W_DRIVE_TORQUE] = 0.0;
		}
		double t_wheels = c[C_SHAFT_TORQUE];
		int lay = (int)c[C_LAY];
		if (lay == 0) {
			axle(dt, w[0], w[1], t_wheels, D_FRONT);
		} else if (lay == 1) {
			axle(dt, w[2], w[3], t_wheels, D_REAR);
		} else {
			if (c[C_DEAD_F] != 0.0) {
				axle(dt, w[2], w[3], t_wheels, D_REAR);
				return;
			}
			if (c[C_DEAD_R] != 0.0) {
				axle(dt, w[0], w[1], t_wheels, D_FRONT);
				return;
			}
			double t_front = t_wheels * split;
			double t_rear = t_wheels - t_front;
			double dw = (w[0][W_OMEGA] + w[1][W_OMEGA] - w[2][W_OMEGA] - w[3][W_OMEGA]) * 0.5;
			double transfer = lock_torque(dt, dw, D_CENTER, t_wheels, w[0][W_INERTIA] * 2.0);
			t_front -= transfer;
			t_rear += transfer;
			axle(dt, w[0], w[1], t_front, D_FRONT);
			axle(dt, w[2], w[3], t_rear, D_REAR);
		}
	}
};

// Car._physics_process, "tire / drivetrain substeps": every wheel's prep_substeps + first force, then
// n x (drivetrain.step, every wheel's integrate with the next force).
void car_substeps(double *buf, const Curves &cv) {
	Train t;
	t.c = buf;
	for (int i = 0; i < 4; i++) {
		t.w[i] = buf + C_SIZE + i * W_SIZE;
	}
	t.cv = &cv;
	t.ev = buf + EV_AT;
	t.ev_n = 0;
	for (int i = 0; i < 4; i++) {
		wheel_prep(t.w[i], buf);
		wheel_force(t.w[i], buf);
	}
	const int n = (int)buf[C_N_SUB];
	const int last = n - 1;
	for (int i = 0; i < n; i++) {
		t.step();
		const bool more = i < last;
		for (int k = 0; k < 4; k++) {
			wheel_integrate(t.w[k], buf, more);
		}
	}
	buf[C_EV_N] = (double)t.ev_n;
}

// ---------------------------------------------------------------- Wheel.suspension_force (the loop)

static const double TOPOUT_LEN = 0.012;
static const double TOPOUT_K = 250000.0;
static const double STOP_C = 2.5;
static const double STOP_REB = 0.8;
static const double STOP_CAP = 4.0;

void suspension(double *s) {
	const int n = (int)s[S_N];
	const double dt = s[S_DT];
	const double h = dt / n;
	const double pre = s[S_STATIC_LOAD] / s[S_TYRE_K];
	const bool on = s[S_CONTACT] != 0.0;
	const double gv = on ? (s[S_C_GROUND] - s[S_C_GROUND_PREV]) / dt : 0.0;
	const double ml = s[S_MAX_LENGTH];
	const bool arm_ok = s[S_ARM] < 1.0;
	const double ss = maxd(ml * (arm_ok ? 0.88 : 0.45) - s[S_PACKER], ml * 0.35);
	s[S_STOP_START] = ss;
	const double k_spring = s[S_SPRING_K] * (arm_ok ? 1.0 : 0.35);
	double ft_sum = 0.0;
	double fs_sum = 0.0;
	double c = s[S_COMPRESSION];
	double v = s[S_HUB_V];
	const double cg0 = s[S_C_GROUND_PREV];
	const double cg1 = s[S_C_GROUND];
	const double tk = s[S_TYRE_K];
	const double tc = s[S_TYRE_C];
	const double bd = s[S_BUMP_DAMP];
	const double rd = s[S_REBOUND_DAMP];
	const double kn = s[S_DAMP_KNEE];
	double bds = bd;
	double rds = rd;
	double bdf = bd;
	double rdf = rd;
	if (s[S_DAMP_LINEAR] == 0.0) {
		bds = bd * s[S_DAMP_SLOW];
		rds = rd * s[S_DAMP_SLOW];
		bdf = bd * s[S_BUMP_FAST];
		rdf = rd * s[S_REBOUND_FAST];
	}
	const double bkn = bds * kn;
	const double rkn = rds * kn;
	const double arb = s[S_ARB_FORCE];
	const double bsk = s[S_BUMPSTOP_K];
	const double mu = s[S_UNSPRUNG_MASS];
	const double gj = on ? s[S_GEO_JACK] : 0.0;
	const bool prog = s[S_PROGRESSIVE_STOPS] != 0.0;
	const double pn = s[S_PRELOAD_N];
	const double bl = maxd(ml - ss, 0.01);
	const double inv_bl2 = 1.0 / (bl * bl);
	const double bsc = bd * STOP_C;
	double debt = s[S_STOP_DEBT];
	const double cap = STOP_CAP * s[S_STATIC_LOAD] * h;
	for (int i = 0; i < n; i++) {
		double ft = 0.0;
		if (on) {
			double cg = lerpd(cg0, cg1, (double)(i + 1) / n);
			double defl = cg - c + pre;
			if (defl > 0.0) {
				ft = maxd(tk * defl + tc * (gv - v), 0.0);
			}
		}
		double fd;
		if (v > 0.0) {
			fd = v < kn ? bds * v : bkn + bdf * (v - kn);
		} else {
			fd = v > -kn ? rds * v : -rkn + rdf * (v + kn);
		}
		double fs = 0.0;
		if (prog) {
			fs = maxd(k_spring * c + pn, 0.0) + fd + arb + gj;
			if (c > ss) {
				double x = c - ss;
				fs += bsk * x * (0.6 + 1.4 * x * x * inv_bl2) + bsc * x / bl * v * (v > 0.0 ? 1.0 : STOP_REB);
			} else if (c < 0.0) {
				double x = -c;
				double xr = x / TOPOUT_LEN;
				fs -= TOPOUT_K * x * (1.0 + 3.0 * xr * xr) - bsc * xr * v * (v < 0.0 ? 1.0 : STOP_REB);
			}
		} else {
			fs = k_spring * c + fd + arb + gj;
			if (c > ss) {
				fs += bsk * (c - ss);
			}
		}
		v += (ft - fs) / mu * h;
		c += v * h;
		if (prog) {
			if (c < -TOPOUT_LEN) {
				c = -TOPOUT_LEN;
				double vs = maxd(v, 0.0);
				debt += mu * (v - vs);
				v = vs;
			} else if (c > ml) {
				c = ml;
				double vs = mind(v, 0.0);
				debt += mu * (v - vs);
				v = vs;
			}
			if (debt != 0.0) {
				double pay = clampd(debt, -cap, cap);
				fs += pay / h;
				debt -= pay;
			}
		} else if (c < 0.0) {
			c = 0.0;
			v = maxd(v, 0.0);
		} else if (c > ml) {
			c = ml;
			v = mind(v, 0.0);
			fs = maxd(fs, ft);
		}
		ft_sum += ft;
		fs_sum += fs;
	}
	s[S_COMPRESSION] = c;
	s[S_HUB_V] = v;
	s[S_STOP_DEBT] = debt;
	s[S_FT_SUM] = ft_sum;
	s[S_FS_SUM] = fs_sum;
}

} // namespace sbr
