extends RefCounted
## What the instruments of the car we drive have to show, read from the car itself: numbers in the units on the dials, and
## which lamps are lit. Knows nothing of how any of it looks.

const Cars := preload("res://src/vehicles/cars.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const Models := preload("res://src/vehicles/models.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const MPH := 2.236936
const MILE := 1609.344
const LOW_FUEL := 0.12
const AIR_USED := 0.10             # share of the brakes' air that a second on the pedal takes
const AIR_MADE := 0.05             # and that the compressor makes
const BULBS := 1.6                 # s all lamps shine after the key is turned
const OILY := 120.0                # C in an automatic gearbox where its lamp comes on

var v: Dictionary = {}             # speed mph, revs, fuel, temp, oil, volts, boost, power, air (0 .. 1), odo, trip mi, clock s, gear, cog, range mi
var lamps: Dictionary = {}         # name (icons.gd) -> true
var on := false                    # there is current for it
var red := 6500.0
static var _run: Dictionary = {}   # car -> m driven in it on this machine
var _car := 0
var _trip := 0.0
var _air := 1.0
var _bulbs := 0.0
var _ran := false


## What it had on the clock when we first saw it: a car's age shows.
static func miles(id: int) -> float:
	return 8000.0 + float(hash(id * 7919 + 13) % 184000) + float(_run.get(id, 0.0)) / MILE


func read(delta: float, r: Cars.Row, cold_out: bool = false) -> void:
	var c := r.car
	if r.id != _car:
		_car = r.id
		_trip = 0.0
		_air = 1.0
		_ran = c.drivetrain.running
		_bulbs = BULBS
	var bike := Models.bike(r.model)
	var pedal := Models.pedal(r.model)
	var electric := not c.motor.is_empty() or bike and String(Models.row(r.model).bike.push) == "electric"
	var runs := c.drivetrain.running or electric and c.fuel_l > 0.0 and not c.cold
	if runs and not _ran:
		_bulbs = BULBS
	_ran = runs
	_bulbs = maxf(_bulbs - delta, 0.0)
	var flat_battery := c.damage != null and c.damage.battery < 0.06 and not c.drivetrain.running
	on = pedal or runs or not flat_battery and r.sec & Lock.COLD == 0
	var d := absf(c.speed) * delta
	_run[r.id] = float(_run.get(r.id, 0.0)) + d
	_trip += d
	_air = clampf(_air + (AIR_MADE if runs else 0.0) * delta - c.brake_input * AIR_USED * delta, 0.3, 1.0)
	red = minf(c.drivetrain.redline, c.drivetrain.rev_limit)
	var share := clampf(c.fuel_l / maxf(c.fuel_tank, 0.1), 0.0, 1.0)
	var f := c.fluids
	var room := maxf(float(c.motor[0]), 1.0) if not c.motor.is_empty() else 1.0
	var power := clampf(c.throttle_input * minf(1.0, 0.35 + absf(c.speed) / 14.0), 0.0, 1.0) if electric and room > 0.0 else 0.0
	if electric and c.throttle_input < 0.03 and absf(c.speed) > 2.0:
		power = -0.25 - 0.75 * c.brake_input
	v = {"speed": absf(c.speed) * MPH, "revs": c.rpm() if runs or pedal else 0.0, "fuel": share, "temp": clampf((f.coolant_temp - 40.0) / 90.0, 0.0, 1.0),
		"oil": clampf(f.oil_pressure / 6.0, 0.0, 1.0) if runs else 0.0, "volts": clampf((c.damage.volts - 9.0) / 7.0, 0.0, 1.0) if c.damage != null else 0.5,
		"boost": c.drivetrain.boost * 14.5, "power": power, "air": _air, "odo": miles(r.id), "trip": _trip / MILE, "clock": Clock.game_s,
		"gear": c.gear_text(), "cog": c.gear_now(), "sel": c.selector, "range": share * (210.0 if electric else 320.0 / maxf(c.thirst, 0.2) * 0.25), "pct": share * 100.0}
	lamps.clear()
	if not on:
		return
	var blink := fmod(Time.get_ticks_msec() / 1000.0, 0.72) < 0.38
	var flats := false
	for w in c.wheels:
		flats = flats or w.flat
	var box: Object = c.get(&"box") as Object      # automatics have one once docs/systems/cars.md says so
	var sick := f.wear > 0.45 or f.seized or c.damage != null and (c.damage.misfire > 0.1 or c.damage.wet_ign > 0.4)
	for l: Array in [["left", blink and r.signals & Cars.F.LEFT != 0], ["right", blink and r.signals & Cars.F.RIGHT != 0], ["low", c.light_mode == 1], ["high", c.light_mode == 2],
			["handbrake", c.handbrake_input > 0.3 or not c.manual() and c.selector == Car.Sel.PARK and not bike], ["fuel", share < LOW_FUEL and not pedal], ["charge", share < LOW_FUEL],
			["engine", sick], ["oil", not electric and (f.oil_pressure < 0.5 or f.oil < 1.2 or not runs)], ["battery", not electric and (not runs or c.damage != null and c.damage.volts < 11.8)],
			["temp", f.coolant_temp > 112.0], ["trunk", r.windows & Cars.BOOT != 0], ["flat", flats], ["lock", r.sec & Lock.LOCKED != 0], ["slip", c.tcs_cut > 0.05 or c.esc_active > 0.05],
			["siren", r.windows & 32 != 0], ["beacon", r.windows & 64 != 0], ["cold", cold_out], ["gearbox", box != null and float(box.get(&"oil_c")) > OILY], ["trailer", r.tows != 0 or r.decked != 0]]:
		if bool(l[1]) or _bulbs > 0.0 and runs and l[0] in ["engine", "oil", "battery", "temp", "handbrake"]:
			lamps[l[0]] = true
	if c is Cars.Boat:                 # its engine hangs outside: none of a car's lamps mean anything here
		for l: String in ["oil", "battery", "temp", "handbrake", "flat", "gearbox", "slip"]:
			lamps.erase(l)
		if (c as Cars.Boat).fill > 0.04:
			lamps["bilge"] = true
	if pedal:
		lamps.erase("battery")
		lamps.erase("oil")
