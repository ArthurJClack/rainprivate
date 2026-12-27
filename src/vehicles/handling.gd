extends RefCounted
## Two ways to drive the same cars on the same simulation, and what a pair of keys is turned into. Never what kind of
## gearbox a car has: that is the car's (docs/systems/cars.md).

const Car := preload("res://src/vehicles/car/car.gd")
const Bike := preload("res://src/vehicles/bike/bike.gd")
const Boat := preload("res://src/vehicles/boat/boat.gd")
## grip: x the tires'. tc_room: how much wheelspin the help lets through, 1 = as much as the tires use.
## tough: x how hard the road has to knock a wheel to cut its tire. A street that turns uphill did it at 90 km/h.
const PRESETS := {
	"arcade": {"grip": 1.15, "esc": "sport", "steer_help": 0.85, "abs_on": true, "tc_on": true, "tc_room": 2.2, "auto_reverse": true, "allow_stall": false, "clutch_assist": true, "breaks": false, "tough": 4.0},
	"sim": {"grip": 1.0, "esc": "", "steer_help": 0.0, "abs_on": false, "tc_on": false, "tc_room": 1.0, "auto_reverse": false, "allow_stall": true, "clutch_assist": false, "breaks": true, "tough": 1.0}}


## help_clutch: someone else works the pedal of a manual. Picking the gear stays the driver's job.
static func apply(c: Car, preset: String, help_clutch: bool, has_abs: bool) -> void:
	var p: Dictionary = PRESETS.get(preset, PRESETS.arcade)
	for k: String in ["grip", "esc", "steer_help", "tc_on", "tc_room", "auto_reverse", "allow_stall", "clutch_assist"]:
		c.set(k, p[k])
	c.abs_on = bool(p.abs_on) or has_abs
	c.auto_clutch = help_clutch
	c.handbrake_clutch = help_clutch or not c.manual()
	c.fluids.breaks = p.breaks
	for w: Object in c.wheels:
		w.set(&"tough", p.tough)


## Nobody we know at the wheel: the plain car.
static func plain(c: Car, has_abs: bool) -> void:
	apply(c, "sim", true, has_abs)
	c.allow_stall = false


var steer := 0.0
var throttle := 0.0
var brake := 0.0
var clutch := 0.0


## Keys are all or nothing, a foot isn't. `raw`: {steer, throttle, brake, handbrake, clutch, keys}, straight from the
## keyboard or the stick.
func drive(dt: float, c: Car, raw: Dictionary) -> void:
	var s := float(raw.steer)
	var keys := bool(raw.keys)
	var v := absf(c.speed)
	if keys:
		# The faster, the slower the wheel turns and the less of it a held key gives.
		var top := lerpf(1.0, 0.42, smoothstep(8.0, 40.0, v)) if c.steer_help <= 0.0 else 1.0
		var rate := lerpf(3.6, 1.7, smoothstep(4.0, 35.0, v))
		if s == 0.0 or signf(s) != signf(steer):
			rate *= 1.9
		if c is Bike:                  # its rider is quicker than a steering wheel, and leans less at speed by themselves
			top = 1.0
			rate = maxf(rate, 2.6)
		elif c is Boat:                # it turns less by itself the faster it goes
			top = 1.0
		steer = move_toward(steer, s * top, rate * dt)
	else:
		steer = move_toward(steer, signf(s) * pow(absf(s), 1.45), 7.0 * dt)
	throttle = move_toward(throttle, float(raw.throttle), dt * (5.0 if float(raw.throttle) > throttle else 9.0)) if keys else float(raw.throttle)
	brake = move_toward(brake, float(raw.brake), dt * (5.0 if float(raw.brake) > brake else 12.0)) if keys else float(raw.brake)
	# Down at once, up the way a foot lets it up, slowest where it bites.
	var pedal := float(raw.clutch)
	clutch = pedal if pedal >= clutch else move_toward(clutch, pedal, dt * (0.9 if clutch < 0.75 and clutch > 0.08 else 3.5))
	c.stick = steer
	c.steer_input = steer
	c.throttle_input = throttle
	c.brake_input = brake
	c.handbrake_input = float(raw.handbrake)
	c.clutch_input = clutch
	if c is Bike:
		(c as Bike).reach_input = float(raw.get("reach", 0.0))
		(c as Bike).hop_input = bool(raw.get("hop", false))
	c.ignition = bool(raw.get("start", false))
