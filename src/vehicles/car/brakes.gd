extends RefCounted
## The brake system between the pedal and the pads (no class_name: preload("res://src/car/brake_hydraulics.gd")).
##
## Pedal -> vacuum booster -> master cylinder -> lines -> calipers -> pads on the disc:
## - Booster: a can of engine vacuum multiplies the foot's push (~4.5x). Each time the pedal comes
##   back up the working side's air is let into the vacuum side, so it costs vacuum; a running engine
##   refills it off the manifold (lots off a closed throttle, nothing on boost or flat out). Stall the
##   engine and you get a couple of assisted stops from the reserve, then a rock-hard pedal that
##   gives a quarter of the brakes. Cars before ~1967 (and a few small ones) have no booster: manual
##   brakes are geared for it, so they just never have the hard-pedal surprise.
## - Lines: pressure follows the master cylinder with a lag (rubber hoses swell, braided ones don't).
## - Fluid: the caliper soaks heat out of the disc and pads into the fluid. Past its boiling point
##   (old, wet factory fluid ~150-175 C, a fresh DOT 4 ~230, racing fluid ~300) it makes vapour,
##   which squashes: the pedal goes long and, with enough of it, to the floor. It condenses back as it
##   cools.
## - Pads: each compound has a cold bite (race pads are poor cold, street pads near enough fine) and
##   a fade window on disc temperature (wheel.brake_fade). Cooking them past the window glazes them:
##   a bit of bite gone for the rest of the stage.
## - Knock-back: a big hit or curb strike flexes the hub and pushes the pistons back into the caliper.
##   The next press goes long (the pistons have to come back out first), then it's fine.
## Out: line pressure as a share of what a full, healthy, assisted pedal gives (pressure()), and per
## wheel what that wheel's caliper turns it into (wheel_k()). The torque scale stays car.gd's, so a
## warm, healthy system brakes exactly like before.

static var on := true          # (static: kill switch / benches, SBR_HYD=0)

const Wheel := preload("res://src/vehicles/car/wheel.gd")
const Drivetrain := preload("res://src/vehicles/car/drivetrain.gd")
const VAC_REF := 60.0          # kPa of vacuum where the booster gives its full assist
const VAC_MAX := 72.0          # most a petrol engine pulls (closed throttle, high revs)
const USE := 0.32              # share of the can's vacuum one full assisted stroke lets go on the way back
const REFILL_TAU := 0.25       # s: booster <- manifold through the check valve
const LEAK_TAU := 600.0        # s: a healthy can holds vacuum for minutes with the engine off
const FLUID_SHARE := 0.36      # the fluid settles at this share of the disc's rise over the air
const FLUID_TAU := 22.0        # s: the caliper heat-soaks slowly
const VAPOUR_RATE := 0.05      # per s per C over the boiling point
const CONDENSE_RATE := 0.012   # per s per C under it

var booster := true
var ratio := 4.5               # booster assist at full vacuum (output / foot)
var vac := 65.0                # kPa in the booster can
var fluid_bp := 170.0          # C
var line_tau := 0.035          # s: rubber hoses (braided ~0.022)
var pad_cold := 0.94           # pad bite at ~20 C, as a share of its warm bite
var pad_warm_t := 90.0         # C disc temp where it has all of it
var fluid_t := PackedFloat32Array([30.0, 30.0, 30.0, 30.0])
var vapour := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])   # 0..1 per caliper
var glaze := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])    # 0..1 per pad set
var knock := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])    # 0..1: how far the pistons were pushed back

var _p := 0.0                  # line pressure (share of full)
var _assist := 0.0             # this tick's booster assist (share of full)
var _cmd := 0.0


## spec: `hyd` of a car's numbers.
func setup(spec: Dictionary, ambient := 20.0) -> void:
	for k: String in ["booster", "ratio", "fluid_bp", "line_tau", "pad_cold", "pad_warm_t"]:
		set(k, spec[k])
	vac = VAC_MAX * 0.9
	for i in 4:
		fluid_t[i] = ambient + 10.0
		vapour[i] = 0.0
		glaze[i] = 0.0
		knock[i] = 0.0


## How much vacuum the engine is pulling (kPa): drivetrain's manifold fill 0..1 of an open throttle.
static func manifold_vacuum(dtr: Drivetrain) -> float:
	if dtr == null or not dtr.running or dtr.rpm() < 250.0:
		return 0.0
	if dtr.boost > 0.05:
		return 0.0
	return clampf(101.0 * (1.0 - clampf(dtr._man, 0.0, 1.0)) * clampf(dtr.rpm() / 600.0, 0.0, 1.0), 0.0, VAC_MAX)


## Once a tick: pedal 0..1 (the foot) -> line pressure 0..~1. Returns it.
func step(dt: float, pedal: float, dtr: Drivetrain) -> float:
	pedal = clampf(pedal, 0.0, 1.0)
	if not on:
		_p = pedal
		return _p
	var cmd := pedal
	if booster:
		var mv := manifold_vacuum(dtr)
		if mv > vac:
			vac += (mv - vac) * (1.0 - exp(-dt / REFILL_TAU))
		else:
			vac *= exp(-dt / LEAK_TAU)
		var v := clampf(vac / VAC_REF, 0.0, 1.0)
		var assist := minf(pedal * (ratio - 1.0), (ratio - 1.0) * v)   # runout: the can's vacuum caps the help
		var a_share := assist / (ratio - 1.0)
		if a_share < _assist:   # coming back up: that much of the working chamber goes to the vacuum side
			vac = maxf(vac * (1.0 - USE * (_assist - a_share)), 0.0)
		_assist = a_share
		cmd = (pedal + assist) / ratio
	# Vapour in the lines: the pedal runs out of travel before the pads clamp.
	var vap := 0.0
	for i in 4:
		vap += vapour[i]
	cmd = minf(cmd, 1.0 - 0.9 * smoothstep(0.15, 1.6, vap))
	_cmd = cmd
	_p += (cmd - _p) * (1.0 - exp(-dt / line_tau))
	return _p


func pressure() -> float:
	return _p


## Per wheel this tick: the pistons' knock-back (the first press takes it up) and the pad's bite
## at this disc temperature, cold to cooked. (Fade itself stays wheel.brake_fade_factor().)
func wheel_k(i: int, w: Wheel, dt: float) -> float:
	if not on or i > 3:
		return 1.0
	var k := 1.0
	if knock[i] > 0.0:
		k *= 1.0 - 0.8 * knock[i]
		if _p > 0.1:   # the pistons come back out as the pedal pushes fluid in
			knock[i] = maxf(knock[i] - dt * _p / 0.25, 0.0)
	var warm := smoothstep(20.0, pad_warm_t, w.brake_temp)
	k *= lerpf(pad_cold, 1.0, warm)
	k *= 1.0 - 0.15 * glaze[i]
	return k


## Slow part, with the brake temps: the fluid heat-soaks, boils / condenses, pads glaze.
func thermal(dt: float, wheels: Array, ambient: float) -> void:
	if not on:
		return
	for i in mini(wheels.size(), 4):
		var w: Wheel = wheels[i]
		var target := ambient + FLUID_SHARE * maxf(w.brake_temp - ambient, 0.0)
		fluid_t[i] += (target - fluid_t[i]) * (1.0 - exp(-dt / FLUID_TAU))
		var over := fluid_t[i] - fluid_bp
		if over > 0.0:
			vapour[i] = minf(vapour[i] + over * VAPOUR_RATE * dt, 1.0)
		elif vapour[i] > 0.0:
			vapour[i] = maxf(vapour[i] + over * CONDENSE_RATE * dt, 0.0)
		if w.brake_temp > w.brake_fade.y:
			glaze[i] = minf(glaze[i] + dt * (w.brake_temp - w.brake_fade.y) / 3000.0, 1.0)


## A big hit at this corner (car_damage.gd): sev ~1 = a hard curb strike.
func knock_back(i: int, sev: float) -> void:
	if i >= 0 and i < 4 and sev > 0.6:
		knock[i] = clampf(maxf(knock[i], 0.35 * (sev - 0.6)), 0.0, 0.9)


## After a reset: the crew pumps the pedal up; boiled fluid stays boiled until it cools.
func on_recovery() -> void:
	for i in 4:
		knock[i] = 0.0


## HUD / logs / AllDatum.
func state() -> Dictionary:
	return {pressure = _p, vac = vac, vapour = Array(vapour), fluid = Array(fluid_t), glaze = Array(glaze),
		knock = Array(knock), booster = booster}
