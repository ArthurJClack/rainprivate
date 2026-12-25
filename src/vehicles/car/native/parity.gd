extends RefCounted
## The C++ car physics core (addons/sbr_native, native/src/core.cpp) against the scripts it copies
## (wheel.gd, drivetrain.gd), on made-up states that reach every branch: random cars' tire /
## drivetrain substeps and suspension steps, each run both ways from the same start, every number
## compared to the last bit, and the signals (stalled / started / clunk) too.
## Used by src/tools/native_parity_test (thousands of cases) and by native.gd's start-up self-test (a
## few hundred, once a run: a library that doesn't give the scripts' numbers on this machine is
## switched off). (No class_name: preload("res://src/vehicles/car/native/parity.gd").)

const Wheel := preload("res://src/vehicles/car/wheel.gd")
const Drivetrain := preload("res://src/vehicles/car/drivetrain.gd")
const NL := preload("res://src/vehicles/car/native/layout.gd")

var rng := RandomNumberGenerator.new()
var tol := 0.0                   # relative difference let through (0 = exact)
var bad := 0                     # numbers further apart than tol (and refused buffers / event mix-ups)
var differ := 0                  # numbers not the same to the last bit
var worst := 0.0                 # biggest relative difference
var first := ""                  # the first one over tol
var compared := 0
var reached := ""                # the branches the cases got into
var us_script := 0.0             # substeps: us a car a tick, scripts / core
var us_native := 0.0
var us_susp_script := 0.0
var us_susp_native := 0.0
var _events: Array = []


func _u(a: float, b: float) -> float:
	return rng.randf_range(a, b)


func _p(chance: float) -> bool:
	return rng.randf() < chance


## `cases` random cars' substeps and 2 x `cases` suspension steps through `nat` (the SbrNative object)
## and through the scripts. Fills the counters above; true when nothing differed by more than `tol`.
func run(nat: RefCounted, cases: int, rng_seed: int) -> bool:
	rng.seed = rng_seed
	var t_script := 0
	var t_native := 0
	var wheels: Array[Wheel] = []
	for i in 4:
		var w := Wheel.new()
		w.front = i < 2
		w.left = i % 2 == 0
		wheels.append(w)
	var seen := {}
	for k in cases:
		var d := Drivetrain.new()
		d.stalled.connect(func() -> void: _events.append([NL.EV_STALLED, 0.0]))
		d.started.connect(func() -> void: _events.append([NL.EV_STARTED, 0.0]))
		d.clunk.connect(func(s: float) -> void: _events.append([NL.EV_CLUNK, s]))
		_random_drivetrain(d)
		for w in wheels:
			_random_wheel(w, d)
		_random_statics()
		var n_sub: int = [2, 4, 8, 8][rng.randi() % 4]
		var dt: float = [1.0 / 120.0, 1.0 / 60.0, 1.0 / 240.0][rng.randi() % 3]
		var h := dt / n_sub
		var thr := 0.0 if _p(0.25) else (1.0 if _p(0.3) else _u(0.0, 1.0))
		var clutch := 0.0 if _p(0.6) else _u(0.0, 1.0)
		var auto_clutch := _p(0.5)
		var allow_stall := not auto_clutch and _p(0.5)
		d.set_active_inputs(dt, thr, _u(0.0, 1.0), 0.0 if _p(0.7) else _u(0.0, 1.0), _u(-1.0, 1.0), _u(0.0, 40.0),
			["tarmac", "gravel", "snow", "ice", "tarmac_old"][rng.randi() % 5])
		d.prep_substeps(wheels)
		# The core, from this start...
		var b := PackedFloat64Array()
		b.resize(NL.BUF_SIZE)
		d.npack(b, n_sub, h, dt, thr, clutch, auto_clutch, allow_stall)
		var o := NL.C_SIZE
		for w in wheels:
			w.npack(b, o, d._driven.has(w))
			o += NL.W_SIZE
		var t0 := Time.get_ticks_usec()
		var r: PackedFloat64Array = nat.call(&"car_substeps", b.duplicate(), d.curve_rpm, d.curve_on, d.curve_off, d.gears)
		t_native += Time.get_ticks_usec() - t0
		if r.size() != NL.BUF_SIZE:
			_fail("case %d: the core refused the buffer" % k)
			continue
		# ... and the scripts, from the same one.
		_events.clear()
		t0 = Time.get_ticks_usec()
		for w in wheels:
			w.prep_substeps(h, dt)
			w.compute_tire_force()
		for i in n_sub:
			d.step(h, wheels, thr, clutch, auto_clutch, allow_stall)
			for w in wheels:
				w.integrate(i < n_sub - 1)
		t_script += Time.get_ticks_usec() - t0
		var s := PackedFloat64Array()
		s.resize(NL.BUF_SIZE)
		d.npack(s, n_sub, h, dt, thr, clutch, auto_clutch, allow_stall)
		o = NL.C_SIZE
		for w in wheels:
			w.npack(s, o, d._driven.has(w))
			o += NL.W_SIZE
		for i in NL.EV_AT:
			if i != NL.C_EV_N:
				_same("case %d field %d" % [k, i], r[i], s[i])
		var n_ev := int(r[NL.C_EV_N])
		if n_ev != _events.size():
			_fail("case %d: %d events from the core, %d from the scripts" % [k, n_ev, _events.size()])
		else:
			for i in n_ev:
				if int(r[NL.EV_AT + i * 2]) != int(_events[i][0]):
					_fail("case %d: event %d kind" % [k, i])
				_same("case %d event %d" % [k, i], r[NL.EV_AT + i * 2 + 1], float(_events[i][1]))
				seen["event %d" % int(_events[i][0])] = true
		# Which branches this run reached (so a quiet pass can't be an empty one).
		if d.tc_k > 0.0: seen["converter"] = true
		if d.tc_k > 0.0 and d.tc_lock > 0.0: seen["lockup clutch"] = true
		if not d.turbo.is_empty(): seen["turbo"] = true
		if d.als_active: seen["anti-lag"] = true
		if d.launching: seen["launch control"] = true
		if d._lash_left > 0.0: seen["lash"] = true
		if d.assisting: seen["clutch assist"] = true
		if d.pedal_own: seen["pedal own"] = true
		if d.wind != 0.0: seen["torsion"] = true
		if d.over_rev > 0.0: seen["over-rev"] = true
		for w in wheels:
			if w.cover > 0.0 and w._t_on: seen["loose"] = true
			if w.bed_seat > 0.0 and w._t_on: seen["bed"] = true
			if w.plough > 0.0: seen["berm"] = true
			if w._i_dk > 0.0: seen["low-speed damping"] = true
			if w.omega == 0.0 and w._t_on: seen["locked wheel"] = true
			if w.shaft_broken: seen["broken shaft"] = true
	# The suspension step.
	var t_s_script := 0
	var t_s_native := 0
	var w0: Wheel = wheels[0]
	for k in cases * 2:
		_random_susp(w0)
		var n: int = [4, 8][rng.randi() % 2]
		var dt: float = [1.0 / 120.0, 1.0 / 60.0][rng.randi() % 2]
		w0.susp_substeps = n
		var before := [w0.compression, w0.hub_v, w0._stop_debt]
		var t0 := Time.get_ticks_usec()
		var ok := w0._susp_native(dt, n, nat)
		t_s_native += Time.get_ticks_usec() - t0
		if not ok:
			_fail("suspension %d: the core refused" % k)
			continue
		var got := [w0.compression, w0.hub_v, w0._stop_debt, w0._ft_sum, w0._fs_sum, w0.stop_start]
		w0.compression = before[0]
		w0.hub_v = before[1]
		w0._stop_debt = before[2]
		t0 = Time.get_ticks_usec()
		w0._susp_script(dt, n)
		t_s_script += Time.get_ticks_usec() - t0
		var want := [w0.compression, w0.hub_v, w0._stop_debt, w0._ft_sum, w0._fs_sum, w0.stop_start]
		for i in 6:
			_same("suspension %d value %d" % [k, i], float(got[i]), float(want[i]))
		if w0._stop_debt != 0.0: seen["stop debt"] = true
		if w0.compression >= w0.max_length: seen["bump stop"] = true
		if w0.compression < 0.0: seen["top-out"] = true
	_reset_statics()
	for w in wheels:
		w.free()
	var keys: Array = seen.keys()
	keys.sort()
	reached = ", ".join(PackedStringArray(keys))
	us_script = float(t_script) / maxi(cases, 1)
	us_native = float(t_native) / maxi(cases, 1)
	us_susp_script = float(t_s_script) / maxi(cases * 2, 1)
	us_susp_native = float(t_s_native) / maxi(cases * 2, 1)
	return bad == 0


func _fail(msg: String) -> void:
	bad += 1
	if first == "":
		first = msg


func _same(what: String, a: float, b: float) -> void:
	compared += 1
	if a == b or (is_nan(a) and is_nan(b)):
		return
	differ += 1
	var rel := absf(a - b) / maxf(maxf(absf(a), absf(b)), 1e-9)
	if is_nan(rel):
		rel = INF
	worst = maxf(worst, rel)
	if rel > tol:
		_fail("%s: core %s, scripts %s" % [what, String.num(a, 17), String.num(b, 17)])


var _statics0 := {}


func _random_statics() -> void:
	if _statics0.is_empty():
		_statics0 = {mu_brake = Wheel.mu_brake, slide_mu_drop = Wheel.slide_mu_drop, slide_lat = Wheel.slide_lat,
			loose_linear = Wheel.loose_linear, manifold_on = Drivetrain.manifold_on, torsion_on = Drivetrain.torsion_on,
			damp_linear = Wheel.damp_linear, progressive_stops = Wheel.progressive_stops}
	Wheel.slide_mu_drop = 0.0 if _p(0.1) else 0.35
	Wheel.slide_lat = 0.0 if _p(0.1) else 1.0
	Wheel.loose_linear = not _p(0.15)
	Drivetrain.manifold_on = not _p(0.1)
	Drivetrain.torsion_on = not _p(0.15)


func _reset_statics() -> void:
	if _statics0.is_empty():
		return
	Wheel.mu_brake = _statics0.mu_brake
	Wheel.slide_mu_drop = _statics0.slide_mu_drop
	Wheel.slide_lat = _statics0.slide_lat
	Wheel.loose_linear = _statics0.loose_linear
	Drivetrain.manifold_on = _statics0.manifold_on
	Drivetrain.torsion_on = _statics0.torsion_on
	Wheel.damp_linear = _statics0.damp_linear
	Wheel.progressive_stops = _statics0.progressive_stops


func _diff() -> Dictionary:
	var ty: String = ["open", "open", "locked", "lsd", "viscous", "active", "torsen"][rng.randi() % 7]
	var d := {"type": ty, "preload": _u(0.0, 120.0), "ramp": _u(0.0, 0.8), "viscous": _u(10.0, 200.0), "split": _u(0.3, 0.7)}
	if _p(0.3):
		d["ramp_decel"] = _u(0.0, 0.5)
	return d


func _random_drivetrain(d: Drivetrain) -> void:
	var n := rng.randi_range(2, 14)
	var r := _u(600.0, 1200.0)
	d.curve_rpm = PackedFloat32Array()
	d.curve_on = PackedFloat32Array()
	d.curve_off = PackedFloat32Array()
	for i in n:
		d.curve_rpm.append(r)
		d.curve_on.append(_u(60.0, 450.0))
		d.curve_off.append(-_u(3.0, 90.0) if not _p(0.03) else _u(0.0, 5.0))
		r += _u(300.0, 900.0)
	d.redline = r - _u(0.0, 600.0)
	d.torque_scale = _u(0.8, 1.6)
	d.idle_rpm = _u(650.0, 1100.0)
	d.rev_limit = d.redline + _u(-300.0, 400.0)
	d.engine_inertia = _u(0.06, 0.4)
	d.health = 1.0 if _p(0.6) else _u(0.4, 1.0)
	d.air = 1.0 if _p(0.6) else _u(0.75, 1.0)
	d.iat = 1.0 if _p(0.6) else _u(0.9, 1.03)
	d._off_floor = 0.0 if _p(0.1) else 0.75 * minf(d._interp(d.curve_off, 2500.0, false), -4.0)
	var ng := rng.randi_range(3, 7)
	d.gears = PackedFloat32Array()
	var g := _u(3.0, 4.2)
	for i in ng:
		d.gears.append(g)
		g *= _u(0.6, 0.8)
	d.reverse_ratio = _u(3.0, 4.0)
	d.final_drive = _u(3.0, 5.0)
	d.efficiency = _u(0.82, 0.95)
	d.shift_time = _u(0.08, 0.4)
	d.clutch_capacity = _u(150.0, 900.0)
	d.tc_k = 0.0
	if _p(0.35):
		d.tc_tr = _u(1.6, 2.4)
		d.tc_k = _u(1500.0, 2800.0) * Drivetrain.RPM_TO_RAD / sqrt(_u(80.0, 400.0))
		if _p(0.6):
			d.tc_lock = 0.0 if _p(0.3) else _u(0.0, 1.0)
			d.box_ratio = 0.0 if _p(0.4) else _u(2.0, 14.0)
			d.box_share = 1.0 if _p(0.4) else _u(0.0, 1.0)
			d.freewheel = _p(0.3)
	d.lash_deg = 0.0 if _p(0.1) else _u(0.5, 4.0)
	d.shaft_k = _u(12000.0, 30000.0)
	d.shaft_zeta = _u(0.05, 0.3)
	d.torsion = not _p(0.15)
	d.layout = ["FWD", "RWD", "AWD"][rng.randi() % 3]
	d.front_diff = _diff()
	d.rear_diff = _diff()
	d.center_diff = _diff()
	d.turbo = {}
	if _p(0.45):
		d._t_spool0 = _u(1800.0, 3500.0)
		d._t_spool1 = d._t_spool0 + _u(500.0, 2500.0)
		d._t_lag = _u(0.2, 1.2)
		d._t_gain = _u(0.2, 0.9)
		d._t_soak = _u(0.5, 1.0)
		d.turbo = {"spool_start": d._t_spool0, "spool_full": d._t_spool1, "lag": d._t_lag, "gain": d._t_gain}
		d.boost = _u(0.0, 1.1)
		d._boost_thr = _u(0.0, 1.0)
		d._wg = _u(0.0, 1.0)
		d._shaft = _u(0.0, 1.1)
		d._soak = _u(0.0, 1.0)
		d.als = _u(0.3, 0.9) if _p(0.3) else 0.0
	d.lc_rpm = _u(3000.0, 5500.0) if _p(0.2) else 0.0
	d.flat_shift = _p(0.2)
	d._shift_rpm = _u(1000.0, 7000.0)
	d.gear = rng.randi_range(-1, ng)
	d.pending_gear = d.gear
	d.shift_timer = 0.0
	if _p(0.2):
		d.pending_gear = rng.randi_range(-1, ng)
		d.gear = 0
		d.shift_timer = _u(0.001, 0.3)
	d.since_shift = _u(0.0, 3.0)
	d.running = not _p(0.15)
	d.omega_e = (0.0 if _p(0.03) else _u(100.0, 9000.0) if _p(0.8) else _u(0.0, 600.0)) * Drivetrain.RPM_TO_RAD
	if not d.running and _p(0.5):
		d.omega_e = _u(0.0, 450.0) * Drivetrain.RPM_TO_RAD
	d._starter = _u(0.0, 1.5) if (not d.running and _p(0.6)) else 0.0
	d.starter_k = _u(0.3, 1.0)
	d.no_start = _p(0.05)
	d.seized = _p(0.03)
	d._restart_assist = _p(0.1)
	d._auto_crank = -1.0
	d._man = _u(0.0, 1.0)
	d._idle_i = _u(-5.0, 5.0)
	d._limiter = _u(0.0, 0.07) if _p(0.1) else 0.0
	d.clutch_temp = _u(40.0, 700.0) if _p(0.2) else _u(40.0, 120.0)
	d._lash_side = 1.0 if _p(0.5) else -1.0
	d._lash_left = _u(0.0, 0.3) if _p(0.2) else 0.0
	d.wind = _u(-0.05, 0.05)
	d.clutch_torque = _u(-300.0, 300.0)
	d._auto_engagement = _u(0.0, 1.0) if _p(0.5) else 1.0
	d._auto_locked = _p(0.5)
	d.pedal_own = _p(0.15)
	d.pedal_hands = _p(0.5)
	d.clutch_assist = _p(0.7)
	d._assist_e = _u(0.0, 1.0) if _p(0.4) else 1.0
	d._ff_idle = -1.0


func _random_wheel(w: Wheel, d: Drivetrain) -> void:
	w.contact = not _p(0.1)
	w.load = 0.0 if _p(0.05) else _u(50.0, 9000.0)
	w.ref_load = _u(2000.0, 5000.0)
	w._mu = _u(0.08, 1.6)
	w.grip_scale = _u(0.8, 1.1)
	w._stud_mu = _u(0.0, 0.5) if _p(0.2) else 0.0
	w._peak_slip = _u(0.06, 0.22)
	w._peak_angle = _u(0.07, 0.3)
	w._mu_l = _u(0.2, 0.9)
	w._coh = _u(0.0, 400.0)
	w.brake_torque = 0.0 if _p(0.5) else _u(0.0, 3500.0)
	w.rolling_torque = _u(0.0, 80.0)
	w.rub_torque = _u(0.0, 100.0) if _p(0.1) else 0.0
	w.relax_long = _u(0.1, 0.3)
	w.relax_lat = _u(0.3, 0.6)
	w.radius = _u(0.27, 0.37)
	w.inertia = _u(0.6, 1.8)
	w.v_long = _u(-3.0, 3.0) if _p(0.35) else _u(-10.0, 60.0)
	w.v_lat = _u(-0.3, 0.3) if _p(0.4) else _u(-15.0, 15.0)
	w._tc_c = _u(1.2, 1.9)
	w._tc_b = _u(0.8, 8.0)
	w._tc_e = _u(-1.6, -0.5)
	w.hb_share = _u(0.0, 1.0) if _p(0.2) else 0.0
	w._al_long = _u(0.9, 1.0)
	w._al_lat = _u(0.85, 1.05)
	w.cover = _u(0.0, 1.0) if _p(0.5) else 0.0
	w.patch_len = _u(0.08, 0.6)
	w._shear_k = _u(0.004, 0.06)
	w.tire_give = _u(0.001, 0.02) if _p(0.7) else 0.0
	w.bed_seat = _u(0.0, 1.0) if _p(0.5) else 0.0
	w._bed_k = _u(0.01, 0.15)
	w._bed = _u(1.0, 1.7)
	w._spin_fade = _u(0.0, 0.85)
	w._bull = _u(0.0, 400.0) if _p(0.6) else 0.0
	w._berm = _u(0.0, 1.6)
	w.driven = (d.layout == "AWD") or (d.layout == "FWD") == w.front
	w.shaft_broken = _p(0.04)
	var roll := w.v_long / w.radius
	w.omega = 0.0 if _p(0.1) else (roll * _u(0.9, 1.1) if _p(0.6) else roll * _u(-0.5, 3.0) + _u(-20.0, 20.0))
	w.kappa = _u(-0.2, 0.2) if _p(0.7) else _u(-8.0, 8.0)
	w.slip_lat = _u(-0.2, 0.2) if _p(0.7) else _u(-8.0, 8.0)
	w._slide_ex = _u(0.0, 15.0) if _p(0.5) else 0.0
	w.fx = _u(-5000.0, 5000.0)
	w.fy = _u(-5000.0, 5000.0)
	w.fx_sum = 0.0
	w.fy_sum = 0.0
	w.drive_torque = _u(-500.0, 500.0)


func _random_susp(w: Wheel) -> void:
	Wheel.damp_linear = _p(0.15)
	Wheel.progressive_stops = not _p(0.15)
	w.static_load = _u(1500.0, 5500.0)
	w.tyre_k = _u(120000.0, 320000.0)
	w.tyre_c = _u(100.0, 800.0)
	w.max_length = _u(0.12, 0.35)
	w.contact = not _p(0.15)
	var c := _u(-0.012, w.max_length) if _p(0.8) else (w.max_length if _p(0.5) else -Wheel.TOPOUT_LEN)
	w.compression = c
	w._c_ground = c + _u(-0.03, 0.03) if _p(0.8) else c + _u(-0.3, 0.3)
	w._c_ground_prev = w._c_ground + (_u(-0.004, 0.004) if _p(0.8) else _u(-0.05, 0.05))
	w.arm = 1.0 if _p(0.05) else _u(0.0, 0.9)
	w.packer = _u(0.0, 0.05) if _p(0.2) else 0.0
	w.spring_k = _u(12000.0, 90000.0)
	w.hub_v = _u(-0.5, 0.5) if _p(0.7) else _u(-6.0, 6.0)
	w.bump_damp = _u(800.0, 6000.0)
	w.rebound_damp = _u(1200.0, 9000.0)
	w.damp_knee = _u(0.05, 0.3)
	w.damp_slow = _u(1.0, 2.0)
	w.bump_fast = _u(0.5, 1.2)
	w.rebound_fast = _u(0.5, 1.2)
	w.arb_force = _u(-3000.0, 3000.0) if _p(0.7) else 0.0
	w.bumpstop_k = _u(60000.0, 200000.0)
	w.unsprung_mass = _u(20.0, 60.0)
	w.geo_jack = _u(-800.0, 800.0) if _p(0.5) else 0.0
	w.preload_n = _u(0.0, 2500.0) if _p(0.3) else 0.0
	w._stop_debt = _u(-200.0, 200.0) if _p(0.15) else 0.0
