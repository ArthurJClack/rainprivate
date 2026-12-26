extends RefCounted
## One car heard. The engine is worked out cylinder by cylinder from data/car_sounds.json and what the drivetrain is
## doing; tires, wind, turbo, gears, brakes and knocks from the simulation. Nothing recorded. full: the car we are in.

const Voices := preload("res://src/view/voices.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const Surfaces := preload("res://src/world/surfaces.gd")
const Models := preload("res://src/vehicles/models.gd")
const PATH := "res://data/car_sounds.json"
const K := Voices.Kind
enum Hit { PANEL, PING, PLASTIC, GLASS, WOOD, ROCK, DIRT, CLUNK, TICK, SHUNT }
const HEAT_UP := [0.25, 0.6, 1.4, 2.2]
const HEAT_DOWN := [0.6, 1.0, 2.2, 3.5]
const CARRY := [1.0, 0.92, 0.85, 0.85]
const TEETH := [13, 19, 25, 29, 33, 37, 41, 43]
static var rows: Dictionary = {}

var row: Cars.Row
var car: Car
var full := false
var _to: Voices
var _d: Dictionary
var _s: Dictionary
var _all: Array[Voices.Voice] = []
var _pipe: Voices.Voice
var _bay: Voices.Voice = null
var _tires: Array[Voices.Voice] = []
var _wind: Voices.Voice = null
var _turbo: Voices.Voice = null
var _gear: Voices.Voice = null
var _body: Voices.Voice
var _chassis: Voices.Voice
var _e := PackedFloat32Array()
var _p := PackedFloat32Array()
var _t := PackedFloat32Array()
var _x := PackedFloat32Array()
var _heat := PackedFloat32Array([0.2, 0.18, 0.15, 0.12])
var _metal := 0.1
var _lift := 0.0
var _box := Vector3.ZERO
var _peak := 200.0
var _throttle := 0.0
var _slow := 0.0
var _push := ""                    # on two wheels: none, electric or legs (data/bikes.json)
var _pawl := 0.0
var _belled := false
var _slap := 0.0                   # what a wave still sounds like
var _dips := false                 # the oars are in the water


func setup(to: Voices, p_row: Cars.Row, p_full: bool) -> void:
	if rows.is_empty():
		rows = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		rows.erase("_schema")
	_to = to
	row = p_row
	car = row.car
	full = p_full
	_d = rows[row.model]
	_push = String(Models.row(row.model).bike.push) if Models.bike(row.model) else "oars" if Models.boat(row.model) and Models.pedal(row.model) else ("electric" if Models.row(row.model).has("electric") else "")
	_s = _d.sound
	_e.resize(18)
	_p = PackedFloat32Array(_d.pipes)
	_t.resize(12)
	_x.resize(21)
	for i in range(10, 20):
		_x[i] = 1.0
	var loud := float(_s.get("loud", 0.0))
	var shape: Dictionary = Models.row(row.model).shape
	var front := float(_d.engine_z)
	_pipe = _add(K.ENGINE, Vector3(float(shape.width) * 0.27, -0.1, float(shape.back)), 4.0 + loud * 0.6, 750.0 + 120.0 * loud, 0.6, 0.45)
	_pipe.axis = Vector3.BACK
	_pipe.beam_hz = 1900.0 + 150.0 * loud
	_engine(_pipe, 0.0)
	if full:
		_bay = _add(K.ENGINE, Vector3(0.0, 0.25, front), 2.5, 2400.0, 0.8)
		_bay.axis = Vector3.FORWARD
		_bay.beam_hz = 2600.0
		_bay.beam_cut = 0.45
		_engine(_bay, float(_d.ticks))
		for w in car.wheels:
			_tires.append(_add(K.TIRE, w.position + Vector3(0, -0.25, 0), 2.5, 1300.0, 0.85, 0.35))
		_wind = _add(K.WIND, Vector3(0.0, 0.55, -0.6), 3.0, 3200.0, 0.8)
		_wind.width = 1.0
		_wind.delay = false
		if bool(_d.turbo):
			_turbo = _add(K.TURBO, Vector3(0.25, 0.2, front), 2.0, 3800.0, 0.7)
		_box = Vector3(0.0, -0.1, front * (0.45 if String(car.drivetrain.layout) != "FWD" else 0.9))
		_gear = _add(K.GEAR, _box, 1.5, 5000.0, 1.0, 0.8)
		for i in 9:
			_peak = maxf(_peak, car.drivetrain.torque_on(lerpf(car.drivetrain.idle_rpm, car.drivetrain.redline, i / 8.0)) * car.drivetrain.torque_scale)
	else:
		_tires.append(_add(K.TIRE, Vector3(0, -0.4, 0), 2.5, 1300.0, 0.85, 0.35))
	_body = _add(K.HITS, Vector3(0.0, 0.1, 0.0), 3.0, 4000.0, 1.0, 0.7)
	_chassis = _add(K.CHASSIS, Vector3(0.0, 0.0, -0.9), 3.0, 3000.0, 0.8)
	car.impact.connect(_knock)
	if car is Cars.Boat:
		(car as Cars.Boat).struck.connect(_slam)
	car.gear_changed.connect(_shifted)
	car.drivetrain.clunk.connect(_clunk)
	car.drivetrain.blow_off.connect(_blow_off)


func stop() -> void:
	for v in _all:
		_to.remove(v)
	_all.clear()
	if is_instance_valid(car):
		car.impact.disconnect(_knock)
		if car is Cars.Boat:
			(car as Cars.Boat).struck.disconnect(_slam)
		car.gear_changed.disconnect(_shifted)
		car.drivetrain.clunk.disconnect(_clunk)
		car.drivetrain.blow_off.disconnect(_blow_off)


func _add(kind: Voices.Kind, at: Vector3, ref: float, hz: float, gain: float, width: float = 0.6) -> Voices.Voice:
	var v := _to.add(kind, car, at, ref, hz, gain, width)
	_all.append(v)
	return v


## The model where every cylinder lets its pressure out down its own pipe.
func _engine(v: Voices.Voice, ticks: float) -> void:
	v.stream.call(&"set_config", PackedFloat32Array(_d.config))
	v.put(PackedFloat32Array([1.0, _d.hicam, ticks if ticks > 0.0 else 1.0, 0.0 if full else 1.0]), 59)
	v.put(PackedFloat32Array(_d.size), 14)


# ---------------------------------------------------------------------------------------------------------- every frame
func update(delta: float) -> void:
	_run(delta)
	_roll()
	_rest(delta)


func _run(delta: float) -> void:
	var dt := car.drivetrain
	var rpm := dt.rpm()
	# A car driven elsewhere has its pedal from its look.
	var thr: float = dt.throttle_eff if not car.freeze else car.throttle_input
	_throttle = lerpf(_throttle, thr, 1.0 - exp(-25.0 * delta))
	thr = _throttle
	var r := rpm / maxf(dt.redline, 1000.0)
	var load := 0.24 + 0.76 * thr + dt.boost * (0.9 if thr > 0.2 else 0.3)
	_lift = _lift + delta if thr < 0.1 else 0.0
	_warm(delta, r, load, thr, dt.running)
	var pop := 0.0
	if dt.running and thr < 0.12 and r > 0.4:
		pop = float(_s.pops) * 0.10 * (r - 0.3) * (1.0 + 2.0 * exp(-_lift * 2.5)) * smoothstep(0.18, 0.4, maxf(_heat[1], _metal)) * (0.6 + 0.8 * _heat[0])
	var rasp := float(_s.rasp)
	var v := _e
	v[0] = rpm
	v[1] = load
	v[2] = thr
	v[3] = 1.0 if dt.running else 0.0
	v[4] = 0.85 if dt._fuel_cut else 0.0
	v[5] = 0.0
	v[6] = pop
	v[7] = _s.lumpy
	v[8] = dt.redline
	v[9] = 0.35
	v[10] = clampf((0.7 - dt.health) * 0.25, 0.0, 0.25)
	v[11] = 0.7 if bool(_d.turbo) else 0.0
	v[12] = 0.3
	v[13] = clampf(0.5 + rasp * 0.4, 0.0, 1.0)
	v[14] = clampf(0.12 + rasp * 0.3, 0.0, 0.6)
	v[15] = 1.0
	v[16] = dt.idle_rpm
	v[17] = clampf(float(_s.open) * 0.5 + rasp * 0.6, 0.0, 1.0)
	_pipe.put(v)
	for i in 4:
		_p[11 + i] = _heat[i]
	_p[15] = _d.bang
	_p[22] = _d.tune.pop_depth
	_p[7] = float((_d.pipes as Array)[7]) * 0.8
	_pipe.put(_p, 34)
	var alive := dt.running or rpm > 60.0
	if _push in ["electric", "legs", "oars"]:
		alive = false
	_pipe.gain = pow(db_to_linear(float(_s.get("loud", 0.0))), 0.4) if alive else 0.0
	if _bay != null:
		v[5] = 1.0
		v[17] = _s.intake
		_bay.put(v)
		_bay.gain = 0.55 + 0.6 * float(_s.intake) if alive else 0.0


## Hot gas carries sound faster: the pipes ring higher after a hard pull, and only a hot one lights what is left in it.
func _warm(delta: float, r: float, load: float, thr: float, on: bool) -> void:
	var h := (0.1 + 0.9 * clampf(load, 0.0, 1.6) / 1.2 * (0.3 + 0.7 * clampf(r, 0.0, 1.1))) * (0.7 if thr < 0.05 and r > 0.25 else 1.0) if on else 0.0
	for i in 4:
		var want := clampf(h, 0.0, 1.0) * float(CARRY[i])
		_heat[i] += (want - _heat[i]) * clampf(delta / float(HEAT_UP[i] if want > _heat[i] else HEAT_DOWN[i]), 0.0, 1.0)
		h = _heat[i]
	_metal += (_heat[0] - _metal) * clampf(delta / (9.0 if _heat[0] > _metal else 22.0), 0.0, 1.0)


func _roll() -> void:
	if car is Cars.Boat:
		return
	var most := PackedFloat32Array()
	most.resize(12)
	for i in 4:
		var w := car.wheels[i]
		var v := _t
		var loud := 0.9
		v.fill(0.0)
		if w.contact or car.freeze:
			var sd: Dictionary = Surfaces.get_def(w.surface)
			var family := String(sd.sound)
			v[0] = maxf(absf(w.v_long), absf(w.omega * w.radius) * 0.6) if not car.freeze else absf(car.speed)
			v[1] = w.slip_speed() if not car.freeze else 0.0
			v[2] = clampf(w.load / maxf(w.nominal_load, 1.0), 0.0, 2.5) if not car.freeze else 1.0
			v[3] = 1.0 if family == "hard" else 0.0
			v[4] = 1.0 if family == "gravel" else 0.0
			v[5] = 1.0 if family == "soft" else 0.0
			v[6] = maxf(car.wetness if family == "hard" else 0.0, clampf(w.feature_water * 20.0, 0.0, 1.0))
			v[7] = 720.0 * (1.0 + 0.03 * (i % 2) - 0.02 * (i / 2))
			v[8] = clampf(float(sd.rough) * 18.0, 0.0, 1.0)
			if w.surface == "tarmac_rumble":       # it wakes up whoever nods off
				v[7] = 210.0
				v[8] = 1.0
				loud = 2.2
			v[11] = clampf(maxf(absf(w.omega * w.radius) - absf(w.v_long), 0.0) / maxf(v[1], 0.01), 0.0, 1.0) if w.driven else 0.0
		if full:
			_tires[i].put(v)
			_tires[i].gain = loud if v[0] > 0.3 or v[1] > 0.3 else 0.0
		else:
			for k in 12:
				most[k] = maxf(most[k], v[k])
	if not full:
		_tires[0].put(most)
		_tires[0].gain = 1.2 if most[0] > 0.3 or most[1] > 0.3 else 0.0


func _rest(delta: float) -> void:
	var dt := car.drivetrain
	var v := row.vel
	if _wind != null:
		var side := clampf(absf(v.normalized().dot(car.basis.x)) * 2.0, 0.0, 1.0) if v.length() > 3.0 else 0.0
		_wind.put(PackedFloat32Array([v.length(), _to.open if _to.inside == car else 1.0, side, 0.6]))
		_wind.gain = 0.18 if v.length() > 2.0 else 0.0
	if _turbo != null:
		var shaft := clampf(maxf(dt._shaft, dt.boost), 0.0, 1.3)
		var flow := dt.throttle_eff * clampf(dt.rpm() / maxf(dt.redline, 1.0), 0.0, 1.0)
		_turbo.put(PackedFloat32Array([shaft, dt.boost, flow, 0.4, clampf(dt._wg, 0.0, 1.0) * flow * clampf(dt.boost * 1.2, 0.0, 1.2), 0.0]))
		_turbo.gain = 0.6 if shaft > 0.03 else 0.0
	if _gear != null and not car is Cars.Boat:
		var g := 0 if dt.is_shifting() else dt.gear
		var out := absf(dt.box_out) / TAU
		var into := out / maxf(dt.final_drive, 0.01) * absf(dt.gear_ratio(g)) if g != 0 else 0.0
		var straight := 1.0 if dt.box_kind in ["dog", "seq"] or g < 0 else 0.1
		_gear.put(PackedFloat32Array([into * float(TEETH[clampi(absi(g), 0, TEETH.size() - 1)]), into, clampf(dt.clutch_torque / _peak, -1.5, 1.5), straight, out / maxf(dt.final_drive, 0.01) * 41.0, out, out if String(dt.layout) != "FWD" else 0.0]))
		_gear.gain = 0.5 if out > 1.0 else 0.0
		if _push == "electric":        # the motor sings
			var turns := absf(car.speed) * 1.2
			_gear.put(PackedFloat32Array([turns * 24.0, turns, 0.25 + 0.9 * _throttle, 0.55, turns * 41.0, turns, 0.0]))
			_gear.gain = 0.35 if turns > 0.6 else 0.0
		elif _push == "legs":
			_gear.gain = 0.0
			_coast(delta)
	# Pads on discs, water off the tires, the horn, a pump.
	var rub := car.brake_input * clampf(absf(car.speed) / 20.0, 0.0, 1.0)
	var churn := 0.0
	for w in car.wheels:
		churn = maxf(churn, clampf(w.feature_water * 12.0, 0.0, 1.0) * clampf(absf(car.speed) / 15.0, 0.0, 1.0))
	if car is Cars.Boat:
		rub = 0.0
		churn = _water(delta, car as Cars.Boat)
	# Old pads sing in the last few m/s.
	_slow = lerpf(_slow, car.brake_input * smoothstep(4.5, 2.0, absf(car.speed)) * smoothstep(0.2, 0.8, absf(car.speed)) if bool(_d.old) else 0.0, 1.0 - exp(-10.0 * delta))
	var horn := row.look[16] & Cars.F.HORN != 0
	if _push == "legs":                # a bell
		if horn and not _belled:
			_body.at = Vector3(0.1, 0.5, -0.4)
			_body.trigger(Hit.PING, 0.6, 0.55)
		_belled = horn
		horn = false
	if _push == "oars":
		horn = false
	_x[0] = rub * 0.5
	_x[1] = absf(car.speed) * 0.5
	_x[2] = _slow * 0.35
	_x[3] = 2300.0 + float(row.id & 7) * 130.0
	_x[4] = churn
	_x[5] = 0.12 if full and dt.running and not car is Cars.Boat else 0.0
	_x[6] = 640.0 + 70.0 * clampf(dt.rpm() / maxf(dt.redline, 1.0) * 2.0, 0.0, 1.0)
	_x[7] = 1.0 if horn else 0.0
	_x[8] = clampf(400.0 * pow(1300.0 / float(_d.mass), 0.3), 320.0, 500.0)
	_chassis.put(_x)
	_chassis.gain = 1.0 if horn or rub > 0.003 or churn > 0.003 or _x[5] > 0.0 or _slow > 0.003 else 0.0
	_body.gain = 0.9


## Water along the hull, in from the bow, and what an oar does to it.
func _water(delta: float, b: Cars.Boat) -> float:
	_slap = maxf(_slap - delta * 1.7, 0.0)
	var rush := clampf(absf(b.speed) / 15.0, 0.0, 1.0) * clampf(b.under * 1.4, 0.0, 1.0)
	if b.oars():
		var pulls := maxf(sin(b.stroke), 0.0) * absf(b.pull)
		if pulls > 0.25 and not _dips:
			_body.at = Vector3(0.0, 0.3, -0.4)
			_body.trigger(Hit.WOOD, 0.13 + 0.08 * randf(), 0.55 + 0.12 * randf())      # the lock creaks
		_dips = pulls > 0.25
		rush = maxf(rush, 0.4 * pulls * pulls)
	return clampf(rush + _slap, 0.0, 1.0)


func _slam(dv: float) -> void:
	_slap = clampf(_slap + dv * 0.14, 0.0, 1.0)
	_body.at = Vector3(0.0, -0.3, -1.2)
	_body.trigger(Hit.SHUNT, clampf(dv * 0.09, 0.1, 0.8), 0.7)
	_body.trigger(Hit.WOOD, clampf(dv * 0.05, 0.05, 0.5), 0.5)


## The freewheel ticks when nobody pedals.
func _coast(delta: float) -> void:
	if _throttle > 0.05 or absf(car.speed) < 1.0 or bool(Models.row(row.model).shape.get("fixed", false)):
		return
	_pawl += delta * minf(absf(car.speed) * 4.0, 24.0)
	if _pawl >= 1.0:
		_pawl = fmod(_pawl, 1.0)
		_body.at = Vector3(0.0, -0.1, 0.5)
		_body.trigger(Hit.TICK, 0.16, 0.7)


# --------------------------------------------------------------------------------------------------------- things that happen
func _knock(dv: float, local: Vector3) -> void:
	var k := clampf(dv / 8.0, 0.1, 1.2)
	_body.at = local.limit_length(2.0)
	_body.trigger(Hit.PANEL, k, 1.0 + k * 0.6)
	if dv > 2.5:
		_body.trigger(Hit.PLASTIC, k * 0.8)
	if dv > 7.0:
		_body.trigger(Hit.GLASS, k * 0.35)


func _shifted(_g: int) -> void:
	if not full:
		return
	_body.at = _box
	match String(car.drivetrain.box_kind):
		"dog", "seq":
			_body.trigger(Hit.TICK, 0.5, 1.2)
			_body.trigger(Hit.PING, 0.35, 1.3)
			_body.trigger(Hit.CLUNK, 0.4, 0.8)
		"auto", "dct":
			_body.trigger(Hit.SHUNT, 0.15, 1.2)
		_:
			_body.trigger(Hit.CLUNK, 0.28, 0.9)


func _clunk(k: float) -> void:
	if full:
		_body.at = Vector3(0.0, -0.25, 0.0)
		_body.trigger(Hit.SHUNT, clampf(0.12 + 0.3 * k, 0.1, 0.6))


func _blow_off(boost: float) -> void:
	if _turbo != null:
		_turbo.trigger(0, clampf(boost, 0.15, 1.5) * 0.35)


## A door: the latch and the panel behind it.
func door(side: float, shut: bool) -> void:
	_body.at = Vector3(side * 0.8, 0.2, 0.0)
	if shut:
		_body.trigger(Hit.PANEL, 0.4, 0.75)
		_body.trigger(Hit.CLUNK, 0.5, 1.1)
	else:
		_body.trigger(Hit.TICK, 0.5, 0.9)
		_body.trigger(Hit.CLUNK, 0.2, 1.5)
