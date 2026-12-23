extends RefCounted
## Oil and coolant, in real units (owner 2026-11-26 "upgrade the cars model too": the old model was made-up
## units sized so a healthy car could never run hot). Now:
##   * Heat comes from the engine itself (engine_specs.txt displacement): of the work the burning charge does,
##     about 3/4 as much again goes into the cylinder walls (the coolant), and the friction (the FMEP law's
##     constant + rpm + rpm^2 terms) heats the oil and coolant too. Idle is mostly friction and throttling.
##   * The radiator is a heat exchanger: core face area sized off the engine's rated power (bigger with the
##     alloy / re-cored upgrades), air through it from ram (speed, about a quarter gets through the grille and
##     core) or the fan (electric on most cars, engine-driven clutch fan on old RWD ones), mass flow by the
##     air's real density (thin air in the Rockies cools less, like it makes less power), effectiveness from
##     NTU. An old core is part blocked (fins rotted, scale inside) until it's replaced.
##   * A thermostat gates it (opens at 88 C, wide open ~100 C); low coolant leaves air in the core.
##   * Oil runs hotter than the water by what the block can pass across (sustained high revs = hot oil),
##     sheds a little to the air off the sump.
##   * Oil surge: a wet sump's pickup uncovers under sustained cornering / braking. The g it takes falls as the
##     level drops (a quart low on a long gravel sweeper is how real rally engines die), a baffled sump holds
##     on far longer. Pressure drops in bursts, the oil light flickers, and at revs it wears the engine.
## A healthy, fresh car has margin to spare however it's driven; an old one on a hot day, flat out up a long
## climb at walking pace, can run hot (as real ones do). Damage:
##   * a hard frontal hit can hole the radiator (coolant leaks, then it overheats),
##   * a hard landing or bottoming out can crack the sump (oil leaks, then pressure drops),
##   * running hot (>115 C) or with low oil pressure at revs wears the engine: less power, and at
##     100 % wear it seizes and won't restart.
## Air-cooled engines (VW flat four, Corvair) have no radiator: an engine-driven fan blows the fins, so
## "coolant" stands for the head temperature and nothing can hole.
## (No class_name on purpose: preload("res://src/car/engine_fluids.gd").)


const THERMOSTAT := 88.0       # starts to open (C); wide open 12 C above
const FAN_ON := 96.0           # electric fan on / off (C)
const FAN_OFF := 91.0
const OIL_CAP := 4.0          # liters
const COOLANT_CAP := 6.0
const CP_COOLANT := 3.6        # kJ/kg K, 50/50 glycol
const CP_OIL := 1.9
const CP_AIR := 1.005
const RHO_SEA := 1.225
const UA_PER_M2 := 9.0         # kW/K per m^2 of core at 5 m/s face velocity (tube + louvered fin)
const RAM_SHARE := 0.3         # of road speed that gets through grille + core as face velocity
const AIR_COOLED := ["vw1600", "vw1300", "vw1200", "vw1500", "corvair164", "corvair140", "corvair110"]

var oil := OIL_CAP
var coolant := COOLANT_CAP
var coolant_temp := 40.0       # C (starts warm-ish: the car's been idling at the start)
var oil_temp := 40.0
var oil_pressure := 0.0        # bar
var radiator_leak := 0.0       # liters / minute
var sump_leak := 0.0
var wear := 0.0                # 0..1 engine damage
var seized := false
var steam := 0.0               # 0..1 for effects (boiling over)
var ambient := 18.0            # air temperature (C); only a default: car.gd sets it from the stage at setup and from the weather every tick
var air_rho := RHO_SEA         # the air's density (kg/m^3): car.gd sets it (altitude, temperature, humidity)
var g_horiz := 0.0             # sustained horizontal g (cornering + braking + accel): car.gd, for oil surge
var fan := false
var heat_kw := 0.0             # what went into the coolant last step (kW), for the drivetrain view / tests
var shed_kw := 0.0             # what the radiator shed
var surge := 0.0               # 0..1: how uncovered the oil pickup is

var breaks := true               # it can wear out and be holed
var _power_kw := 100.0
## The ECU's tune (engine_build.gd d.tune_carry, tune_sim.carry): per rpm, degrees of timing kept under
## the knock limit on a 77 F day and how hard the map is on the engine at full load. {} = factory map.
var tune_carry: Dictionary = {}
var knock := 0.0                 # 0..1 for the gauges / sounds: knocking right now
var _cool_k := 1.0               # radiator upgrade: cooling multiplier (bigger core)
var exposed := 1.0               # body_panels.gd: 1.6 with the front bumper gone (nothing in front of the radiator)
var _guard := 1.0                # radiator guard: fraction of a frontal hit's chance that gets through
var _liters := 2.0               # displacement
var _core_m2 := 0.3              # radiator core face area
var _foul := 0.0                 # share of the core that's blocked (age, rust)
var _clutch_fan := false         # engine-driven fan (old RWD cars), else electric
var _air_cooled := false
var _c_engine := 60.0            # kJ/K: the iron / aluminum that warms with the coolant
var _baffle := 1.0               # sump: how much g it takes to uncover the pickup, x


## spec: `fluids` of a car's numbers; `st` what state() gave, or nothing for a sound engine.
func setup(spec: Dictionary, st: Dictionary = {}) -> void:
	_power_kw = float(spec.power_kw)
	_liters = float(spec.liters)
	_core_m2 = float(spec.core_m2)
	_foul = float(spec.foul)
	_clutch_fan = bool(spec.clutch_fan)
	_air_cooled = bool(spec.air_cooled)
	_c_engine = float(spec.c_engine)
	_baffle = float(spec.baffle)
	_cool_k = float(spec.cool_k)
	oil = float(st.get("oil", OIL_CAP))
	coolant = float(st.get("coolant", COOLANT_CAP))
	wear = float(st.get("wear", 0.0))
	radiator_leak = float(st.get("radiator_leak", 0.0))
	sump_leak = float(st.get("sump_leak", 0.0))
	coolant_temp = 60.0
	oil_temp = 55.0


func state() -> Dictionary:
	return {oil = oil, coolant = coolant, wear = wear, radiator_leak = radiator_leak, sump_leak = sump_leak}


## Per physics tick. `power_w`: engine output (W, >= 0); `rpm`, `redline`; `speed` m/s.
func step(dt: float, running: bool, power_w: float, rpm: float, redline: float, speed: float) -> void:
	# Leaks.
	coolant = maxf(coolant - radiator_leak / 60.0 * dt, 0.0)
	oil = maxf(oil - sump_leak / 60.0 * dt, 0.0)
	var cfill := coolant / COOLANT_CAP
	var ofill := oil / OIL_CAP

	# Heat (kW). Friction power from the FMEP law (bar = 0.75 + 0.10 N + 0.025 N^2, N in krpm, a warm engine);
	# indicated power = what reached the crank + friction; the walls take ~2/3 of that again, the friction
	# itself ends up half in the coolant, half in the oil (+ the piston cooling's share of the walls').
	var heat := 0.0
	var oil_in := 0.0
	if running:
		var n := rpm / 1000.0
		var fmep := 0.75 + 0.10 * n + 0.025 * n * n
		var p_f := fmep * 1e5 * _liters * 1e-3 * rpm / 120.0 / 1000.0
		var p_i := power_w / 1000.0 + p_f
		heat = 0.65 * p_i + 0.5 * p_f + 0.9 * _liters   # (+ idle throttling losses)
		oil_in = 0.08 * p_i + 0.5 * p_f
	heat_kw = heat
	if coolant_temp > FAN_ON:
		fan = true
	elif coolant_temp < FAN_OFF:
		fan = false
	# Air through the core (face velocity, m/s): ram + the fan (a clutch fan scales with revs and is always
	# turning; an electric one switches on hot). Air-cooled: the engine's own blower, always on.
	var v_fan := 0.0
	if running:
		if _air_cooled:
			v_fan = 2.0 + 3.5 * clampf(rpm / 4000.0, 0.0, 1.5)
		elif _clutch_fan:
			v_fan = clampf(rpm / 2000.0, 0.4, 1.0) * (3.2 if coolant_temp > FAN_OFF else 1.2)
		elif fan:
			v_fan = 3.0
	var v_ram := absf(speed) * RAM_SHARE * (0.6 if _air_cooled else 1.0)   # (a rear engine gets less of it)
	var v_face := sqrt(v_ram * v_ram + v_fan * v_fan) + 0.2
	var area := _core_m2 * (1.0 - _foul)
	var c_air := air_rho * area * v_face * CP_AIR                       # kW/K
	var ua := UA_PER_M2 * area * sqrt(v_face / 5.0) * pow(air_rho / RHO_SEA, 0.3)
	var eff := 1.0 - exp(-ua / maxf(c_air, 1e-3))
	var open := clampf((coolant_temp - THERMOSTAT + 2.0) / 12.0, 0.04, 1.0) if not _air_cooled else 1.0
	var fill_k := clampf((cfill - 0.3) / 0.5, 0.03, 1.0) if not _air_cooled else 1.0
	var cool := eff * c_air * (coolant_temp - ambient) * open * fill_k
	# The block itself sheds a little to the air under the bonnet / round the engine.
	cool += (0.03 + 0.004 * absf(speed)) * _liters * (coolant_temp - ambient)
	shed_kw = cool
	# Oil <-> coolant across the block, oil -> air off the sump.
	var oil_x := 0.35 * _liters * (oil_temp - coolant_temp)
	var oil_air := (0.012 + 0.0012 * absf(speed)) * (oil_temp - ambient)
	# (A big engine holds more coolant than the 6 L the gauges count in: its capacity scales with the size.)
	var c_cool := _c_engine + (coolant * clampf(_liters / 2.0, 0.8, 2.4) if not _air_cooled else 0.0) * 1.05 * CP_COOLANT + 4.0
	var c_oil := oil * 0.87 * CP_OIL + 2.5
	coolant_temp += (heat - cool + oil_x) / c_cool * dt
	oil_temp += (oil_in - oil_x - oil_air) / c_oil * dt
	coolant_temp = clampf(coolant_temp, ambient - 5.0, 140.0)
	oil_temp = clampf(oil_temp, ambient - 5.0, 160.0)

	# Oil surge: sustained g over what the sump holds at this level uncovers the pickup (the gallery holds
	# a moment's worth, so it builds over a few tenths of a second and clears quicker).
	var g_crit := (0.55 + 1.0 * clampf(ofill - 0.3, 0.0, 0.7)) * _baffle
	if running and g_horiz > g_crit:
		surge = minf(surge + (g_horiz - g_crit) * 6.0 * dt, 1.0)
	else:
		surge = maxf(surge - 2.5 * dt, 0.0)

	# Oil pressure: rises with revs to ~5 bar, thinner when hot, starves when low.
	if running:
		var p := 0.9 + 4.2 * clampf(rpm / maxf(redline * 0.6, 1000.0), 0.0, 1.0)
		p *= clampf(1.25 - (oil_temp - 90.0) / 80.0, 0.6, 1.25)
		p *= clampf((ofill - 0.15) / 0.45, 0.0, 1.0)
		p *= 1.0 - 0.85 * surge
		oil_pressure = lerpf(oil_pressure, p, clampf(dt * 4.0, 0.0, 1.0))
	else:
		oil_pressure = lerpf(oil_pressure, 0.0, clampf(dt * 2.0, 0.0, 1.0))

	# Wear: overheating and oil starvation under load. Switched off entirely by Settings >
	# Gameplay > "Engine damage", for anyone who would rather just drive.
	if running and breaks:
		if coolant_temp > 115.0:
			wear += (coolant_temp - 115.0) * 0.0006 * dt
		var need := 0.5 + 2.5 * clampf(rpm / maxf(redline, 1000.0), 0.0, 1.0)
		if oil_pressure < need * 0.5:
			wear += (1.0 - oil_pressure / (need * 0.5)) * 0.004 * clampf(rpm / 3000.0, 0.3, 2.5) * dt
	# The tune: a map with no knock margin knocks on a hot stage (about a degree off the knock limit
	# per 12 F over the dyno room's 77), a lean or hot one hurts at full load whatever the weather.
	knock = 0.0
	if running and not tune_carry.is_empty():
		var load := clampf(power_w / maxf(_power_kw * 1000.0, 1.0), 0.0, 1.2)
		if load > 0.5:
			var rr: PackedFloat32Array = tune_carry.rpm
			var mg: PackedFloat32Array = tune_carry.margin
			var hm: PackedFloat32Array = tune_carry.harm
			var i := 0
			while i < rr.size() - 1 and rr[i + 1] < rpm:
				i += 1
			var margin := mg[i] - maxf(ambient - 25.0, 0.0) * 0.15 - maxf(oil_temp - 105.0, 0.0) * 0.05
			var harm := hm[i]
			if margin < 0.0:
				knock = clampf(-margin / 4.0, 0.0, 1.0) * load
				harm += 0.0015 * -margin
			if harm > 0.0 and breaks:
				wear += harm * load * load * dt
	steam = clampf((coolant_temp - 108.0) / 12.0, 0.0, 1.0) * (1.0 if coolant > 0.2 else 0.3)
	if wear >= 1.0 and breaks:
		wear = 1.0
		seized = true


## Torque multiplier for wear and boiling over.
func power_factor() -> float:
	var hot := clampf((coolant_temp - 118.0) / 15.0, 0.0, 0.35)
	var f := 1.0 - wear * 0.6 - hot
	if coolant_temp < 118.0:
		f = maxf(f, 0.25)   # a worn engine is slow, not dead; boiling over is what kills it
	return clampf(f, 0.0, 1.0)


## Body hits. `local_dv`: velocity change in the car's frame (m/s).
func hit(local_dv: Vector3, rng: RandomNumberGenerator) -> void:
	if not breaks:
		return   # no punctured radiators or split sumps either
	if _air_cooled:
		local_dv.z = 0.0   # (no radiator to hole)
	# Frontal: the car lost forward speed hard (forward is -Z, so dv points +Z).
	# local_dv is summed over one whole collision (car.gd's 0.25 s window), so 12 m/s is roughly
	# 43 km/h into something solid. A holed radiator takes minutes to boil, not seconds.
	if local_dv.z >= 12.0 and rng.randf() < clampf((local_dv.z - 12.0) / 15.0, 0.0, 0.6) * _guard * exposed:
		# An alloy core with welded tanks splits less than plastic tanks on a thin core.
		var tough := 0.6 if _cool_k > 1.0 else 1.0
		radiator_leak = minf(radiator_leak + rng.randf_range(0.05, 0.6) * (local_dv.z / 12.0) * tough, 3.0)
	# From below: a hard landing / bottoming out.
	if local_dv.y >= 9.0 and rng.randf() < clampf((local_dv.y - 9.0) / 10.0, 0.0, 0.5):
		sump_leak = minf(sump_leak + rng.randf_range(0.03, 0.3) * (local_dv.y / 9.0), 2.0)
